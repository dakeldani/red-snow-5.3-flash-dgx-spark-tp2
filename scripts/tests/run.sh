#!/usr/bin/env bash
# Static checks for this recipe: bash syntax, shellcheck (when installed), config sanity, dry-run.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

fail=0

for f in start.sh stop.sh scripts/*.sh scripts/tests/run.sh; do
  [[ -f "$f" ]] || continue
  bash -n "$f" || { echo "syntax error: $f"; fail=1; }
done

if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -S warning start.sh stop.sh scripts/*.sh || fail=1
else
  echo "shellcheck not installed — skipped"
fi

# Config sanity: the pins and defaults this recipe is shipped with.
if (
  # shellcheck disable=SC1091
  source scripts/config.sh
  [[ "$TF_TAG" == v1.4.10 ]] || { echo "TF_TAG unexpected: $TF_TAG"; exit 1; }
  [[ "$TF_COMMIT" == 32e087d24ca4fac4c1f20ffdad836a561830d492 ]] || { echo "TF_COMMIT unexpected"; exit 1; }
  [[ "$TF_ARCHIVE_SHA256" == acb535254eb6537e51c3f3f8094c8eee58dfbfef317b642a8c4f87ba21541579 ]] || { echo "TF_ARCHIVE_SHA256 unexpected"; exit 1; }
  [[ "$MODEL_ID" == dakeldani/red-snow-5.3-flash-exl3 ]] || { echo "MODEL_ID unexpected"; exit 1; }
  [[ "$LINK_SELF" == 10.100.241.2 && "$LINK_PEER" == 10.100.241.3 ]] || { echo "link addresses unexpected"; exit 1; }
  [[ "$API_PORT" == 8888 && "$MASTER_PORT" == 29583 && "$NFS_PORT" == 2049 ]] || { echo "ports unexpected"; exit 1; }
  [[ "$DRAFTER" == mtp ]] || { echo "DRAFTER default must be mtp"; exit 1; }
  [[ -z "$WORKER_LINK_IFACE" && -z "$WORKER_NCCL_IB_HCA" ]] || { echo "WORKER_* defaults must be empty (head values)"; exit 1; }
  echo "config: ok"
); then :; else fail=1; fi

# Dry run must print the plan and touch nothing.
if ! DRY_RUN=1 bash start.sh >/dev/null; then
  echo "start.sh DRY_RUN failed"
  fail=1
fi

echo "tests: $([[ $fail == 0 ]] && echo PASS || echo FAIL)"
exit "$fail"
