# NOTICE

red-snow-5.3-flash-dgx-spark-tp2 — RED-SNOW-5.3-Flash EXL3 4bpw on two DGX Sparks (TP=2)
Copyright 2026 dakeldani. Licensed under the MIT License (see [LICENSE](LICENSE)).

This recipe builds on third-party work that keeps its own licence. If you redistribute it or a
modified version, keep this notice and the notices below; where a third-party licence asks for
changes to be stated (Apache-2.0, section 4, for TensorFold), state them. People and projects are
credited in [CREDITS.md](CREDITS.md).

## What is in this repository, and what is not

This repository holds a recipe: shell scripts, a small Dockerfile for an NFS sidecar, and
documentation. It does not contain TensorFold, model weights, or binaries. The LICENSE above does
not cover third-party work this recipe downloads, or change that work's terms.

## TensorFold

https://github.com/ashhart/TensorFold, by Ash Hart and the TensorFold contributors.
Apache-2.0 from 0.6.0 (`LICENSE`; releases up to 0.5.0 were MIT-licensed — `LICENSES/MIT.txt` there).

This recipe downloads the TensorFold v1.4.10 release archive
(`tensorfold-1.4.10-linux-aarch64.tar.gz`, sha256
`acb535254eb6537e51c3f3f8094c8eee58dfbfef317b642a8c4f87ba21541579`) and runs its
`tensorfold-native` binary unmodified. TensorFold's `LICENSE`, `NOTICE`, `THIRD_PARTY_NOTICES.md` and
`LICENSES/` ship inside the archive; keep them with any copy of the binary.

## Formats and tools

- **ExLlamaV3** (https://github.com/turboderp-org/exllamav3) by turboderp, MIT — the EXL3 quantization
  format and converter (`exllamav3` v1.6.6) used to build the pack.
- **sfxnz/GLM-5.3-Flash-EXL3-4bpw-TensorFold-2x-DGX-Spark**
  (https://github.com/sfxnz/GLM-5.3-Flash-EXL3-4bpw-TensorFold-2x-DGX-Spark), MIT — the `quant/`
  recipe (`experts4.yaml`), `assemble.py` and `check_layout.py` used to build and verify the pack.
- **malaiwah/quant-fidelity-suite** (https://github.com/malaiwah/quant-fidelity-suite), MIT — the
  hidden-form fidelity panel run on the pack.

## Models (not in this repository)

- **zai-org/GLM-5.3-Flash** (https://huggingface.co/zai-org/GLM-5.3-Flash), MIT — base architecture
  and weights.
- **Blackfrost-AI/RED-SNOW-5.3-FLASH-BF16**
  (https://huggingface.co/Blackfrost-AI/RED-SNOW-5.3-FLASH-BF16), MIT — the fine-tuned BF16 source.
- **dakeldani/RED-SNOW-5.3-Flash-EXL3-4bpw**
  (https://huggingface.co/dakeldani/RED-SNOW-5.3-Flash-EXL3-4bpw), MIT — the EXL3 4bpw pack this
  recipe serves.
- **incoai/GLM-5.3-Flash-DFlash2** (https://huggingface.co/incoai/GLM-5.3-Flash-DFlash2),
  CC BY-NC-ND 4.0 — optional external drafter (`DRAFTER=dflash2`), downloaded by the user, never
  redistributed here.

## Build and runtime

[NVIDIA CUDA](https://developer.nvidia.com/cuda-toolkit), [NFS-Ganesha](https://github.com/nfs-ganesha/nfs-ganesha)
(LGPL-3.0), [Zig](https://ziglang.org), [xgrammar](https://github.com/mlc-ai/xgrammar),
[libjpeg-turbo](https://libjpeg-turbo.org) and [libwebp](https://developers.google.com/speed/webp),
under their own licences.
