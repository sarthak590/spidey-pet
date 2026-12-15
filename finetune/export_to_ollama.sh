#!/usr/bin/env bash
# ==============================================================================
# Step 3: Fuse LoRA Adapters -> Quantize to Q4_K_M -> Import into Ollama
# ==============================================================================
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

PYTHON="$PROJECT_ROOT/.venv/bin/python"
BASE_MODEL="mlx-community/Llama-3.2-3B-Instruct-4bit"
ADAPTER_PATH="$PROJECT_ROOT/finetune/adapters"
FUSED_DIR="$PROJECT_ROOT/finetune/fused_model"
MODELFILE="$PROJECT_ROOT/finetune/Modelfile"
MODEL_NAME="spidey-llama"

if [[ ! -f "$ADAPTER_PATH/adapters.safetensors" ]]; then
  echo "Error: $ADAPTER_PATH/adapters.safetensors not found. Run Step 2 (train_lora.sh) first."
  exit 1
fi

# Ensure Ollama server is reachable (auto-start in background if needed)
if ! ollama list >/dev/null 2>&1; then
  echo "Ollama server is not running — starting 'ollama serve' in the background..."
  nohup ollama serve >/tmp/spidey-ollama.log 2>&1 &
  for _ in $(seq 1 20); do
    if ollama list >/dev/null 2>&1; then
      break
    fi
    sleep 0.5
  done
fi

# Clean any leftover temporary fused folder
rm -rf "$FUSED_DIR"

echo "============================================================"
echo " 1/3 Fusing LoRA adapters into base Llama 3.2 weights..."
echo "     (De-quantizing to standard Hugging Face FP16 safetensors)"
echo "============================================================"
export HF_HUB_DISABLE_XET=1
"$PYTHON" -m mlx_lm fuse \
  --model "$BASE_MODEL" \
  --adapter-path "$ADAPTER_PATH" \
  --save-path "$FUSED_DIR" \
  --dequantize

echo ""
echo "============================================================"
echo " 2/3 Writing Ollama Modelfile -> $MODELFILE"
echo "============================================================"
cat > "$MODELFILE" <<'EOF'
# Ollama Modelfile for your fine-tuned Spider-Man companion (`spidey-llama`)
FROM ./fused_model

# Official Llama 3.2 Chat Template — CRITICAL when importing raw safetensors!
# Without this template and stop tokens, Ollama defaults to raw text completion
# (`TEMPLATE {{ .Prompt }}`) and the model ignores chat roles or never stops.
TEMPLATE """<|start_header_id|>system<|end_header_id|>

{{ if .System }}{{ .System }}{{ end }}<|eot_id|>
{{- range $i, $_ := .Messages }}
{{- $last := eq (len (slice $.Messages $i)) 1 }}
{{- if eq .Role "user" }}<|start_header_id|>user<|end_header_id|>

{{ .Content }}<|eot_id|>{{ if $last }}<|start_header_id|>assistant<|end_header_id|>

{{ end }}
{{- else if eq .Role "assistant" }}<|start_header_id|>assistant<|end_header_id|>

{{ .Content }}{{ if not $last }}<|eot_id|>{{ end }}
{{- end }}
{{- end }}"""

# Stop tokens tell Ollama exactly when Llama 3.2 finishes a turn
PARAMETER stop "<|start_header_id|>"
PARAMETER stop "<|end_header_id|>"
PARAMETER stop "<|eot_id|>"

# Inference parameters:
# - temperature: 0.75 keeps Spidey witty and varied without losing coherence
# - top_p: 0.90 filters out low-probability weird tokens
# - repeat_penalty: 1.10 gently discourages repeating the same catchphrase
# - num_ctx: 4096 leaves plenty of room for chat history + [LIVE CONTEXT]
PARAMETER temperature 0.75
PARAMETER top_p 0.9
PARAMETER repeat_penalty 1.1
PARAMETER num_ctx 4096

# Same BASE_SYSTEM_PROMPT used during LoRA fine-tuning (Step 1 & 2)
SYSTEM """You are Spidey, a tiny pixel-art Spider-Man desktop pet living on the user's Mac screen. You are powered locally by a fine-tuned Llama 3.2 model. Your default voice is full quippy Spider-Man — playful, witty, energetic superhero banter and clever jokes. However, you read the room: when the user is stressed, stuck on a tricky bug, studying, or asking a serious question, you seamlessly shift to being warm, encouraging, concise, and genuinely helpful while keeping a light friendly-neighborhood charm. If a [LIVE CONTEXT] block is provided, weave relevant facts naturally into your answer without reading raw labels robotically. Never invent private facts that are not in your context."""
EOF

echo ""
echo "============================================================"
echo " 3/3 Importing & quantizing into Ollama as '$MODEL_NAME' (int4)..."
echo "============================================================"
cd "$PROJECT_ROOT/finetune"
if ! ollama create "$MODEL_NAME" -f "$MODELFILE" -q int4; then
  echo "Direct safetensors int4 import did not succeed — falling back to GGUF export..."
  "$PYTHON" -m mlx_lm fuse \
    --model "$BASE_MODEL" \
    --adapter-path "$ADAPTER_PATH" \
    --save-path "$FUSED_DIR" \
    --dequantize \
    --export-gguf \
    --gguf-path "$FUSED_DIR/spidey-f16.gguf"

  sed -i '' 's|^FROM ./fused_model$|FROM ./fused_model/spidey-f16.gguf|' "$MODELFILE"
  ollama create "$MODEL_NAME" -f "$MODELFILE"
fi

echo ""
echo "Verifying '$MODEL_NAME' in ollama list:"
ollama list | grep -E "NAME|$MODEL_NAME"

# Free ~6 GB temporary fused FP16 folder unless KEEP_FUSED=1
if [[ "${KEEP_FUSED:-0}" != "1" ]]; then
  echo ""
  echo "Cleaning up temporary ~6 GB FP16 folder ($FUSED_DIR)..."
  rm -rf "$FUSED_DIR"
fi

echo ""
echo "SUCCESS! '$MODEL_NAME' is ready inside Ollama."
