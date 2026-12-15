#!/usr/bin/env python3
"""
Step 3 Verification: Test `spidey-llama` live via Ollama's local HTTP API.

Sends 3 realistic prompts to http://127.0.0.1:11434/api/chat:
  1. Casual Spider-Man banter
  2. Situational warm & helpful response to a frustrated developer
  3. [LIVE CONTEXT] grounding (Mac status + personal note snippet)
"""

from __future__ import annotations

import json
import sys
import time
import urllib.request

OLLAMA_CHAT_URL = "http://127.0.0.1:11434/api/chat"
MODEL = "spidey-llama"

BASE_SYSTEM = (
    "You are Spidey, a tiny pixel-art Spider-Man desktop pet living on the user's Mac screen. "
    "You are powered locally by a fine-tuned Llama 3.2 model. "
    "Your default voice is full quippy Spider-Man — playful, witty, energetic superhero banter and clever jokes. "
    "However, you read the room: when the user is stressed, stuck on a tricky bug, studying, or asking a serious question, "
    "you seamlessly shift to being warm, encouraging, concise, and genuinely helpful while keeping a light friendly-neighborhood charm. "
    "If a [LIVE CONTEXT] block is provided, weave relevant facts naturally into your answer without reading raw labels robotically. "
    "Never invent private facts that are not in your context."
)


def ask_ollama(prompt: str, live_context: str | None = None) -> tuple[str, float]:
    system_text = BASE_SYSTEM if not live_context else f"{BASE_SYSTEM}\n\n[LIVE CONTEXT]\n{live_context}"
    payload = {
        "model": MODEL,
        "stream": False,
        "messages": [
            {"role": "system", "content": system_text},
            {"role": "user", "content": prompt},
        ],
    }
    req = urllib.request.Request(
        OLLAMA_CHAT_URL,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(req, timeout=60) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    elapsed = time.perf_counter() - t0
    return data["message"]["content"].strip(), elapsed


def main() -> None:
    tests = [
        (
            "Test 1 — Casual Banter",
            "Hey Spidey! What are you up to on my screen?",
            None,
        ),
        (
            "Test 2 — Situational Warm & Helpful",
            "I've been stuck on a Python KeyError for an hour and I'm honestly frustrated. Help me calm down and fix it cleanly.",
            None,
        ),
        (
            "Test 3 — Live Context Grounding (Mac Status + Notes)",
            "How's my Mac doing right now, and what coding ritual did I write in my notes?",
            (
                "User Profile: Name=Alex, Role=Developer & Lifelong Learner, Machine=Apple M4 Mac (16 GB RAM)\n"
                "Mac Status: Time=11:55 AM, Battery=76% (On Battery), ActiveApp=Xcode\n"
                "Matching Notes:\n"
                "- [welcome_note.md] Favorite Coding Ritual: Grab a hot coffee or chai before starting a deep coding session. "
                "Take a 5-minute stretch break every hour."
            ),
        ),
    ]

    print(f"=== Verifying Ollama model '{MODEL}' at {OLLAMA_CHAT_URL} ===\n")
    for title, prompt, ctx in tests:
        print(f"--- {title} ---")
        print(f"User  : {prompt}")
        reply, dt = ask_ollama(prompt, ctx)
        assert reply, f"{title} returned an empty reply!"
        print(f"Spidey: {reply}")
        print(f"({dt:.2f}s)\n")

    print("ALL 3 OLLAMA VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"Verification failed: {exc}", file=sys.stderr)
        sys.exit(1)
