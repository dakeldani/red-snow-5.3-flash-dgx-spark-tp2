#!/usr/bin/env bash
# Stop the RED-SNOW-5.3-Flash TP=2 lane: rank 0 (head), rank 1 (worker), the worker's NFS mount and
# the NFSv4.2 sidecar.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source scripts/config.sh

log() { printf '[rsf] %s\n' "$*"; }

# --- rank 0 (head) ---
if [[ -f "$STATE_DIR/rank0.pid" ]]; then
  pid="$(cat "$STATE_DIR/rank0.pid")"
  if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null || true
    log "stopped rank 0 (pid $pid)"
  fi
  rm -f "$STATE_DIR/rank0.pid"
fi
pkill -f "[t]ensorfold serve $MODEL_DIR .*--rank 0" 2>/dev/null || true

# --- rank 1 (worker) + unmount ---
if ssh -o BatchMode=yes "$WORKER_HOST" true 2>/dev/null; then
  ssh -o BatchMode=yes "$WORKER_HOST" "if [[ -f $(printf '%q' "$STATE_DIR/rank1.pid") ]]; then p=\$(cat $(printf '%q' "$STATE_DIR/rank1.pid")); [[ -z \$p ]] || kill \$p 2>/dev/null || true; rm -f $(printf '%q' "$STATE_DIR/rank1.pid"); fi; pkill -f '[t]ensorfold serve $(printf '%s' "$MODEL_DIR") .*--rank 1' 2>/dev/null || true"
  log "stopped rank 1 on $WORKER_HOST"
  ssh -o BatchMode=yes "$WORKER_HOST" "bash $(printf '%q' "$WORKER_DIR/scripts/nfs-mount.sh") umount" || true
fi

# --- NFS sidecar ---
scripts/nfs-export.sh stop

# --- wait for the ports to close ---
for _ in $(seq 1 20); do
  if ! ss -ltn 2>/dev/null | grep -qE ":($API_PORT|$MASTER_PORT|$((MASTER_PORT + 1))|$NFS_PORT) "; then
    break
  fi
  sleep 1
done
log "stopped"
