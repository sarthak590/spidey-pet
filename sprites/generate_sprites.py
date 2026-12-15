#!/usr/bin/env python3
"""
Step 4: Procedural Pixel-Art Spider-Man Sprite Generator (24x24 RGBA PNGs)

WHY THIS SCRIPT EXISTS:
- Generates crisp, transparent 24x24 RGBA pixel-art PNG sprites for every
  Spider-Man animation state (`idle`, `walk`, `sit`, `nap`, `climb`, `hang`,
  `think`, `drag`) plus `app_icon.png` and a labeled `preview_sheet.png`.
- Every pixel uses a single-character palette key so frames stay 100% aligned
  and easy for you to tweak later!
- SwiftUI renders these with `.interpolation(.none)` (nearest-neighbor scaling)
  so every pixel stays razor-sharp on your Retina Mac display.
"""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List, Tuple
from PIL import Image, ImageDraw

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT_ROOT / "sprites" / "frames"
ICON_PATH = PROJECT_ROOT / "sprites" / "app_icon.png"
PREVIEW_PATH = PROJECT_ROOT / "sprites" / "preview_sheet.png"

# RGBA color palette: (Red, Green, Blue, Alpha)
PALETTE: Dict[str, Tuple[int, int, int, int]] = {
    ".": (0, 0, 0, 0),          # Transparent background (Alpha = 0)
    "K": (20, 20, 30, 255),     # Crisp dark ink outline & lens border
    "R": (225, 29, 46, 255),    # Classic Spider-Man crimson red
    "H": (255, 86, 98, 255),    # Warm red highlight (top-left sheen)
    "D": (160, 16, 32, 255),    # Deep red shadow / subtle webbing
    "B": (30, 86, 217, 255),    # Cobalt blue suit accents & legs
    "N": (23, 55, 148, 255),    # Darker navy blue shadow
    "W": (255, 255, 255, 255),  # Iconic white comic mask lenses
    "G": (219, 234, 254, 255),  # Soft icy-white lens shading / web glint
    "S": (241, 245, 249, 255),  # Pixel web strand
    "Y": (250, 204, 21, 255),   # Bright gold Spidey-Sense lightning
    "O": (251, 146, 60, 255),   # Warm orange Spidey-Sense glow
    "Z": (125, 211, 252, 255),  # Sleepy cyan Zzz bubbles
}

SIZE = 24


def empty_grid(w: int = SIZE, h: int = SIZE) -> List[List[str]]:
    return [["." for _ in range(w)] for _ in range(h)]


def stamp(grid: List[List[str]], pattern: List[str], ox: int, oy: int) -> None:
    """Stamp a small ASCII sub-sprite onto `grid` at top-left offset (ox, oy)."""
    for r, row in enumerate(pattern):
        y = oy + r
        if not (0 <= y < len(grid)):
            continue
        for c, ch in enumerate(row):
            x = ox + c
            if 0 <= x < len(grid[0]) and ch != ".":
                grid[y][x] = ch


def grid_to_image(grid: List[List[str]]) -> Image.Image:
    h = len(grid)
    w = len(grid[0])
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            ch = grid[y][x]
            if ch not in PALETTE:
                raise ValueError(f"Unknown palette symbol {ch!r} at ({x},{y})")
            px[x, y] = PALETTE[ch]
    return img


# ------------------------------------------------------------------------------
# Reusable Chibi Spider-Man Head Stamps (12x10 px)
# ------------------------------------------------------------------------------
HEAD_FRONT = [
    "...KKKKKK...",
    "..KHHHRRDK..",
    ".KHHRDRRRDK.",
    ".KRRKKKKRRK.",
    ".KRKWWKWWKK.",
    ".KKWGGKWGGK.",
    ".KRKWWKWWKK.",
    ".KDRKKKKRDK.",
    "..KDRRRRDK..",
    "...KKKKKK...",
]

HEAD_BLINK = [
    "...KKKKKK...",
    "..KHHHRRDK..",
    ".KHHRDRRRDK.",
    ".KRRRRRRRRK.",
    ".KRKKRRKKRK.",
    ".KRRRRRRRRK.",
    ".KDRRRRRRDK.",
    "..KDRRRRDK..",
    "...KKKKKK...",
]

