#!/usr/bin/env bash
# ==============================================================================
# Step 2: Run Apple MLX LoRA Fine-Tuning on your M4 Mac
# ==============================================================================
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

PYTHON="$PROJECT_ROOT/.venv/bin/python"

if [[ ! -x "$PYTHON" ]]; then
  echo "Creating local Python virtual environment (.venv)..."
  python3 -m venv "$PROJECT_ROOT/.venv"
  "$PROJECT_ROOT/.venv/bin/pip" install --upgrade pip mlx-lm Pillow
fi

# Make sure dataset exists (regenerate if missing)
if [[ ! -f "$PROJECT_ROOT/dataset/train.jsonl" || ! -f "$PROJECT_ROOT/dataset/valid.jsonl" ]]; then
  echo "Dataset not found — running Step 1 dataset generator..."
  "$PYTHON" "$PROJECT_ROOT/finetune/generate_dataset.py"
fi

# Start clean so old adapters don't mix with a fresh training run
rm -rf "$PROJECT_ROOT/finetune/adapters"
mkdir -p "$PROJECT_ROOT/finetune/adapters"

# Use standard resumable HTTPS instead of hf-xet (avoids transient CAS chunk errors)
export HF_HUB_DISABLE_XET=1
export HF_HUB_DOWNLOAD_TIMEOUT=120

echo "============================================================"
echo " Starting MLX LoRA Fine-Tuning on Apple Silicon GPU"
echo " Config  : finetune/lora_config.yaml"
echo " Dataset : dataset/ (train.jsonl + valid.jsonl)"
echo " Output  : finetune/adapters/"
echo "============================================================"

"$PYTHON" -m mlx_lm lora --config "$PROJECT_ROOT/finetune/lora_config.yaml"

echo ""
echo "Training complete! Saved LoRA adapters:"
ls -lh "$PROJECT_ROOT/finetune/adapters"
