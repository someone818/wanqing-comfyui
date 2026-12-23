# Qwen Image 2.1 uncensored (NoctQ V4 int8 ConvRot) + text encoder + VAE,
# ComfyUI v0.49.0 on runpod/worker-comfyui:5.10.0-base, models baked in
# (no network volume). Edit workflow uses reference image for fixed face.
# 2026-12-24 rebuild: layer on the previous production digest (identical
# models/ComfyUI) and add (a) official Qwen-Image-2.1 Turbo LoRA
# (Comfy-Org repack, avg-rank-178 bf16, 8 steps CFG 1 with the official
# ManualSigmas schedule) into models/loras, (b) SageAttention v2.2.0
# compiled for Blackwell sm_120 + ComfyUI-KJNodes (enable per-workflow via
# PathchSageAttentionKJ, sageattn_qk_int8_pv_fp16_cuda; global
# --use-sage-attention routes sm_120 to fp8++ which black-frames).
# PyPI sageattention is only 1.0.6 (broken on Blackwell); 2.2.0 is
# source-only and needs nvcc >= 12.8 for sm_120, hence the builder stage.
# TORCH_CUDA_ARCH_LIST=12.0 lets it AOT-compile on a GPU-less runner.
# Original from-scratch recipe: base worker-comfyui:5.10.0-base, checkout
# ComfyUI v0.49.0 (base ships 0.34, lacks TextEncodeQwenImage21), download
# NoctQ_V4_int8_convrot.safetensors (Noctaluna/Noct-Q-Uncensored-Qwen-Image-2.1),
# qwen3vl_8b_int8_convrot.safetensors + qwen_image_2.1_vae_bf16.safetensors
# (Comfy-Org/Qwen-Image-2.1) from Hugging Face into models/.
FROM nvidia/cuda:12.8.1-devel-ubuntu24.04 AS sage-builder
ENV DEBIAN_FRONTEND=noninteractive PIP_BREAK_SYSTEM_PACKAGES=1
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends \
      python3.12 python3.12-dev python3-pip git build-essential ninja-build && \
    rm -rf /var/lib/apt/lists/* && python3 --version && nvcc --version | tail -1
RUN pip install -q --no-cache-dir torch==2.11.0 --index-url https://download.pytorch.org/whl/cu128 && \
    pip install -q --no-cache-dir packaging setuptools wheel ninja && \
    python3 -c "import torch; print(torch.__version__, torch.version.cuda)"
RUN git clone -q --depth 1 --branch v2.2.0 https://github.com/thu-ml/SageAttention.git /tmp/SageAttention && \
    cd /tmp/SageAttention && git rev-parse HEAD && \
    TORCH_CUDA_ARCH_LIST=12.0 MAX_JOBS=3 pip wheel -q --no-cache-dir --no-build-isolation -w /wheels . && \
    ls -lh /wheels

FROM ghcr.io/someone818/wanqing-comfyui@sha256:5af2af3d0bbf05e7fd1b045133f065559b5e7e154e58cf31c354a6202dab01ec
# Triton JIT-compiles a launcher at runtime on the SageAttention path and
# needs a C compiler + Python headers; the base worker image has neither.
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends \
      gcc python3.12-dev && rm -rf /var/lib/apt/lists/*
COPY --from=sage-builder /wheels/ /tmp/wheels/
RUN pip install -q --no-cache-dir --no-deps /tmp/wheels/*.whl && rm -rf /tmp/wheels && \
    python3 -c "import torch, sageattention; from sageattention import sageattn_qk_int8_pv_fp16_cuda; print('torch', torch.__version__, 'sageattention import OK')"
RUN git clone -q --depth 1 https://github.com/kijai/ComfyUI-KJNodes.git /comfyui/custom_nodes/ComfyUI-KJNodes && \
    cd /comfyui/custom_nodes/ComfyUI-KJNodes && git rev-parse HEAD && \
    pip install -q --no-cache-dir -r requirements.txt && \
    grep -rl PathchSageAttentionKJ /comfyui/custom_nodes/ComfyUI-KJNodes/nodes | head -3
RUN mkdir -p /comfyui/models/loras && \
    wget -q -O /comfyui/models/loras/qwen_image_2.1_turbo_lora_avg_rank_178_bf16.safetensors \
      "https://huggingface.co/Comfy-Org/Qwen-Image-2.1/resolve/main/loras/qwen_image_2.1_turbo_lora_avg_rank_178_bf16.safetensors" && \
    ls -lh /comfyui/models/loras /comfyui/models/diffusion_models && df -h /
