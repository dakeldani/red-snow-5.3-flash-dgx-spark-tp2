#!/usr/bin/env bash
# Generate the rank secret (32 random bytes, base64) and the HTTP API key on the head, then copy
# both (mode 600) to the worker. Idempotent: existing files are kept.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/config.sh"

umask 077
mkdir -p "$(dirname "$RANK_SECRET")" "$(dirname "$API_KEY_FILE")"

if [[ ! -s "$RANK_SECRET" ]]; then
  head -c 32 /dev/urandom | base64 > "$RANK_SECRET"
  echo "generated $RANK_SECRET"
fi
if [[ ! -s "$API_KEY_FILE" ]]; then
  head -c 32 /dev/urandom | base64 | tr -d '=\n' > "$API_KEY_FILE"
  echo "generated $API_KEY_FILE"
fi
chmod 600 "$RANK_SECRET" "$API_KEY_FILE"

ssh -o BatchMode=yes "$WORKER_HOST" "umask 077; mkdir -p $(printf '%q' "$(dirname "$RANK_SECRET")") $(printf '%q' "$(dirname "$API_KEY_FILE")"); cat > $(printf '%q' "$RANK_SECRET")" < "$RANK_SECRET"
ssh -o BatchMode=yes "$WORKER_HOST" "umask 077; cat > $(printf '%q' "$API_KEY_FILE")" < "$API_KEY_FILE"
ssh -o BatchMode=yes "$WORKER_HOST" "chmod 600 $(printf '%q' "$RANK_SECRET") $(printf '%q' "$API_KEY_FILE"); sha256sum $(printf '%q' "$RANK_SECRET") $(printf '%q' "$API_KEY_FILE")"
sha256sum "$RANK_SECRET" "$API_KEY_FILE"
