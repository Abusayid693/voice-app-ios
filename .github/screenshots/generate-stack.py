#!/usr/bin/env python3
"""Generate the seven-screen README showcase.

The source screenshots live in ``local-tts/native-ios/assets/cover``. The
layout uses seven cards and eight equal horizontal gaps: one at each outer
edge and one between every pair of cards. ``center.png`` is the largest card
and sits exactly at the canvas centre; three progressively smaller cards sit
on either side so every screen remains readable in the README.

Run from anywhere with: python3 .github/screenshots/generate-stack.py
Requires Pillow (`pip install pillow`).
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
SOURCE_DIR = HERE.parents[1] / "local-tts" / "native-ios" / "assets" / "cover"

# Left to right. Paired cards use the same scale so center.png remains at the
# exact visual centre of the symmetric row.
ITEMS = [
    ("center2.png", 0.66),
    ("center3.png", 0.77),
    ("center4.png", 0.88),
    ("center.png", 1.00),
    ("center5.png", 0.88),
    ("center6.png", 0.77),
    ("center7.png", 0.66),
]

CENTER_WIDTH = 220
HORIZONTAL_GAP = 26  # 7 cards create 8 equal gaps, including both outer gaps.
VERTICAL_MARGIN = 56
CORNER_RADIUS_RATIO = 0.055
BORDER_OPACITY = 0.14
SHADOW_OPACITY = 0.25
SHADOW_BLUR = 14
SHADOW_OFFSET_Y = 8
RENDER_SCALE = 3  # Supersample, then downsample for clean antialiasing.


def scale_fill(src: Image.Image, width: int, height: int) -> Image.Image:
    """Scale and centre-crop without changing the screenshot aspect ratio."""
    src_ratio = src.width / src.height
    target_ratio = width / height
    if src_ratio > target_ratio:
        new_height = height
        new_width = round(height * src_ratio)
    else:
        new_width = width
        new_height = round(width / src_ratio)
    resized = src.convert("RGBA").resize((new_width, new_height), Image.Resampling.LANCZOS)
    left = (new_width - width) // 2
    top = (new_height - height) // 2
    return resized.crop((left, top, left + width, top + height))


def rounded_card(src: Image.Image, width: int, height: int, radius: int) -> Image.Image:
    fitted = scale_fill(src, width, height)
    mask = Image.new("L", (width, height), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, width - 1, height - 1], radius, fill=255
    )
    card = Image.new("RGBA", (width, height))
    card.paste(fitted, (0, 0), mask)

    border = Image.new("RGBA", (width, height))
    ImageDraw.Draw(border).rounded_rectangle(
        [0, 0, width - 1, height - 1],
        radius,
        outline=(255, 255, 255, round(255 * BORDER_OPACITY)),
        width=max(1, width // 180),
    )
    card.alpha_composite(border)
    return card


def drop_shadow(width: int, height: int, radius: int) -> Image.Image:
    pad = SHADOW_BLUR * 3
    shadow = Image.new("RGBA", (width + pad * 2, height + pad * 2))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [pad, pad, pad + width - 1, pad + height - 1],
        radius,
        fill=(0, 0, 0, round(255 * SHADOW_OPACITY)),
    )
    return shadow.filter(ImageFilter.GaussianBlur(SHADOW_BLUR))


def main() -> None:
    sources = [(filename, ratio, Image.open(SOURCE_DIR / filename)) for filename, ratio in ITEMS]
    aspect_ratio = sources[0][2].height / sources[0][2].width

    for filename, _, source in sources:
        if source.height / source.width != aspect_ratio:
            raise ValueError(f"{filename} does not match the other screenshot aspect ratios")

    sizes = [
        (filename, source, round(CENTER_WIDTH * ratio), round(CENTER_WIDTH * ratio * aspect_ratio))
        for filename, ratio, source in sources
    ]
    max_height = max(height for _, _, _, height in sizes)
    canvas_width = sum(width for _, _, width, _ in sizes) + HORIZONTAL_GAP * (len(sizes) + 1)
    canvas_height = max_height + VERTICAL_MARGIN * 2
    scale = RENDER_SCALE
    canvas = Image.new("RGBA", (canvas_width * scale, canvas_height * scale))

    x = HORIZONTAL_GAP
    for _, source, width, height in sizes:
        left = x
        top = VERTICAL_MARGIN + (max_height - height) // 2
        radius = max(2, round(width * CORNER_RADIUS_RATIO))

        shadow = drop_shadow(width * scale, height * scale, radius * scale)
        shadow_pad = SHADOW_BLUR * 3
        canvas.alpha_composite(
            shadow,
            (
                left * scale - shadow_pad,
                (top + SHADOW_OFFSET_Y) * scale - shadow_pad,
            ),
        )
        card = rounded_card(source, width * scale, height * scale, radius * scale)
        canvas.alpha_composite(card, (left * scale, top * scale))
        x += width + HORIZONTAL_GAP

    final = canvas.resize((canvas_width, canvas_height), Image.Resampling.LANCZOS)
    out_path = HERE / "app-stack.png"
    final.save(out_path, optimize=True)
    print(
        f"wrote {out_path.name}: {final.width}x{final.height}px, "
        f"{out_path.stat().st_size} bytes"
    )


if __name__ == "__main__":
    main()
