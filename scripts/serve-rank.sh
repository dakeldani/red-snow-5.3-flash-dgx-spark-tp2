#!/usr/bin/env bash
# Build the TensorFold serve command for rank 0 (head) or rank 1 (worker) and exec it.
#   serve-rank.sh <0|1>
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/config.sh"

rank="${1:?usage: serve-rank.sh <0|1>}"
[[ "$rank" == 0 || "$rank" == 1 ]] || { echo "rank must be 0 or 1" >&2; exit 2; }

# Rank 1 on a reversed-plane pair uses its own interface/HCA/GID indices
# (see config.sh); every other value stays identical to rank 0.
if [[ "$rank" == 1 ]]; then
  [[ -n "${WORKER_LINK_IFACE:-}" ]] && LINK_IFACE="$WORKER_LINK_IFACE"
  [[ -n "${WORKER_NCCL_IB_HCA:-}" ]] && NCCL_IB_HCA="$WORKER_NCCL_IB_HCA"
  [[ -n "${WORKER_NCCL_IB_GID_INDEX:-}" ]] && NCCL_IB_GID_INDEX="$WORKER_NCCL_IB_GID_INDEX"
  [[ -n "${WORKER_TF_ROCE_GID_INDEX:-}" ]] && TF_ROCE_GID_INDEX="$WORKER_TF_ROCE_GID_INDEX"
fi

# Engine environment — identical on both ranks.
export CUDA_DEVICE_ORDER=PCI_BUS_ID
export LD_LIBRARY_PATH="$NCCL_LIB_DIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export NCCL_SOCKET_IFNAME="$LINK_IFACE"
export NCCL_IB_HCA="$NCCL_IB_HCA"
export NCCL_IB_GID_INDEX="$NCCL_IB_GID_INDEX"
export TF_ROCE_GID_INDEX="$TF_ROCE_GID_INDEX"
export TF_ROCE="$TF_ROCE"
export TF_ROCE_MAX_KB="$TF_ROCE_MAX_KB"
export TENSORFOLD_MEMORY_RESERVE_GIB TENSORFOLD_PREFILL_SHARE TF_KV_PAGES
export TF_GLM_DENSE_BITS TF_GLM_HEAD_BITS TF_GLM_CLEAR_THINKING TF_GLM_L2PF HF_HUB_OFFLINE
export TENSORFOLD_NO_UPDATE_CHECK=1
export TENSORFOLD_NO_LIVE=1
if [[ "$KV_SHARE" != 0 ]]; then export TF_KV_SHARE="$KV_SHARE"; fi

args=(--tp 2 --rank "$rank"
  --master "$LINK_SELF" --master-port "$MASTER_PORT"
  --rank-secret "$RANK_SECRET" --api-key-file "$API_KEY_FILE"
  --context "$CONTEXT" --parallel "$PARALLEL" --prompt-cache-gib "$PROMPT_CACHE_GIB"
  --max-tokens "$MAX_TOKENS" --kv-cache "$KV_CACHE" --no-update-check --no-pull)

if [[ "$THINKING" == 1 ]]; then args+=(--thinking); else args+=(--no-thinking); fi
[[ -z "$REASONING_EFFORT" ]] || args+=(--reasoning-effort "$REASONING_EFFORT")
if [[ "$VISION" == 1 ]]; then args+=(--vision --vision-max-images "$VISION_MAX_IMAGES"); fi
case "$DRAFTER" in
  dflash2) args+=(--drafter "$DRAFTER_DIR" --drafter-bits "$DRAFTER_BITS") ;;
  none) args+=(--no-drafts) ;;
  mtp) ;;
  *) echo "unknown DRAFTER: $DRAFTER (mtp|dflash2|none)" >&2; exit 2 ;;
esac
[[ -z "$MTP_DRAFTS" ]] || args+=(--mtp-drafts "$MTP_DRAFTS")
if [[ "$rank" == 0 ]]; then
  args+=(--name "$SERVED_NAME" --host "$HOST" --port "$API_PORT")
fi

exec "$TF_BIN" serve "$MODEL_DIR" "${args[@]}"
