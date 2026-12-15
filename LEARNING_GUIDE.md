# Spidey-Pet Learning Guide: Everything You Built & Why

Welcome to your permanent reference handbook for **Spidey-Pet** — a 100% local, private, LoRA fine-tuned Llama 3.2 desktop companion running natively on your **Apple M4 Mac (16 GB RAM)**.

---

## The Big Picture: How All 6 Pieces Fit Together

1. **Step 1 — Data Design (`personal_data/` + `finetune/generate_dataset.py`)**
   - Splits personalization cleanly into two jobs:
     - **LoRA Weights (Fine-Tuning)** -> teaches *how* Spidey talks (quippy superhero banter normally, warm and genuinely helpful when you're stuck or stressed).
     - **Live Context / RAG (`profile.md` + `notes/` + Mac status)** -> supplies *changeable facts* at chat time so the model never hallucinates outdated details.
   - Generates a stratified **85% train / 15% validation** JSONL split (`dataset/train.jsonl` and `dataset/valid.jsonl`) where every line is a 3-turn chat object (`system`, `user`, `assistant`).

2. **Step 2 — QLoRA Fine-Tuning on Apple Silicon (`finetune/lora_config.yaml` + `train_lora.sh`)**
   - Uses **Apple MLX (`mlx-lm`)**, which takes advantage of Apple Silicon **Unified Memory** so your M4 GPU trains directly on shared RAM without copying weights over a PCIe bus.
   - **QLoRA** keeps the 3.21B base Llama 3.2 weights frozen in 4-bit (~1.8 GB) and attaches tiny trainable low-rank matrices (`rank: 8`, `num_layers: 8`) — updating only **0.108% (3.47M)** of total parameters inside a **13 MB** `adapters.safetensors` file!
   - **`mask_prompt: true`** masks out the system and user tokens in the loss calculation so 100% of learning goes into perfecting Spidey's replies.
   - **Real-World ML Lesson We Caught Live — Early Stopping:**
     - On our first 200-step run, validation loss plunged from `4.219` down to `3.076` around iter 25–50, then climbed back up to `3.911` by iter 200 while training loss dropped to `0.053` — **textbook overfitting**!
     - Because we saved checkpoints, we promoted **checkpoint 50** (Early Stopping) and tuned `lora_config.yaml` to `iters: 50, learning_rate: 7e-5` so future retrains finish in ~2.5 minutes right in the sweet spot.

3. **Step 3 — Fusing, Quantization & Ollama (`finetune/export_to_ollama.sh` + `Modelfile`)**
   - **Fusing (`mlx_lm fuse --dequantize`)** permanently folds the LoRA matrices back into the base weights ($W_{\text{fused}} = W_{\text{base}} + \text{scale} \cdot (B \times A)$) and outputs standard Hugging Face FP16 safetensors.
   - **Quantizing (`ollama create spidey-llama -f Modelfile -q int4`)** imports all 254 fused tensors directly into Ollama and compresses them into a fast **2.8 GB** 4-bit model, then deletes the temporary ~6 GB FP16 folder.
   - **Real-World LLM Lesson We Caught Live — Chat Templates & Stop Tokens:**
     - Importing raw safetensors into Ollama defaults to `TEMPLATE {{ .Prompt }}` (raw text completion). Without Llama 3.2's `<|start_header_id|>` / `<|eot_id|>` template and `PARAMETER stop` tokens, the model rambled endlessly!
     - Adding the official Llama 3.2 `TEMPLATE` + 3 `PARAMETER stop` lines inside `Modelfile` immediately locked Spidey into crisp, fast 2–4 second replies.

4. **Step 4 — Pixel-Art Sprite Engineering (`sprites/generate_sprites.py`)**
   - Generates **22 transparent 24×24 RGBA PNGs** across 8 animations (`idle`, `walk`, `sit`, `nap`, `climb`, `hang`, `think`, `drag`) plus a 256×256 `app_icon.png` and `preview_sheet.png`.
   - Uses `Alpha = 0` for completely invisible backgrounds and **nearest-neighbor scaling** (`interpolation(.none)`) so every retro pixel stays razor-sharp on Retina screens.
   - Horizontal mirroring (`scaleEffect(x: -1)`) handles left/right walking & climbing from a single directional sprite set.

5. **Step 5 — Native macOS App Engineering (`SpideyPetApp/`)**
   - **Transparent Floating Window (`NSPanel`)**: `.borderless`, `.nonactivatingPanel`, `.clear` background, `level = .floating`, `canJoinAllSpaces` — floats effortlessly above apps without stealing focus.
   - **Finite State Machine (`PetBehaviorEngine.swift`)**: Handles walking the floor (`y = visibleFrame.minY`), climbing left/right walls, hanging upside-down from the ceiling (`y = visibleFrame.maxY - height`), napping, drag-and-snap, and freezing in `.think` mode when answering.
   - **Non-Blocking Streaming (`OllamaClient.swift`)**: Uses Swift `async/await` + `URLSession.bytes` to parse NDJSON token streams live from `http://127.0.0.1:11434/api/chat` without freezing 30fps animations — and silently starts `ollama serve` in the background if Ollama isn't running.
   - **Read-Only Context (`ContextProvider.swift`)**: Reads `personal_data/profile.md`, keyword-scores chunks from `personal_data/notes/*.{md,txt}`, reads live battery via Apple `IOKit`, and tracks your last active Mac app via `NSWorkspace`.
   - **Thinking Music (`ThinkingMusicPlayer.swift`)**: Uses `AVFoundation`'s `AVAudioPlayer` to loop `personal_data/thinking.mp3` (or `personal_data/spidey_music.mp3`) while `spidey-llama` is thinking, stopping immediately when the reply finishes.

6. **Step 6 — Packaging & MLOps (`build_app.sh`, `retrain.sh`, LaunchAgents)**
   - Compiles an optimized release binary (`swift build -c release`), builds `AppIcon.icns` via `sips` + `iconutil`, writes `Contents/Info.plist` (`LSUIElement = true` for Menu Bar accessory mode), and signs `SpideyPet.app`.

---

## How to Personalize Spidey to the Real You

### Instant Updates (No Retraining Required!)
1. **Update your profile:** Edit `personal_data/profile.md` (click Spidey -> click **Edit**, or right-click Spidey -> **Open profile.md**).
2. **Add personal notes:** Drop any `.md` or `.txt` files into `personal_data/notes/`. Spidey searches them automatically on your next question!
3. **Swap thinking music:** Replace `personal_data/thinking.mp3` (or `personal_data/spidey_music.mp3`) with any `.mp3` track — it reloads dynamically on your next question.

### Bake Your Real Personal Details Into the AI Weights (~3 Minutes Total)
Once you've edited `personal_data/profile.md` (and optionally added your own custom Q&A pairs in `finetune/generate_dataset.py`), run **one command**:
```bash
./retrain.sh
```
That automatically regenerates the dataset, trains fresh LoRA weights on your M4 GPU, fuses & updates `spidey-llama` in Ollama, and runs all 3 verification checks!

---

## Handy Commands Quick Reference

| Goal | Command |
|---|---|
| Launch Spidey on your desktop | Double-click `SpideyPet.app` (or `open SpideyPet.app`) |
| Auto-start Spidey when you log in | `./SpideyPetApp/install_autostart.sh` |
| Turn off login auto-start | `./SpideyPetApp/uninstall_autostart.sh` |
| Retrain `spidey-llama` after editing profile/dataset | `./retrain.sh` |
| Rebuild `SpideyPet.app` after editing Swift code | `./SpideyPetApp/build_app.sh` |
| Re-run Swift unit self-tests | `swift run --package-path SpideyPetApp SpideyCoreSelfTest` |
| Re-generate pixel sprites after tweaking art | `.venv/bin/python sprites/generate_sprites.py` |
