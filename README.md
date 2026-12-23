# llama-swap-3090

[llama-swap](https://github.com/mostlygeek/llama-swap) with a second llama.cpp server, `llama-server-3090`, patched to run **Qwen4-35B-A3B** fast on one RTX 3090 (24 GB). The stock `llama-server` of the base image is untouched, so other models keep working as before.

All the speed work is [feveromo/qwen4-3090](https://github.com/feveromo/qwen4-3090)'s. This repository only packages it with llama-swap, with every version pinned.

## Image

`ghcr.io/jordanolivet/llama-swap-3090`

| Tag | What it is |
|---|---|
| `latest` | the last version checked on a real card |
| `unified-cuda13-<date>-<recipe commit>` | one fixed version: the llama-swap image it is built on and the `qwen4-3090` commit |

It needs an NVIDIA driver for CUDA 13, an Ampere card (the kernels of `llama-server-3090` are compiled for the RTX 30 series only) and a CPU with AVX2. No model is included.

## Use

Use it in place of the `ghcr.io/mostlygeek/llama-swap` image and call `llama-server-3090` in the llama-swap config:

```yaml
models:
  qwen4-35b-a3b:
    cmd: |
      llama-server-3090
      --host 127.0.0.1 --port ${PORT}
      --model /models/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf
      --mmproj /models/mmproj-F16.gguf --mmproj-offload-compute
      --ctx-size 262144 --parallel 1 --no-context-shift
      --n-gpu-layers all --fit off --flash-attn on --lazy-mode on
      --cache-type-k q4_0 --cache-type-v q4_0 --cache-type-k-idx q4_0
      --batch-size 2048 --ubatch-size 2048
      --spec-type draft-mtp --spec-draft-n-max 2 --spec-draft-n-ubatch 512 --spec-draft-sampling probabilistic
      --spec-draft-type-k q4_0 --spec-draft-type-v q4_0
      --spec-draft-vocab /opt/llama-3090/draft-vocab.txt --spec-draft-vocab-n 16384
      --jinja --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0
```

Measured on an RTX 3090 at 300 W, on replayed coding-agent sessions with thinking on, vision loaded:

| Weights | Context | Generation at 120k | VRAM still free, context full |
|---|---|---|---|
| Unsloth `UD-IQ4_XS` | 256k | 243 tok/s | 1.5 GB |
| The 3-bit graft of `qwen4-3090` | 512k | 239 tok/s | 2.8 GB |

Known limit: a request that turns thinking off the Anthropic way (`"thinking": {"type": "disabled"}`) is ignored; `chat_template_kwargs.enable_thinking=false` works.

## Build

`docker build -t llama-swap-3090 --build-arg JOBS=$(nproc) .`, or the `Image` workflow, started by hand. To follow a llama-swap release, change `LLAMA_SWAP_TAG` in the `Dockerfile`, run the workflow (about 25 minutes), check the dated image, then run it again with `promote` ticked: `latest` moves to that same image, nothing is rebuilt.

## Licences

The files of this repository are under the MIT licence. The image also contains, each under its own terms: llama-swap and llama.cpp (MIT), feveromo/qwen4-3090 (MIT), the other servers of the llama-swap image, and NVIDIA CUDA runtime libraries, unmodified, under the [CUDA EULA](https://docs.nvidia.com/cuda/eula/index.html). The texts for `llama-server-3090` are in `/opt/llama-3090/licenses`.

Not affiliated with NVIDIA, llama-swap, llama.cpp or feveromo.
