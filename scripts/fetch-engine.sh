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

# CUDA ranks need libnccl.so.2 (CUDA 13). Copy it out of the NGC PyTorch image when one is present
# locally; otherwise put a libnccl.so.2 on NCCL_LIB_DIR (or LD_LIBRARY_PATH) yourself.
if [[ ! -e "$NCCL_LIB_DIR/libnccl.so.2" ]]; then
  mkdir -p "$NCCL_LIB_DIR"
  if docker image inspect nvcr.io/nvidia/pytorch:26.07-py3 >/dev/null 2>&1; then
    docker create --name rsf-nccl-extract nvcr.io/nvidia/pytorch:26.07-py3 >/dev/null
    f="$(docker run --rm --entrypoint sh nvcr.io/nvidia/pytorch:26.07-py3 -c 'ls /usr/lib/aarch64-linux-gnu/libnccl.so.2.* 2>/dev/null | head -1')"
    docker cp "rsf-nccl-extract:${f#/usr/lib/aarch64-linux-gnu/}" "$NCCL_LIB_DIR/" 2>/dev/null || \
      docker cp "rsf-nccl-extract:/usr/lib/aarch64-linux-gnu/$(basename "$f")" "$NCCL_LIB_DIR/"
    docker rm rsf-nccl-extract >/dev/null
    ln -sf "$(basename "$f")" "$NCCL_LIB_DIR/libnccl.so.2"
    echo "nccl: $NCCL_LIB_DIR/libnccl.so.2"
  else
    echo "note: libnccl.so.2 not found; put it in $NCCL_LIB_DIR (CUDA 13 ranks need it)" >&2
  fi
fi
