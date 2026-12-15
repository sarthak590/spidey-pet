#!/usr/bin/env bash
# ==============================================================================
# One-Command MLOps Retraining Pipeline
#
# Run this anytime after editing `personal_data/profile.md` or adding custom
# examples to `finetune/generate_dataset.py`!
# ==============================================================================
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_ROOT"

PYTHON="$PROJECT_ROOT/.venv/bin/python"

echo "============================================================"
echo " Spidey-Pet One-Command Personal Retrain"
echo "============================================================"

echo ""
echo "[1/4] Regenerating train.jsonl & valid.jsonl from personal_data/profile.md..."
"$PYTHON" "$PROJECT_ROOT/finetune/generate_dataset.py"

echo ""
echo "[2/4] Fine-tuning Llama 3.2 LoRA adapters on Apple M4 GPU..."
bash "$PROJECT_ROOT/finetune/train_lora.sh"

echo ""
echo "[3/4] Fusing LoRA weights & importing 'spidey-llama' into Ollama..."
bash "$PROJECT_ROOT/finetune/export_to_ollama.sh"

echo ""
echo "[4/4] Verifying 'spidey-llama' live via Ollama HTTP API..."
"$PYTHON" "$PROJECT_ROOT/finetune/verify_ollama.py"

echo ""
echo "============================================================"
echo " ALL DONE! Your upgraded 'spidey-llama' is live."
echo " SpideyPet.app will automatically use the updated model!"
echo "============================================================"