HEAD_SIDE_RIGHT = [
    "...KKKKKK...",
    "..KHHHRRDK..",
    ".KHHRDRRRDK.",
    ".KRRRRKKKDK.",
    ".KRRRKWWKDK.",
    ".KRRKWGGKDK.",
    ".KRRRKWWKDK.",
    ".KDRRRKKKDK.",
    "..KDRRRRDK..",
    "...KKKKKK...",
]

HEAD_SLEEP = [
    "...KKKKKK...",
    "..KHHHRRDK..",
    ".KHHRDRRRDK.",
    ".KRRRRRRRRK.",
    ".KRRKKRKKRK.",
    ".KRRRRRRRRK.",
    "..KDRRRRDK..",
    "...KKKKKK...",
]

HEAD_UPSIDE_DOWN = [
    "...KKKKKK...",
    "..KDRRRRDK..",
    ".KDRKKKKRDK.",
    ".KRKWWKWWKK.",
    ".KKWGGKWGGK.",
    ".KRKWWKWWKK.",
    ".KRRKKKKRRK.",
    ".KHHRDRRRDK.",
    "..KHHHRRDK..",
    "...KKKKKK...",
]


# ------------------------------------------------------------------------------
# Animation Frame Builders (each returns a 24x24 character grid)
# ------------------------------------------------------------------------------

def make_idle_frames() -> List[List[List[str]]]:
    frames = []
    # Frame 0: Standing alert & cute
    g0 = empty_grid()
    stamp(g0, HEAD_FRONT, 6, 3)
    stamp(
        g0,
        [
            "..KKKKKKKK..",
            ".KRRKRRKRRK.",
            ".KRBKRKKBRK.",
            ".KKBBRRBBKK.",
            "..KBBNNBBK..",
            "..KBBKKBBK..",
            "..KRRKKRRK..",
            "..KKKKKKKK..",
        ],
        6,
        13,
    )
    frames.append(g0)

    # Frame 1: Gentle breathing squish + happy eye blink
    g1 = empty_grid()
    stamp(g1, HEAD_BLINK, 6, 5)
    stamp(
        g1,
        [
            "..KKKKKKKK..",
            ".KRRKRRKRRK.",
            ".KRBKRKKBRK.",
            ".KKBBRRBBKK.",
            "..KBBKKBBK..",
            "..KRRKKRRK..",
            "..KKKKKKKK..",
        ],
        6,
        14,
    )
    frames.append(g1)
    return frames


def make_walk_frames() -> List[List[List[str]]]:
    """4-frame bouncy side walk facing RIGHT (Swift mirrors horizontally for LEFT)."""
    frames = []

    # Frame 0: Stride A (right leg forward, left leg back, slight bounce up)
    g0 = empty_grid()
    stamp(g0, HEAD_SIDE_RIGHT, 6, 2)
    stamp(
        g0,
        [
            "...KKKKKK...",
            "..KRRRKRRK..",
            ".KRRBRKRRK..",
            ".KKBBBRRKK..",
            "..KBBNNBBK..",
            ".KBBK..KBBK.",
            ".KRRK..KRRK.",
            ".KKKK..KKKK.",
        ],
        6,
        12,
    )
    frames.append(g0)

    # Frame 1: Passing / neutral step (down 1 px)
    g1 = empty_grid()
    stamp(g1, HEAD_SIDE_RIGHT, 6, 3)
    stamp(
        g1,
        [
            "...KKKKKK...",
            "..KRRRRRRK..",
            "..KRBBRRRK..",
            "..KKBBRKK...",
            "...KBBNNK...",
            "...KBBKK....",
            "...KRRRK....",
            "...KKKKK....",
        ],
        6,
        13,
    )
    frames.append(g1)

    # Frame 2: Stride B (opposite leg swing, bounce up)
    g2 = empty_grid()
    stamp(g2, HEAD_SIDE_RIGHT, 6, 2)
    stamp(
        g2,
        [
            "...KKKKKK...",
            "..KRRKRRRK..",
            "..KRRBRKK...",
            "..KKBBBRRK..",
            "..KBBNNBBK..",
            "..KBBKKBBK..",
            ".KRRK..KRRK.",
            ".KKKK..KKKK.",
        ],
        6,
        12,
    )
    frames.append(g2)

    # Frame 3: Passing / neutral step B (down 1 px)
    g3 = empty_grid()
    stamp(g3, HEAD_SIDE_RIGHT, 6, 3)
    stamp(
        g3,
        [
            "...KKKKKK...",
            "..KRRRRRRK..",
            "..KRRBRRBK..",
            "...KBBBRK...",
            "...KBBNNK...",
            "....KKBBK...",
            "...KRRRK....",
            "...KKKKK....",
        ],
        6,
        13,
    )
    frames.append(g3)

    return frames


