# Changelog

## 1.0.2 — 2026-12-25

- Scrubbed site hostnames and the private link subnet from the public repo: defaults are now
  `dgx-spark-head` / `dgx-spark-worker` and `10.100.0.1` / `10.100.0.2` (`scripts/config.sh`,
  `scripts/local.sh.example`, `scripts/tests/run.sh`, README, AGENTS.md). Real site values live in
  gitignored `scripts/local.sh`; a deployment with a filled `local.sh` is unaffected.

## 1.0.1 — 2026-12-26

- `scripts/config.sh`: `WORKER_LINK_IFACE`, `WORKER_NCCL_IB_HCA`, `WORKER_NCCL_IB_GID_INDEX`,
  `WORKER_TF_ROCE_GID_INDEX` (default empty → rank 1 uses the head values, so symmetric pairs are unchanged).
- `scripts/serve-rank.sh`: rank 1 applies the `WORKER_*` values when set.
- `scripts/check.sh`: role-aware link check — `ROLE=worker` swaps `LINK_SELF`/`LINK_PEER` and checks
  the worker's own interface.
- `scripts/local.sh.example` documents the overrides; `DRY_RUN=1 ./start.sh` prints the worker link.
- `docker/nfs-ganesha/Dockerfile`: create `/var/run/ganesha` so ganesha's default pid file can be opened.

## 1.0.0 — 2026-12-26

First tagged release: RED-SNOW-5.3-Flash EXL3 4 bpw (`mcg`) on two DGX Sparks at TP=2, TensorFold
v1.4.10 (release archive, sha256 pinned, no patches), own launcher (`start.sh` / `stop.sh`), NFSv4.2
sidecar, MTP drafts by default. Validated on dagul+bab (`tensorfold verify` 4/4); fidelity to the
BF16 source KLD 0.014992 / top-1 96.43%; sparkdash decode 35.41 tok/s at c=1, prefill 1,471.78 tok/s
at 4k, quality 97.7%. MIT.

## 2026-12-26 — header banner

- `assets/banner.png` pixel-art header in the README (red snow falling on `red-snow glm 5.3 - flash`).

## 2026-12-26 — Performance section

- README: sparkdash benchmarks on dagul+bab (decode, prefill, quality) added.

## 2026-12-25 — AGENTS.md

- Added `AGENTS.md`: local deployment prep for AI agents (rules, order of operations, pitfalls) and
  an agent pointer at the top of the README.

## 2026-12-25 — lowercase HF repo name

- HF pack renamed `dakeldani/RED-SNOW-5.3-Flash-EXL3-4bpw` → `dakeldani/red-snow-5.3-flash-exl3`;
  `MODEL_ID`, README, NOTICE and the tests follow. Old URLs redirect.

## 2026-12-25 — license

- License changed from Apache-2.0 to MIT, inherited from RED-SNOW's MIT.

## 2026-12-25 — initial

- Repo created: TP=2 only (head + worker DGX Spark) on upstream TensorFold **v1.4.10** (release
  archive sha256-pinned, no patches).
- Own launcher: `start.sh` / `stop.sh`, `scripts/config.sh`, `scripts/serve-rank.sh`,
  `scripts/nfs-export.sh` + `scripts/nfs-mount.sh` (userspace NFSv4.2 Ganesha sidecar),
  `scripts/fetch-engine.sh`, `scripts/check.sh`, `scripts/rank-key.sh`, `scripts/smoke.sh`.
- Default weight `dakeldani/red-snow-5.3-flash-exl3`; MTP drafts (pack layer 45); DFlash2
  opt-in; vision; FP8 KV pages; 1,048,576 context; 4 streams.
