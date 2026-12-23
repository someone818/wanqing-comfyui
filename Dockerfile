FROM runpod/worker-comfyui:5.10.0-base
# Qwen Image 2.1 uncensored (Noct Q V4 int8) + text encoder + VAE, baked in.
# No network volume needed. Edit workflow uses reference image for fixed face.
# Base image ships ComfyUI 0.34 which lacks TextEncodeQwenImage21 (needs 0.37+).
RUN cd /comfyui && git fetch --depth 1 origin tag v0.49.0 && git checkout -f v0.49.0 && \
    pip install -q -r requirements.txt && \
    grep -rl TextEncodeQwenImage21 /comfyui/comfy /comfyui/comfy_extras | head -3
RUN mkdir -p /comfyui/models/diffusion_models /comfyui/models/text_encoders /comfyui/models/vae && \
    wget -q -O /comfyui/models/diffusion_models/NoctQ_V4_int8_convrot.safetensors \
      "https://huggingface.co/Noctaluna/Noct-Q-Uncensored-Qwen-Image-2.1/resolve/main/NoctQ_V4_int8_convrot.safetensors" && \
    wget -q -O /comfyui/models/text_encoders/qwen3vl_8b_int8_convrot.safetensors \
      "https://huggingface.co/Comfy-Org/Qwen-Image-2.1/resolve/main/text_encoders/qwen3vl_8b_int8_convrot.safetensors" && \
    wget -q -O /comfyui/models/vae/qwen_image_2.1_vae_bf16.safetensors \
      "https://huggingface.co/Comfy-Org/Qwen-Image-2.1/resolve/main/vae/qwen_image_2.1_vae_bf16.safetensors" && \
    ls -lh /comfyui/models/diffusion_models /comfyui/models/text_encoders /comfyui/models/vae
