# Credits

This recipe is maintained by dakeldani. It builds on the work below. Licence terms and required
notices are in [NOTICE.md](NOTICE.md); this repository's own licence is in [LICENSE](LICENSE).

## Engine

- **[TensorFold](https://github.com/ashhart/TensorFold)** by Ash Hart and its contributors: the
  inference engine, native Zig/CUDA server, EXL3 kernels, speculative verification, and
  OpenAI-compatible API. Pinned at **v1.4.10** (`32e087d24ca4fac4c1f20ffdad836a561830d492`), run from
  the unmodified official release archive. TensorFold's own README and `THIRD_PARTY_NOTICES.md` list
  its contributors and sources.

## Pack provenance

- **[ExLlamaV3](https://github.com/turboderp-org/exllamav3)** by turboderp (MIT): the EXL3 format and
  the v1.6.6 converter used to build the 4 bpw `mcg` pack.
- **[sfxnz/GLM-5.3-Flash-EXL3-4bpw-TensorFold-2x-DGX-Spark](https://github.com/sfxnz/GLM-5.3-Flash-EXL3-4bpw-TensorFold-2x-DGX-Spark)**
  (MIT): the `quant/` recipe (`experts4.yaml`), `assemble.py` and `check_layout.py` used to build and
  verify the pack.
- **[malaiwah/quant-fidelity-suite](https://github.com/malaiwah/quant-fidelity-suite)** (MIT): the
  hidden-form panel used to check the pack against its BF16 source.

## Models (not in this repository)

- **[Z.ai](https://huggingface.co/zai-org/GLM-5.3-Flash)**: GLM-5.3-Flash, its architecture and base
  weights (MIT).
- **[Blackfrost AI](https://huggingface.co/Blackfrost-AI/RED-SNOW-5.3-FLASH-BF16)**: the RED-SNOW
  fine-tune (MIT).
- **[Inco AI](https://huggingface.co/incoai/GLM-5.3-Flash-DFlash2)**: optional DFlash2 drafter weights
  (CC BY-NC-ND 4.0, for research and evaluation). Downloaded by the user, never redistributed here.

## Engine documentation this recipe relies on

TensorFold's own recipes and guides: `docs/recipes/glm-5.3-flash-cuda.md`,
`docs/recipes/multi-gpu-spark-cluster.md`, `docs/run-guide.md`, `docs/serve-config.md`.
