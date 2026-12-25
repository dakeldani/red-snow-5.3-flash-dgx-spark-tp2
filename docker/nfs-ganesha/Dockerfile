# Userspace NFSv4.2 server (NFS-Ganesha) that exports the head's model directory read-only to the
# worker over the direct link — no host packages, no host sudo.
FROM ubuntu:24.04
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      nfs-ganesha nfs-ganesha-vfs \
 && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/bin/sh", "-c", "exec ganesha.nfsd -F -L /tmp/ganesha.log -p /tmp/ganesha.pid"]
