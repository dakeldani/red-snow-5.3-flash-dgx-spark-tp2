#!/usr/bin/env bash
# Fetch, verify and extract the pinned TensorFold release archive on this host, then link
# ~/.local/bin/tensorfold -> <dist>/bin/tensorfold-native. Idempotent.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/config.sh"

mkdir -p "$STATE_DIR/downloads" "$TF_DIST" "$(dirname "$TF_BIN")"
archive="$STATE_DIR/downloads/$TF_ARCHIVE"

if [[ ! -f "$archive" ]]; then
  echo "downloading $TF_ARCHIVE_URL"
  curl -fL --retry 3 -o "$archive.part" "$TF_ARCHIVE_URL"
  mv "$archive.part" "$archive"
fi

echo "$TF_ARCHIVE_SHA256  $archive" | sha256sum -c -

tar -xzf "$archive" -C "$TF_DIST" --strip-components=1
ln -sf "$TF_DIST/bin/tensorfold-native" "$TF_BIN"
echo "installed: $("$TF_BIN" --version)"
