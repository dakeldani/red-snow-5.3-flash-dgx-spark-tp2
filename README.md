# red-snow-5.3-flash-dgx-spark-tp2

> AI agents: read [AGENTS.md](AGENTS.md) before preparing or changing this recipe.

Serve **`dakeldani/red-snow-5.3-flash-exl3`** — a 4.0 bpw EXL3 (`mcg`) quantization of
[`Blackfrost-AI/RED-SNOW-5.3-FLASH-BF16`](https://huggingface.co/Blackfrost-AI/RED-SNOW-5.3-FLASH-BF16)
(`c0a7b6e3`), Blackfrost AI's red-team fine-tune of GLM-5.3-Flash — on **two NVIDIA DGX Sparks
(GB10) at TP=2** with the [TensorFold](https://github.com/ashhart/TensorFold) native engine.

TP=2 only: rank 0 is the head (HTTP API), rank 1 is the worker. The engine is upstream TensorFold
**v1.4.10** from its official release archive (sha256-pinned, **no patches**).

## Why this weight

`dakeldani/red-snow-5.3-flash-exl3` is the default because it is our own quant of the RED-SNOW
red-team fine-tune, checked against its own BF16 source and validated on this recipe. The base
GLM-5.3-Flash packs serve a different model.

Fidelity to the BF16 source, measured with the malaiwah quant-fidelity-suite hidden-form panel (25
contexts of 2,048 tokens, 51,175 scored positions, fp64 full-vocab KLD, this quant against RED-SNOW
BF16 captured on the same GB10 stack):

| Metric | Value | Better |
|---|---:|---|
| KL divergence (source → quant) | 0.014992 | lower |
| Top-1 token agreement | 96.43% | higher |
| Per-token KL, median / p95 / p99 / p99.9 / max | 0.000887 / 0.05466 / 0.21781 / 1.14977 / 4.77395 | lower |

The recipe loads the pack without an overlay and `tensorfold verify` passes 4/4 (repeat, drafted,
resumed, concurrent).

## Requirements

- 2× NVIDIA DGX Spark (GB10, `sm_121`), 121 GiB unified memory each, NVIDIA driver **R580+**
  (CUDA 13.0), glibc 2.28+, a direct link between the hosts (this recipe uses `enP2p1s0f0np0`,
  10.100.241.0/24).
- Docker on the head (only for the NFSv4.2 sidecar), `nfs-common` on the worker (`mount.nfs4`),
  passwordless `sudo` on the worker for the mount.
- **NCCL 2** (`libnccl.so.2`, CUDA 13) for the CUDA ranks. `scripts/fetch-engine.sh` copies it out of
  `nvcr.io/nvidia/pytorch:26.07-py3` when that image is present locally; otherwise put a
  `libnccl.so.2` in `~/.local/share/tensorfold/nccl` (or `LD_LIBRARY_PATH`).
- SSH key access from the head to the worker.
- The pack on the head: `~/runs/redsnow-exl3/pack` (120 shards, 175,622,979,576 B) — or
  `tensorfold pull dakeldani/red-snow-5.3-flash-exl3@<revision>` on each host if the worker has
  ~165 GiB free.
- Python 3 on both hosts (for `scripts/check.sh` and `scripts/smoke.sh`).

## Setup

```sh
git clone https://github.com/dakeldani/red-snow-5.3-flash-dgx-spark-tp2
cd red-snow-5.3-flash-dgx-spark-tp2
cp scripts/local.sh.example scripts/local.sh   # optional site overrides (gitignored)
```

1. **Engine** — on the head and on the worker:
   ```sh
   scripts/fetch-engine.sh
   ```
   Downloads `tensorfold-1.4.10-linux-aarch64.tar.gz`, verifies sha256
   `acb535254eb6537e51c3f3f8094c8eee58dfbfef317b642a8c4f87ba21541579`, extracts to
   `~/.local/share/tensorfold/v1.4.10`, links `~/.local/bin/tensorfold`, and places `libnccl.so.2`
   in `~/.local/share/tensorfold/nccl` (copied from the NGC PyTorch image when present).
2. **Secrets** — on the head (copies both files, mode 600, to the worker):
   ```sh
   scripts/rank-key.sh
   ```
   Creates `~/.config/tensorfold/rank.key` (rank control/liveness secret, `--rank-secret`) and
   `~/.config/tensorfold/api.key` (HTTP bearer key, `--api-key-file`; TensorFold 1.4.x refuses to
   bind a non-loopback host without an API key).
3. **Pre-flight** — on the head, then on the worker over ssh:
   ```sh
   scripts/check.sh
   ssh bab 'cd ~/.runners/red-snow-5.3-flash-dgx-spark-tp2 && scripts/check.sh'   # after the first sync
   ```
   Checks: tensorfold v1.4.10, GB10, `tensorfold doctor`, memory ≥ 100 GiB available, disk,
   secrets (0600), the pack (`tensorfold exl3 inspect`: 37,152 `mcg` groups at 4.0 bpw), the direct
   link, and that ports 8888 / 29583 / 29584 / 2049 are free.

## Serve

```sh
./start.sh          # sync to worker, NFS export, mount, rank 1, rank 0, wait /v1/models, smoke
./stop.sh           # stop both ranks, unmount, stop the NFS sidecar
```

`start.sh` ends with `READY: http://127.0.0.1:8888/v1 (GLM-5.3-Flash)`. `DRY_RUN=1 ./start.sh` prints
the plan without touching anything.

`start.sh` / `stop.sh` are the pair sparkDash's LLM-launcher panel runs (a directory holding
`start.sh` and `stop.sh`), so the lane can be started and stopped from the dashboard.

### Endpoint

OpenAI-compatible at `http://<head>:8888/v1` (`/v1/models`, `/v1/chat/completions`, `/health`,
`/memory`, `/metrics`). Every request carries `Authorization: Bearer <api.key>`:

```sh
curl -s -H "Authorization: Bearer $(cat ~/.config/tensorfold/api.key)" http://127.0.0.1:8888/v1/models
```

### Defaults (`scripts/config.sh`)

| Key | Value |
|---|---|
| Engine | TensorFold `v1.4.10` (`32e087d2…`), release archive sha256 `acb53525…541579` |
| Weight | `dakeldani/red-snow-5.3-flash-exl3` @ pinned revision; `MODEL_DIR` `~/runs/redsnow-exl3/pack` |
| Parallelism | `--tp 2 --rank {0,1} --master 10.100.241.2 --master-port 29583` (+1 control port) |
| HTTP | `--host 0.0.0.0 --port 8888 --name GLM-5.3-Flash`, `--api-key-file ~/.config/tensorfold/api.key` |
| Window / streams | `--context 1048576 --parallel 4 --prompt-cache-gib 5` |
| KV | `--kv-cache fp8` with KV pages (`TF_KV_PAGES=on`) |
| Vision | `--vision --vision-max-images 50` |
| Drafts | `DRAFTER=mtp` (pack layer 45, 4 bpw experts); `DRAFTER=dflash2` adds `--drafter <dir> --drafter-bits 4`; `DRAFTER=none` → `--no-drafts` |
| Thinking | `--no-thinking --reasoning-effort xhigh` (request `chat_template_kwargs.enable_thinking` overrides) |
| Engine env | `TENSORFOLD_MEMORY_RESERVE_GIB=6.5`, `TENSORFOLD_PREFILL_SHARE=0.68`, `TF_GLM_DENSE_BITS=8`, `TF_GLM_HEAD_BITS=16`, `TF_GLM_CLEAR_THINKING=0`, `TF_GLM_L2PF=1`, `TF_ROCE=1`, `TF_ROCE_MAX_KB=4096`, `NCCL_SOCKET_IFNAME=enP2p1s0f0np0`, `NCCL_IB_HCA=roceP2p1s0f0`, `NCCL_IB_GID_INDEX=3`, `TF_ROCE_GID_INDEX=3` |
| Chat template | the pack's own `chat_template.jinja` (RED-SNOW template, image/video branches); `--chat-template FILE` overrides |
| NFS sidecar | `rsf-nfs` (`rsf-nfs:local`), NFSv4 only, RO export of `MODEL_DIR` to 10.100.241.3 on 10.100.241.2:2049 |

New TensorFold 1.4.10 switches to evaluate (off by default): `TF_GLM_GRAPHS=1`, `TF_GLM_PDL=1`,
`TF_GLM_MOE_DIRECT=1`, `TF_GLM_DSA_COLUMNS`, `TF_GLM_KV_SPLIT=1`, `TF_GLM_MTP_CHAIN=1`,
`TF_GLM_CHUNK_SOLO=4096`, `TF_GLM_REQUEST_STARTS=1`, `TF_GLM_KV_LIVE_HALF=1`, `TF_GLM_VISION_HOST=1`,
`TF_GLM_PRICED_WINDOWS`, `TF_GLM_DRAFT_NOISE`, `TF_GLM_DFLASH2_ONE_SYNC`, and `KV_SHARE=2` at TP=2.

### Notes

- The pack's `chat_template.jinja` is the RED-SNOW template (it embeds the operator system prompt).
- `generation_config.json` is the source's: `temperature` 0.7, `top_p` 0.95, eos `[154820, 154827, 154829]`.
- The pack is `exl3` bits 4 `mcg`, head 16, with the MTP layer 45 and the vision tower; verify it with
  `tensorfold exl3 inspect ~/runs/redsnow-exl3/pack` (37,152 `mcg` groups, 4.0 bpw).
- TensorFold 1.4.10's `tensorfold doctor` can exit 134 after printing its summary on GB10 hosts;
  `scripts/check.sh` reads the summary.
- `scripts/local.sh` (gitignored) holds site overrides; values use `VAR="${VAR:-…}"` so exported
  variables win.

## Performance

Sparkdash benchmarks on two DGX Sparks (TP=2), 2026-12-26 UTC, served as `GLM-5.3-Flash`.

Decode, concurrency 1–4, thinking on, 400 tokens, prose prompt:

| Concurrency | Decode tok/s per stream | Aggregate tok/s | TTFT ms |
|---:|---:|---:|---:|
| 1 | 35.41 | 35.41 | 388.8 |
| 2 | 19.25 | 38.05 | 600.8 |
| 3 | 15.63 | 45.99 | 798.9 |
| 4 | 13.63 | 52.76 | 1017.0 |

Prefill, TTFT method, 3 samples (2 at 65k):

| Prompt tokens | Prefill tok/s |
|---:|---:|
| 4,294 | 1,471.78 |
| 8,390 | 1,399.3 |
| 16,579 | 1,360.44 |
| 32,966 | 1,337.25 |
| 65,736 | 1,323.0 |

Quality, the sparkdash quality bench run labelled `red-snow-5.3-flash-exl3` (partial: cancelled at
636 of 1,238 items):

| Category | Passed | Total | % | 95% CI |
|---|---:|---:|---:|---|
| qa | 149 | 150 | 99.3 | 96.3–99.9 |
| reason | 198 | 200 | 99.5 | 97.2–99.9 |
| arith | 198 | 200 | 99.0 | 96.4–99.7 |
| track | 65 | 86 | 92.9 | 84.3–96.9 |
| Overall | | | 97.7 | 95.9–99.1 |

## Troubleshooting

- **`refusing to bind non-loopback host '0.0.0.0' without an API key`** — `~/.config/tensorfold/api.key`
  is missing or not passed: run `scripts/rank-key.sh`.
- **`--rank-secret` refused** — the file must exist, be mode 600 and identical on both hosts
  (`sha256sum ~/.config/tensorfold/rank.key`).
- **NFS mount fails** — check `docker logs rsf-nfs`, that port 2049 is listening on `10.100.241.2`,
  and that the worker can reach `10.100.241.2` (`ping`).
- **Startup refuses for memory** — read the engine's `model … GiB; … left after a … reserve` line in
  `~/.cache/redsnow-recipe/logs/rank0.log`; lower `--prompt-cache-gib`, `--parallel` or `--context`.
- **`libnccl.so.2 is required for CUDA ranks`** — `scripts/fetch-engine.sh` places it in
  `~/.local/share/tensorfold/nccl`; `scripts/serve-rank.sh` adds that dir to `LD_LIBRARY_PATH`.
- **NCCL hangs** — check `NCCL_SOCKET_IFNAME=enP2p1s0f0np0`, `NCCL_IB_HCA=roceP2p1s0f0`,
  `NCCL_IB_GID_INDEX=3` (the RoCE v2 IPv4 GID of 10.100.241.x on both hosts, see `show_gids`), and
  that ports 29583/29584 are open between the hosts.

## Attributions

- **[TensorFold](https://github.com/ashhart/TensorFold)** by Ash Hart and the TensorFold contributors
  — Apache-2.0 from 0.6.0 (earlier releases MIT). The inference engine, native Zig/CUDA server, EXL3
  kernels, speculative verification and OpenAI-compatible API; pinned at v1.4.10, run unmodified from
  the official release archive.
- **[ExLlamaV3](https://github.com/turboderp-org/exllamav3)** by turboderp — MIT; the EXL3 format and
  the v1.6.6 converter used to build the pack.
- **[sfxnz/GLM-5.3-Flash-EXL3-4bpw-TensorFold-2x-DGX-Spark](https://github.com/sfxnz/GLM-5.3-Flash-EXL3-4bpw-TensorFold-2x-DGX-Spark)**
  — MIT; the `quant/` recipe (`experts4.yaml`), `assemble.py` and `check_layout.py` used to build and
  verify the pack.
- **[malaiwah/quant-fidelity-suite](https://github.com/malaiwah/quant-fidelity-suite)** — MIT; the
  hidden-form panel used to check the pack against its BF16 source.
- **[zai-org/GLM-5.3-Flash](https://huggingface.co/zai-org/GLM-5.3-Flash)** — MIT; the base
  architecture and weights.
- **[Blackfrost-AI/RED-SNOW-5.3-FLASH-BF16](https://huggingface.co/Blackfrost-AI/RED-SNOW-5.3-FLASH-BF16)**
  — MIT; the fine-tuned BF16 source.
- **[incoai/GLM-5.3-Flash-DFlash2](https://huggingface.co/incoai/GLM-5.3-Flash-DFlash2)** —
  CC BY-NC-ND 4.0; optional external drafter (`DRAFTER=dflash2`), downloaded by the user, never
  redistributed here.
- **[NFS-Ganesha](https://github.com/nfs-ganesha/nfs-ganesha)** (LGPL-3.0), NVIDIA CUDA, Zig, xgrammar,
  libjpeg-turbo, libwebp — under their own licences.

Full notices: [NOTICE.md](NOTICE.md) and [CREDITS.md](CREDITS.md).

## License

MIT — see [LICENSE](LICENSE).