def make_sit_frames() -> List[List[List[str]]]:
    frames = []
    # Frame 0: Seated chill with legs kicked forward
    g0 = empty_grid()
    stamp(g0, HEAD_FRONT, 6, 6)
    stamp(
        g0,
        [
            "..KKKKKKKK..",
            ".KRRKRRKRRK.",
            ".KKBKRKKBKK.",
            "..KBBRRBBK..",
            ".KRRBBBBKK..",
            ".KKKKKKKK...",
        ],
        6,
        16,
    )
    frames.append(g0)

    # Frame 1: Seated relaxed blink + tiny head dip
    g1 = empty_grid()
    stamp(g1, HEAD_BLINK, 6, 7)
    stamp(
        g1,
        [
            "..KKKKKKKK..",
            ".KRRKRRKRRK.",
            ".KKBKRKKBKK.",
            "..KBBRRBBK..",
            ".KRRBBBBKK..",
            ".KKKKKKKK...",
        ],
        6,
        16,
    )
    frames.append(g1)
    return frames


def make_nap_frames() -> List[List[List[str]]]:
    """Curled up snoozing Spidey with animated floating pixel Zzz bubbles."""
    def z_glyph(x: int, y: int) -> List[Tuple[int, int]]:
        return [
            (x, y), (x + 1, y), (x + 2, y),
            (x + 1, y + 1),
            (x, y + 2), (x + 1, y + 2), (x + 2, y + 2),
        ]

    frames = []
    z_overlays = [
        z_glyph(16, 8),
        z_glyph(15, 9) + z_glyph(19, 4),
        z_glyph(17, 6) + z_glyph(20, 1),
    ]

    for idx, z_pixels in enumerate(z_overlays):
        g = empty_grid()
        body_y = 13 if idx != 1 else 14
        stamp(g, HEAD_SLEEP, 3, body_y)
        stamp(
            g,
            [
                "..KKKKKKK...",
                ".KRRBRRBBKK.",
                "KRRBBNNBBRRK",
                ".KKKKKKKKKK.",
            ],
            11,
            17,
        )
        for zx, zy in z_pixels:
            if 0 <= zx < SIZE and 0 <= zy < SIZE:
                g[zy][zx] = "Z"
        frames.append(g)
    return frames


def make_climb_frames() -> List[List[List[str]]]:
    """4-frame vertical wall-crawling facing RIGHT edge (mirrored for LEFT edge)."""
    frames = []

    poses = [
        # Frame 0: Top hand high, bottom foot low
        (
            [
                "........KKK.",
                ".......KRRK.",
                "..KKKKKBRRK.",
                ".KBBNNBBRK..",
                ".KRRKBBKK...",
                ".KKKKBBK....",
                "....KBBK....",
                "....KRRK....",
                "....KKKK....",
            ],
            5,
            2,
        ),
        # Frame 1: Compact scrunch upward
        (
            [
                ".......KKKK.",
                "..KKKKKRRRK.",
                ".KBBNNBBRK..",
                ".KBBKBBKK...",
                ".KRRKRRK....",
                ".KKKKKKK....",
            ],
            5,
            3,
        ),
        # Frame 2: Opposite arm reaching up, knee tucked
        (
            [
                "........KKK.",
                ".......KRRK.",
                ".KKKKKKBRRK.",
                ".KRRKBBBRK..",
                ".KKKKBBKK...",
                "..KBBNNK....",
                "..KBBK......",
                "..KRRK......",
                "..KKKK......",
            ],
            5,
            2,
        ),
        # Frame 3: Mid grip
        (
            [
                ".......KKKK.",
                "..KKKKKRRRK.",
                ".KRRKBBBRK..",
                ".KKKKBBNNK..",
                "...KBBKRRK..",
                "...KKKKKKK..",
            ],
            5,
            3,
        ),
    ]

    for body, hx, hy in poses:
        g = empty_grid()
        stamp(g, HEAD_SIDE_RIGHT, hx + 4, hy)
        stamp(g, body, hx + 3, hy + 9)
        frames.append(g)

    return frames


