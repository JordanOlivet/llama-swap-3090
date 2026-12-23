# llama-swap plus the llama.cpp of feveromo/qwen4-3090, installed next to the stock one as llama-server-3090.
# To follow a llama-swap release, change LLAMA_SWAP_TAG; the published date tag is read from it.
ARG LLAMA_SWAP_TAG=unified-cuda13-2026-12-22

FROM nvidia/cuda:13.1.1-devel-ubuntu24.04 AS build
RUN apt-get update && apt-get install -y --no-install-recommends cmake ninja-build git ca-certificates libssl-dev && rm -rf /var/lib/apt/lists/*
ARG RECIPE=3c0d9c1305ea5de7a04a3d6c11b9965950989631 LLAMA_CPP=418fe97b5f01b11eeb89f30d8a0459433edbf1d2
RUN git clone -q https://github.com/feveromo/qwen4-3090.git /recipe && git -C /recipe checkout -q $RECIPE \
 && echo "a636a3ebb77da5783a88b13bc75776fe10c07523591108b2fa9d51a81fab2933  /recipe/patches/runtime-qwen4-3090-20261213.patch" | sha256sum -c \
 && git init -q /llama && cd /llama && git fetch -q --depth 1 https://github.com/ggml-org/llama.cpp.git $LLAMA_CPP && git checkout -q FETCH_HEAD \
 && git apply /recipe/patches/runtime-qwen4-3090-20261213.patch
# GGML_NATIVE off: the image must not depend on the CPU of the machine that builds it. AVX2 level: Ryzen, or Intel since Haswell.
# No libcuda.so in a build container, hence the linker flag: the driver brings it at run time.
ARG JOBS=4
RUN cd /llama && cmake -G Ninja -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES=86-real -DGGML_CUDA=ON \
  -DGGML_NATIVE=OFF -DGGML_SSE42=ON -DGGML_AVX=ON -DGGML_AVX2=ON -DGGML_BMI2=ON -DGGML_FMA=ON -DGGML_F16C=ON \
  -DGGML_CUDA_GRAPHS=ON -DGGML_CUDA_FA=ON -DGGML_CUDA_FA_ALL_QUANTS=OFF "-DGGML_CUDA_FA_QUANTS=q4_0-q4_0;q8_0-q8_0;f16-f16;bf16-bf16;f8_e4m3-f8_e4m3" \
  -DGGML_CUDA_COMPRESSION_MODE=size -DGGML_CUDA_NCCL=OFF -DGGML_CPU_REPACK=ON -DGGML_LLAMAFILE=ON -DGGML_BACKEND_DL=OFF -DBUILD_SHARED_LIBS=ON \
  -DLLAMA_BUILD_UI=OFF -DCMAKE_EXE_LINKER_FLAGS=-Wl,--allow-shlib-undefined && cmake --build build --target llama-server --parallel $JOBS
RUN mkdir /licenses && cp /recipe/LICENSE /licenses/qwen4-3090.LICENSE && cp /llama/LICENSE /licenses/llama.cpp.LICENSE \
 && cp /NGC-DL-CONTAINER-LICENSE /licenses/nvidia-cuda-container.LICENSE

FROM ghcr.io/mostlygeek/llama-swap:${LLAMA_SWAP_TAG}
COPY --from=build /llama/build/bin /opt/llama-3090
COPY --from=build /recipe/draft-vocab-generic.txt /opt/llama-3090/draft-vocab.txt
COPY --from=build /licenses /opt/llama-3090/licenses
# The CUDA libraries it was compiled against; the base image carries another version for its own binaries.
COPY --from=build /usr/local/cuda/lib64/libcudart.so.13 /usr/local/cuda/lib64/libcublas.so.13 /usr/local/cuda/lib64/libcublasLt.so.13 /opt/llama-3090/
RUN printf '#!/bin/sh\nLD_LIBRARY_PATH=/opt/llama-3090:$LD_LIBRARY_PATH exec /opt/llama-3090/llama-server "$@"\n' > /usr/local/bin/llama-server-3090 \
 && chmod +x /usr/local/bin/llama-server-3090 \
 && ! LD_LIBRARY_PATH=/opt/llama-3090:$LD_LIBRARY_PATH ldd /opt/llama-3090/llama-server | grep 'not found' | grep -v libcuda.so
LABEL org.opencontainers.image.source=https://github.com/JordanOlivet/llama-swap-3090 \
      org.opencontainers.image.description="llama-swap with a llama.cpp patched for Qwen4-35B-A3B on an RTX 3090"
