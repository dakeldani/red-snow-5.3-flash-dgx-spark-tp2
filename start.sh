#!/usr/bin/env bash
# Start the RED-SNOW-5.3-Flash TP=2 lane on the head (rank 0) and the worker (rank 1):
#   1. sync this recipe to the worker;
#   2. NFSv4.2 sidecar on the head exports MODEL_DIR read-only to the worker;
#   3. the worker mounts it at the same path and starts rank 1;
#   4. rank 0 starts here; wait for /health + /v1/models, run the smoke test, print READY.
# DRY_RUN=1 prints the plan only.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source scripts/config.sh

DRY_RUN="${DRY_RUN:-0}"
log() { printf '[rsf] %s\n' "$*"; }
die() { printf '[rsf] ERROR: %s\n' "$*" >&2; exit 1; }

if [[ "$DRY_RUN" == 1 ]]; then
  log "DRY RUN: plan only — nothing is built, started, mounted or changed"
  log "engine:  $TF_BIN ($TF_TAG, commit $TF_COMMIT)"
  log "model:   $MODEL_ID @ $MODEL_REVISION ($MODEL_DIR)"
  log "head:    $HEAD_HOST $LINK_SELF:$LINK_IFACE — rank 0, HTTP $HOST:$API_PORT, master port $MASTER_PORT"
  log "worker:  $WORKER_HOST $LINK_PEER — rank 1, NFS mount of $LINK_SELF:$MODEL_DIR"
  log "worker link: ${WORKER_LINK_IFACE:-$LINK_IFACE} / ${WORKER_NCCL_IB_HCA:-$NCCL_IB_HCA} (GID ${WORKER_NCCL_IB_GID_INDEX:-$NCCL_IB_GID_INDEX}/${WORKER_TF_ROCE_GID_INDEX:-$TF_ROCE_GID_INDEX})"
  log "nfs:     sidecar $NFS_CONTAINER ($NFS_IMAGE) exporting $MODEL_DIR ro to $LINK_PEER on $LINK_SELF:$NFS_PORT"
  log "serve:   tensorfold serve $MODEL_DIR --tp 2 --rank {0,1} --master $LINK_SELF --master-port $MASTER_PORT --context $CONTEXT --parallel $PARALLEL --prompt-cache-gib $PROMPT_CACHE_GIB --kv-cache $KV_CACHE --vision --no-thinking --reasoning-effort $REASONING_EFFORT (drafter: $DRAFTER)"
  log "wait:    /v1/models (Bearer from $API_KEY_FILE), smoke chat, READY"
  exit 0
fi

mkdir -p "$RUN_LOG_DIR" "$STATE_DIR"

# --- preconditions ---
[[ -x "$TF_BIN" ]] || die "tensorfold not found at $TF_BIN (run scripts/fetch-engine.sh)"
[[ "$("$TF_BIN" --version 2>/dev/null || true)" == *"${TF_TAG#v}"* ]] || die "tensorfold at $TF_BIN is not $TF_TAG"
[[ -s "$RANK_SECRET" ]] || die "rank secret missing: $RANK_SECRET (run scripts/rank-key.sh)"
[[ -s "$API_KEY_FILE" ]] || die "API key missing: $API_KEY_FILE (run scripts/rank-key.sh)"
[[ -f "$MODEL_DIR/config.json" ]] || die "pack not found at $MODEL_DIR"

# --- sync the recipe to the worker and check its engine ---
log "syncing recipe to $WORKER_HOST:$WORKER_DIR"
ssh -o BatchMode=yes "$WORKER_HOST" "mkdir -p $(printf '%q' "$WORKER_DIR")"
rsync -a --delete --exclude '.git' --exclude 'scripts/local.sh' --exclude 'logs/' "$REPO_ROOT/" "$WORKER_HOST:$WORKER_DIR/"
if [[ -f "$REPO_ROOT/scripts/local.sh" ]]; then
  ssh -o BatchMode=yes "$WORKER_HOST" "cat > $(printf '%q' "$WORKER_DIR/scripts/local.sh")" < "$REPO_ROOT/scripts/local.sh"
fi
ssh -o BatchMode=yes "$WORKER_HOST" "[[ -x $(printf '%q' "$TF_BIN") ]] && [[ \"\$($(printf '%q' "$TF_BIN") --version 2>/dev/null || true)\" == *\"${TF_TAG#v}\"* ]]" \
  || die "tensorfold $TF_TAG missing on $WORKER_HOST (run scripts/fetch-engine.sh there)"

# --- NFS export + worker mount ---
log "starting NFSv4.2 sidecar (export $MODEL_DIR ro to $LINK_PEER)"
scripts/nfs-export.sh start
log "mounting export on $WORKER_HOST"
ssh -o BatchMode=yes "$WORKER_HOST" "bash $(printf '%q' "$WORKER_DIR/scripts/nfs-mount.sh") mount"

# --- rank 1 (worker), then rank 0 (head) ---
# `cd …; setsid nohup … &` (semicolon) returns at once over ssh; `cd … && setsid … &` waits for the job.
# The recorded pid is the tensorfold process itself (setsid may fork), found by its command line.
log "starting rank 1 on $WORKER_HOST"
ssh -o BatchMode=yes "$WORKER_HOST" "mkdir -p $(printf '%q' "$RUN_LOG_DIR"); cd $(printf '%q' "$WORKER_DIR"); setsid nohup ./scripts/serve-rank.sh 1 > $(printf '%q' "$RUN_LOG_DIR/rank1.log") 2>&1 < /dev/null & sleep 1; pgrep -f '[s]erve $(printf '%s' "$MODEL_DIR") --tp 2 --rank 1' | head -1 > $(printf '%q' "$STATE_DIR/rank1.pid")"

log "starting rank 0 on $HEAD_HOST"
setsid nohup ./scripts/serve-rank.sh 0 > "$RUN_LOG_DIR/rank0.log" 2>&1 < /dev/null &
sleep 1
pgrep -f "[s]erve $MODEL_DIR --tp 2 --rank 0" | head -1 > "$STATE_DIR/rank0.pid"

# --- wait for the API ---
key="$(cat "$API_KEY_FILE")"
url="http://127.0.0.1:$API_PORT"
log "waiting for $url/v1/models (up to ${WAIT_TIMEOUT}s)"
ready=0
for ((i = 0; i < WAIT_TIMEOUT; i += 5)); do
  if curl -fsS -m 5 -H "Authorization: Bearer $key" "$url/v1/models" > "$RUN_LOG_DIR/models.json" 2>/dev/null \
     && grep -q "\"$SERVED_NAME\"" "$RUN_LOG_DIR/models.json"; then
    ready=1
    break
  fi
  if [[ -f "$STATE_DIR/rank0.pid" ]] && ! kill -0 "$(cat "$STATE_DIR/rank0.pid")" 2>/dev/null; then
    tail -30 "$RUN_LOG_DIR/rank0.log" >&2 || true
    die "rank 0 exited before the API came up"
  fi
  sleep 5
done
if ((ready == 0)); then
  tail -30 "$RUN_LOG_DIR/rank0.log" >&2 || true
  die "API did not come up in ${WAIT_TIMEOUT}s"
fi
log "API is up: $SERVED_NAME"

# --- smoke ---
scripts/smoke.sh
log "READY: $url/v1 ($SERVED_NAME) — rank 0 on $HEAD_HOST, rank 1 on $WORKER_HOST"
