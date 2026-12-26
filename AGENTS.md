# AGENTS.md

Instructions for AI agents preparing this recipe for local deployment on a pair of DGX Sparks.
Read `README.md` first for what the recipe is; this file is the order of operations and the rules.

## Rules

- `scripts/local.sh` is the only site-specific file. Copy it from `scripts/local.sh.example` and keep
  it gitignored; never commit it, never put site values into `scripts/config.sh`.
- Never print `~/.config/tensorfold/rank.key` or `~/.config/tensorfold/api.key`.
- Run `scripts/check.sh` before changing anything. It is read-only.
- Do not start the lane while ports 8888 / 29583 / 29584 / 2049 are busy or another lane runs on the
  hosts. Do not stop or restart a lane you did not start; `./stop.sh` only after your own test or
  when asked.
- Do not bump the pins (`TF_TAG` v1.4.10, `MODEL_REVISION` `c0c13c54…`) for a deployment. A pin change
  is a repo change: update `scripts/config.sh`, `scripts/tests/run.sh` and `CHANGELOG.md` together.
- `KV_SHARE=16` only as a test override in `scripts/local.sh`; the repo default stays 0.
- After any edit run `scripts/tests/run.sh` (syntax, shellcheck when installed, config pins,
  `DRY_RUN=1 ./start.sh`).

## Deployment prep, in order

1. **Fill the site file** on the head. From `scripts/local.sh.example`, set `HEAD_HOST`,
   `WORKER_HOST`, `LINK_SELF`, `LINK_PEER`, `LINK_IFACE`, `NCCL_IB_HCA`, `NCCL_IB_GID_INDEX`,
   `TF_ROCE_GID_INDEX`, `WORKER_LINK_IFACE`, `WORKER_NCCL_IB_HCA`, `WORKER_NCCL_IB_GID_INDEX`,
   `WORKER_TF_ROCE_GID_INDEX` (read the RoCE v2 IPv4 GID from `show_gids`), `MODEL_DIR`, `MODEL_REVISION`.
   Exported variables override `local.sh`; the defaults in `scripts/config.sh` are `dgx-spark-head` +
   `dgx-spark-worker` on `enP2p1s0f0np0`, 10.100.0.1 ↔ 10.100.0.2.
2. **Check both hosts**: 2× NVIDIA GB10 (121 GiB unified memory each), driver R580+, glibc 2.28+,
   the direct link between them, Docker on the head, `nfs-common` (`mount.nfs4`) and passwordless
   `sudo` on the worker, ssh key access head → worker, Python 3 on both hosts.
3. **Deploy the repo** to `~/.runners/red-snow-5.3-flash-dgx-spark-tp2` on the head (`WORKER_DIR` on
   the worker; `start.sh` rsyncs it). Deploy committed state, not a dirty tree.
4. **Engine on both hosts**: `scripts/fetch-engine.sh`. It verifies the sha256 of the TensorFold
   v1.4.10 release archive, extracts to `~/.local/share/tensorfold/v1.4.10`, links
   `~/.local/bin/tensorfold`, and places `libnccl.so.2` in `~/.local/share/tensorfold/nccl` (copied
   out of `nvcr.io/nvidia/pytorch:26.07-py3` when that image is present; otherwise supply a CUDA 13
   `libnccl.so.2` there — the hosts do not ship one).
5. **Secrets on the head**: `scripts/rank-key.sh` creates `rank.key` and `api.key` (0600) and copies
   both to the worker. `sha256sum` must match on both hosts.
6. **Pack on the head** at `MODEL_DIR`: 120 shards, 175,622,979,576 B, revision
   `c0c13c5492d52ec290678452abd4e8ea7010818d`. Either copy the pack or
   `tensorfold pull dakeldani/red-snow-5.3-flash-exl3@c0c13c5492d52ec290678452abd4e8ea7010818d`.
   The NFS sidecar exports it read-only to the worker; the worker does not need its own copy.
7. **Pre-flight**: `scripts/check.sh` on the head, then the same on the worker over ssh after the
   first sync. Expect `14 ok, 0 failed`: tensorfold v1.4.10, GB10, doctor, ≥ 100 GiB MemAvailable,
   disk, secrets 0600, pack (`exl3 inspect`: `mcg=37152` at 4.0 bpw), link, ports free.
8. **Dry run**: `DRY_RUN=1 ./start.sh` prints the plan and touches nothing.
9. **Start**: `./start.sh` (syncs to the worker, starts the NFS sidecar, mounts on the worker, starts
   rank 1 then rank 0, waits for `/v1/models`, runs `scripts/smoke.sh`). It prints `READY:
   http://127.0.0.1:8888/v1 (GLM-5.3-Flash)`. Logs: `~/.cache/redsnow-recipe/logs/{start.out,
   rank0.log,rank1.log}`.
10. **Teardown**: `./stop.sh` stops both ranks, unmounts the worker, stops the sidecar.

## Pitfalls that already bit us

- Launching over ssh blocks unless the command is `cd dir; cmd &` — not `cd dir && cmd &` (bash
  waits on the subshell). The scripts do this already; keep it.
- `pgrep -f` / `pkill -f` patterns match their own command line. The scripts use `[s]erve` and
  `[t]ensorfold`; keep the bracket.
- `mountpoint` blocks on a stale NFS mount. `scripts/nfs-mount.sh` reads `/proc/mounts` and falls
  back to `umount -l`.
- TensorFold 1.4.10 `tensorfold doctor` can exit 134 after printing its summary on GB10 hosts.
  Read the summary; `check.sh` does.
- `TF_KV_SHARE=2` (or 4) triggers a 1.4.10 warning and gives 6,824 pages; 16 is the engine's own
  suggestion (5,874 pages, no warning). Default stays 0.
- Memory: the model is 83.61 GiB per rank plus 4 streams, a 5 GiB prompt cache and a 6.5 GiB
  reserve. Under 100 GiB `MemAvailable` the start refuses.
- TensorFold 1.4.x refuses `--host 0.0.0.0` without `--api-key-file`.
- The pack's `chat_template.jinja` is the RED-SNOW template and embeds the operator system prompt.

## What not to touch

- Do not edit the pack. The recipe serves it as published.
- Do not add patches to TensorFold for a deployment; the engine runs the unmodified release archive.
- `scripts/start.sh` / `scripts/stop.sh` are the pair a dashboard launcher calls; keep their names
  and behavior.