def make_hang_frames() -> List[List[List[str]]]:
    """2-frame upside-down Spider-Man hanging by a pixel web from the top edge!"""
    frames = []
    for dx in (0, 1):
        g = empty_grid()
        # Crisp pixel web strand from y=0 down to Spidey's boots
        web_x = 11 + dx
        for wy in range(0, 5):
            g[wy][web_x] = "S"
        g[1][web_x] = "G"
        g[3][web_x] = "G"

        # Upside-down boots -> blue legs -> red chest -> upside-down head!
        stamp(
            g,
            [
                "...KKKKKK...",
                "..KRRKKRRK..",
                "..KBBKKBBK..",
                "..KBBNNBBK..",
                ".KKBBRRBBKK.",
                ".KRBKRKKBRK.",
                ".KRRKRRKRRK.",
                "..KKKKKKKK..",
            ],
            5 + dx,
            4,
        )
        stamp(g, HEAD_UPSIDE_DOWN, 5 + dx, 12)
        frames.append(g)
    return frames


def make_think_frames() -> List[List[List[str]]]:
    """3-frame alert Spidey-Sense crouch with animated gold/orange lightning squiggles!"""
    frames = []
    tingles = [
        # Frame 0: Inner sparks
        [
            (3, 4, "Y"), (4, 5, "O"), (3, 6, "Y"),
            (20, 4, "Y"), (19, 5, "O"), (20, 6, "Y"),
            (11, 0, "Y"), (12, 1, "O"),
        ],
        # Frame 1: Expanded classic comic zigzag Spidey-Sense!
        [
            (2, 2, "Y"), (3, 3, "O"), (2, 4, "Y"), (3, 5, "O"), (2, 6, "Y"),
            (21, 2, "Y"), (20, 3, "O"), (21, 4, "Y"), (20, 5, "O"), (21, 6, "Y"),
            (9, 0, "Y"), (10, 1, "O"), (14, 0, "Y"), (13, 1, "O"),
        ],
        # Frame 2: Outer pulse
        [
            (1, 3, "O"), (2, 4, "Y"), (1, 5, "O"), (3, 7, "Y"),
            (22, 3, "O"), (21, 4, "Y"), (22, 5, "O"), (20, 7, "Y"),
            (7, 1, "Y"), (16, 1, "Y"), (11, 0, "O"), (12, 0, "Y"),
        ],
    ]

    for idx, sparks in enumerate(tingles):
        g = empty_grid()
        hy = 4 if idx != 1 else 3
        stamp(g, HEAD_FRONT, 6, hy)
        stamp(
            g,
            [
                ".KKKKKKKKKK.",
                "KRRKRRRRKRRK",
                "KKBBKRKKBBKK",
                ".KBBBRRBBBK.",
                ".KRRKKKKRRK.",
                ".KKKK..KKKK.",
            ],
            6,
            hy + 10,
        )
        for sx, sy, col in sparks:
            if 0 <= sx < SIZE and 0 <= sy < SIZE:
                g[sy][sx] = col
        frames.append(g)
    return frames


def make_drag_frames() -> List[List[List[str]]]:
    """2-frame playful dangling pose when picked up with the mouse."""
    frames = []
    for swing in (-1, 1):
        g = empty_grid()
        stamp(g, HEAD_FRONT, 6, 2)
        stamp(
            g,
            [
                ".KK.KKKK.KK.",
                "KRRKRRRRKRRK",
                ".KKBKRKKBKK.",
                "..KBBNNBBK..",
                "..KBBKKBBK..",
            ],
            6,
            12,
        )
        # Dangling feet swing left/right
        stamp(
            g,
            [
                "..KBBKKBBK..",
                "..KRRKKRRK..",
                "..KKKKKKKK..",
            ],
            6 + swing,
            17,
        )
        frames.append(g)
    return frames


