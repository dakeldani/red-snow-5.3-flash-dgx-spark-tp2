# shellcheck shell=bash
# red-snow-5.3-flash-dgx-spark-tp2 — shared defaults, sourced by the scripts.
# Precedence: exported environment > scripts/local.sh > the defaults below.
# Secrets live in files (RANK_SECRET, API_KEY_FILE, mode 600) and are never printed.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Site overrides (gitignored). It is read first; its assignments use VAR="${VAR:-…}" so an exported
# variable still wins.
if [[ -f "$REPO_ROOT/scripts/local.sh" ]]; then
  # shellcheck disable=SC1091
  source "$REPO_ROOT/scripts/local.sh"
fi

# --- Engine pin: TensorFold v1.4.10 official release (linux-aarch64, GB10 sm_121) ---
TF_TAG="${TF_TAG:-v1.4.10}"
TF_COMMIT="${TF_COMMIT:-32e087d24ca4fac4c1f20ffdad836a561830d492}"
TF_ARCHIVE="${TF_ARCHIVE:-tensorfold-1.4.10-linux-aarch64.tar.gz}"
TF_ARCHIVE_URL="${TF_ARCHIVE_URL:-https://github.com/ashhart/TensorFold/releases/download/$TF_TAG/$TF_ARCHIVE}"
TF_ARCHIVE_SHA256="${TF_ARCHIVE_SHA256:-acb535254eb6537e51c3f3f8094c8eee58dfbfef317b642a8c4f87ba21541579}"
TF_DIST="${TF_DIST:-$HOME/.local/share/tensorfold/$TF_TAG}"
TF_BIN="${TF_BIN:-$HOME/.local/bin/tensorfold}"
NCCL_LIB_DIR="${NCCL_LIB_DIR:-$HOME/.local/share/tensorfold/nccl}"   # libnccl.so.2 for CUDA ranks

# --- Model ---
MODEL_ID="${MODEL_ID:-dakeldani/red-snow-5.3-flash-exl3}"
MODEL_REVISION="${MODEL_REVISION:-c0c13c5492d52ec290678452abd4e8ea7010818d}"
MODEL_DIR="${MODEL_DIR:-$HOME/runs/redsnow-exl3/pack}"

# --- Hosts and the direct link between them (10.100.0.0/24 on enP2p1s0f0np0); example defaults ---
HEAD_HOST="${HEAD_HOST:-dgx-spark-head}"
WORKER_HOST="${WORKER_HOST:-dgx-spark-worker}"
LINK_SELF="${LINK_SELF:-10.100.0.1}"
LINK_PEER="${LINK_PEER:-10.100.0.2}"
LINK_IFACE="${LINK_IFACE:-enP2p1s0f0np0}"
NCCL_IB_HCA="${NCCL_IB_HCA:-roceP2p1s0f0}"
NCCL_IB_GID_INDEX="${NCCL_IB_GID_INDEX:-3}"
TF_ROCE_GID_INDEX="${TF_ROCE_GID_INDEX:-3}"
# Worker (rank 1) link overrides, for pairs whose fabric planes are wired in
# reverse (head and worker put the same link address on different interfaces).
# Empty (default) means rank 1 uses the head values above — symmetric pairs.
# Set in scripts/local.sh; serve-rank.sh applies them only for rank 1.
WORKER_LINK_IFACE="${WORKER_LINK_IFACE:-}"
WORKER_NCCL_IB_HCA="${WORKER_NCCL_IB_HCA:-}"
WORKER_NCCL_IB_GID_INDEX="${WORKER_NCCL_IB_GID_INDEX:-}"
WORKER_TF_ROCE_GID_INDEX="${WORKER_TF_ROCE_GID_INDEX:-}"
TF_ROCE="${TF_ROCE:-1}"
TF_ROCE_MAX_KB="${TF_ROCE_MAX_KB:-4096}"

# --- Ports ---
MASTER_PORT="${MASTER_PORT:-29583}"
API_PORT="${API_PORT:-8888}"
NFS_PORT="${NFS_PORT:-2049}"

# --- Auth (files, mode 600, same on both hosts) ---
RANK_SECRET="${RANK_SECRET:-$HOME/.config/tensorfold/rank.key}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.config/tensorfold/api.key}"

# --- Serving ---
SERVED_NAME="${SERVED_NAME:-GLM-5.3-Flash}"
HOST="${HOST:-0.0.0.0}"
CONTEXT="${CONTEXT:-1048576}"
PARALLEL="${PARALLEL:-4}"
PROMPT_CACHE_GIB="${PROMPT_CACHE_GIB:-5}"
MAX_TOKENS="${MAX_TOKENS:-32768}"
KV_CACHE="${KV_CACHE:-fp8}"
VISION="${VISION:-1}"
VISION_MAX_IMAGES="${VISION_MAX_IMAGES:-50}"
THINKING="${THINKING:-0}"
REASONING_EFFORT="${REASONING_EFFORT:-xhigh}"
DRAFTER="${DRAFTER:-mtp}"            # mtp (pack layer 45) | dflash2 (external, CC BY-NC-ND) | none
DRAFTER_DIR="${DRAFTER_DIR:-$HOME/.cache/glm53-single-spark/dflash2}"
DRAFTER_BITS="${DRAFTER_BITS:-4}"
MTP_DRAFTS="${MTP_DRAFTS:-}"         # empty = the engine's policy
KV_SHARE="${KV_SHARE:-0}"            # 2 = keep prompt states' KV rows as pool pages (test)

# --- Engine environment (both ranks alike) ---
TENSORFOLD_MEMORY_RESERVE_GIB="${TENSORFOLD_MEMORY_RESERVE_GIB:-6.5}"
TENSORFOLD_PREFILL_SHARE="${TENSORFOLD_PREFILL_SHARE:-0.68}"
TF_KV_PAGES="${TF_KV_PAGES:-on}"
TF_GLM_DENSE_BITS="${TF_GLM_DENSE_BITS:-8}"
TF_GLM_HEAD_BITS="${TF_GLM_HEAD_BITS:-16}"
TF_GLM_CLEAR_THINKING="${TF_GLM_CLEAR_THINKING:-0}"
TF_GLM_L2PF="${TF_GLM_L2PF:-1}"
HF_HUB_OFFLINE="${HF_HUB_OFFLINE:-1}"

# --- NFSv4.2 sidecar (userspace Ganesha, read-only export of MODEL_DIR to LINK_PEER) ---
NFS_CONTAINER="${NFS_CONTAINER:-rsf-nfs}"
NFS_IMAGE="${NFS_IMAGE:-rsf-nfs:local}"

# --- State, logs and the worker's copy of this recipe ---
STATE_DIR="${STATE_DIR:-$HOME/.cache/redsnow-recipe}"
RUN_LOG_DIR="${RUN_LOG_DIR:-$STATE_DIR/logs}"
WORKER_DIR="${WORKER_DIR:-$HOME/.runners/red-snow-5.3-flash-dgx-spark-tp2}"

# --- Timeouts ---
WAIT_TIMEOUT="${WAIT_TIMEOUT:-1800}"
SMOKE_TIMEOUT="${SMOKE_TIMEOUT:-180}"
