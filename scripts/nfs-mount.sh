#!/usr/bin/env bash
# Worker side: mount the head's read-only NFSv4.2 export at MODEL_DIR (the same path as the head).
#   nfs-mount.sh mount|umount
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/config.sh"

cmd="${1:-mount}"
case "$cmd" in
  mount)
    sudo -n mkdir -p "$MODEL_DIR"
    # /proc/mounts, not mountpoint(1): stat on a stale NFS mount blocks.
    if grep -qs " $MODEL_DIR " /proc/mounts; then
      echo "already mounted: $MODEL_DIR"
      exit 0
    fi
    sudo -n mount -t nfs4 -o "ro,proto=tcp,port=$NFS_PORT,nfsvers=4.2,addr=$LINK_SELF" "$LINK_SELF:$MODEL_DIR" "$MODEL_DIR"
    echo "mounted $LINK_SELF:$MODEL_DIR -> $MODEL_DIR (ro)"
    ;;
  umount)
    if grep -qs " $MODEL_DIR " /proc/mounts; then
      sudo -n umount "$MODEL_DIR" 2>/dev/null || sudo -n umount -l "$MODEL_DIR"
      echo "unmounted $MODEL_DIR"
    else
      echo "not mounted: $MODEL_DIR"
    fi
    ;;
  *)
    echo "usage: nfs-mount.sh mount|umount" >&2
    exit 2
    ;;
esac