def make_app_icon() -> Image.Image:
    """Crisp 16x16 Spidey mask upscaled cleanly to 256x256 for .app icon & Menu Bar."""
    mask_16 = [
        "....KKKKKKKK....",
        "..KKHHHRRRDDKK..",
        ".KHHHRRDRRRRSDK.",
        ".KHHRRDRRRRRRDK.",
        "KRRDRRRRRRRRRDRK",
        "KRKKKRRRRRRKKKRK",
        "KPKWWKKRRKKWWKPK".replace("P", "R"),
        "KKWWWGKRRKGWWWKK",
        "KKWWWWKRRKWWWWKK",
        "KRKWWWKRRKWWWKDK",
        "KDRKKKKRRKKKKRDK",
        ".KDRRRDRRRDRRDK.",
        ".KDRRRRRRRRRDDK.",
        "..KKDDRRRRDDDKK.",
        "....KKKKKKKK....",
        "................",
    ]
    # Replace accidental 'S' with 'D'
    mask_16 = [row.replace("S", "D") for row in mask_16]
    base = grid_to_image([list(row) for row in mask_16])
    return base.resize((256, 256), Image.Resampling.NEAREST)


def build_preview_sheet(all_anims: Dict[str, List[Image.Image]]) -> Image.Image:
    """Create a 4x nearest-neighbor contact sheet so we can visually inspect every frame."""
    scale = 4
    cell = SIZE * scale  # 96 px
    pad = 16
    label_w = 96
    max_cols = max(len(v) for v in all_anims.values())
    rows = len(all_anims)

    width = label_w + max_cols * (cell + pad) + pad
    height = rows * (cell + pad) + pad + 32

    sheet = Image.new("RGBA", (width, height), (24, 28, 38, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 10), "Spidey-Pet Pixel Art Sprite Sheet (24x24 @ 4x Nearest-Neighbor)", fill=(248, 250, 252, 255))

    for r_idx, (name, imgs) in enumerate(all_anims.items()):
        y0 = 32 + pad + r_idx * (cell + pad)
        draw.text((pad, y0 + cell // 2 - 6), f"{name} ({len(imgs)})", fill=(203, 213, 225, 255))
        for c_idx, im in enumerate(imgs):
            x0 = label_w + c_idx * (cell + pad)
            # Subtle checkerboard tile behind each sprite so transparency is visible
            tile_bg = Image.new("RGBA", (cell, cell), (38, 44, 58, 255))
            td = ImageDraw.Draw(tile_bg)
            for ty in range(0, cell, 12):
                for tx in range(0, cell, 12):
                    if ((tx // 12) + (ty // 12)) % 2 == 0:
                        td.rectangle([tx, ty, tx + 11, ty + 11], fill=(48, 55, 72, 255))
            scaled = im.resize((cell, cell), Image.Resampling.NEAREST)
            tile_bg.alpha_composite(scaled)
            sheet.alpha_composite(tile_bg, (x0, y0))

    return sheet


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    animations: Dict[str, List[List[List[str]]]] = {
        "idle": make_idle_frames(),
        "walk": make_walk_frames(),
        "sit": make_sit_frames(),
        "nap": make_nap_frames(),
        "climb": make_climb_frames(),
        "hang": make_hang_frames(),
        "think": make_think_frames(),
        "drag": make_drag_frames(),
    }

    rendered: Dict[str, List[Image.Image]] = {}
    total_frames = 0

    for name, grids in animations.items():
        imgs = []
        for idx, grid in enumerate(grids):
            im = grid_to_image(grid)
            assert im.size == (SIZE, SIZE) and im.mode == "RGBA"
            out_path = OUT_DIR / f"{name}_{idx}.png"
            im.save(out_path)
            imgs.append(im)
            total_frames += 1
        rendered[name] = imgs

    icon = make_app_icon()
    icon.save(ICON_PATH)

    preview = build_preview_sheet(rendered)
    preview.save(PREVIEW_PATH)

    print("=== Spidey-Pet Sprites Generated & Verified ===")
    print(f"Frames saved  : {total_frames} RGBA PNGs (24x24) -> {OUT_DIR}")
    print(f"App icon      : {ICON_PATH} ({icon.size[0]}x{icon.size[1]})")
    print(f"Preview sheet : {PREVIEW_PATH} ({preview.size[0]}x{preview.size[1]})")


if __name__ == "__main__":
    main()
