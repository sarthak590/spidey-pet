# 🕷️ Spidey-Pet — Local Fine-Tuned Llama 3.2 macOS Desktop Companion

A 100% local, privacy-first AI desktop pet for **Apple Silicon Macs** — combining **Apple MLX LoRA fine-tuning** on Llama 3.2 3B, **Ollama** local serving, procedural **pixel-art sprites**, and a lightweight **native SwiftUI / AppKit** floating companion app with a cloudy Spidey-Sense chat bubble and optional thinking music.

![Spidey-Pet Sprite Sheet](sprites/preview_sheet.png)

---

## Highlights

- **Hybrid Personalization (LoRA + Read-Only Local Context):**
  - **LoRA Fine-Tuning (`mlx-lm`):** Trains ~0.1% of Llama 3.2 3B parameters on Apple Silicon Unified Memory (~2.5 min on M4) to bake in a quippy Spider-Man voice that smoothly shifts to warm, focused help when you're stuck or stressed.
  - **Read-Only Live Context:** Injects your editable `personal_data/profile.md`, keyword-matched snippets from `personal_data/notes/*.{md,txt}`, live Mac battery (`IOKit`), time, and last active app (`NSWorkspace`) — without ever leaving `localhost`.
- **Native macOS Desktop Pet (`SpideyPet.app`, <1 MB binary):**
  - Crisp 2× (`144×144`) nearest-neighbor pixel-art Spider-Man that walks your screen floor, climbs the full height of left/right walls, hangs upside-down from the top on a pixel web strand, sleeps until disturbed, and stands still when clicked.
  - Organic puffy red-and-blue **cloudy Spidey-Sense chat bubble** with feathered mist edges, streaming token replies, silent background `ollama serve` startup, and Menu Bar controls.
  - **Thinking Music (`AVAudioPlayer`):** Drop any `.mp3` at `personal_data/thinking.mp3` (or `personal_data/spidey_music.mp3`) to play background thinking music automatically while Spidey generates answers, with a 1-click mute toggle.
- **Privacy by Design:** Zero cloud APIs, zero telemetry, read-only local context, and strict `.gitignore` rules keeping personal profiles, notes, datasets, audio files, and fine-tuned weights strictly on your machine.

---

## Prerequisites

- **macOS 14+** on **Apple Silicon** (M1 / M2 / M3 / M4; tested on M4 16 GB)
- **[Ollama](https://ollama.com/)** installed (`ollama --version`)
- **Python 3.10+** and **Apple Command Line Tools** (`xcode-select --install`)

---

## Quick Start

### 1. Create Your Local Personal Profile (Gitignored)
```bash
cp personal_data/profile.example.md personal_data/profile.md
cp personal_data/notes/welcome_note.example.md personal_data/notes/welcome_note.md
```
Edit `personal_data/profile.md` with your own name, role, and preferences. *(Optional: drop a short audio track at `personal_data/thinking.mp3` for thinking music!)*

### 2. Set Up Python Environment & Fine-Tune `spidey-llama`
```bash
python3 -m venv .venv
.venv/bin/pip install --upgrade pip -r requirements.txt
./retrain.sh
```
`./retrain.sh` automatically runs the entire 4-step pipeline:
1. Generates & validates `dataset/train.jsonl` + `dataset/valid.jsonl`
2. Runs Apple MLX LoRA fine-tuning (`finetune/lora_config.yaml`)
3. Fuses adapters & imports `spidey-llama` (`int4`) into Ollama with Llama 3.2's official chat template
4. Runs 3 live verification checks against `http://127.0.0.1:11434/api/chat`

### 3. Build & Launch `SpideyPet.app`
```bash
./SpideyPetApp/build_app.sh
open SpideyPet.app
```

*(Optional)* Enable launch at login:
```bash
./SpideyPetApp/install_autostart.sh
# Disable anytime:
./SpideyPetApp/uninstall_autostart.sh
```

---

## Project Layout

```text
spidey-pet/
├── personal_data/
│   ├── profile.example.md          # Safe template (copy to gitignored profile.md)
│   └── notes/
│       └── welcome_note.example.md # Safe template (add private notes here locally)
├── finetune/
│   ├── generate_dataset.py         # Builds balanced train/valid JSONL chat splits
│   ├── lora_config.yaml            # Apple MLX LoRA hyperparameters (Early Stopping tuned)
│   ├── train_lora.sh               # Runs MLX LoRA training on Apple Silicon GPU
│   ├── export_to_ollama.sh         # Fuses weights + imports spidey-llama into Ollama
│   └── verify_ollama.py            # Live 3-scenario API verification suite
├── sprites/
│   ├── generate_sprites.py         # Procedural 24x24 RGBA pixel-art generator
│   ├── preview_sheet.png           # Contact sheet of all 22 animation frames
│   └── frames/                     # 22 transparent PNG animation sprites
├── SpideyPetApp/
│   ├── Package.swift               # Zero-dependency SwiftPM package (SpideyCore + UI + SelfTests)
│   ├── Sources/SpideyCore/         # OllamaClient, ContextProvider, ThinkingMusicPlayer, PetBehaviorEngine
│   ├── Sources/SpideyPetApp/       # Native AppKit/SwiftUI floating pet & Spidey-Sense chat cloud
│   ├── Sources/SpideyCoreSelfTest/ # 19 automated core unit checks
│   ├── build_app.sh                # Release build + .icns + Info.plist packager
│   ├── install_autostart.sh        # Optional macOS LaunchAgent installer
│   └── uninstall_autostart.sh      # Optional macOS LaunchAgent remover
├── retrain.sh                      # One-command full retrain & Ollama update
├── requirements.txt                # Python dependencies (mlx-lm, Pillow)
└── LEARNING_GUIDE.md               # Plain-English handbook explaining every concept
```

---

## Running Automated Checks

```bash
# Run 19 Swift core self-tests (RAG, stream parser, music path, roaming state machine)
swift run --package-path SpideyPetApp SpideyCoreSelfTest

# Re-verify local Ollama model responses
.venv/bin/python finetune/verify_ollama.py
```

---

## Learn How Every Piece Works

Read [LEARNING_GUIDE.md](LEARNING_GUIDE.md) for a plain-English walkthrough of LoRA vs. RAG, Early Stopping, quantization & Ollama chat templates, pixel-art nearest-neighbor scaling, and native macOS floating windows.
