"""Renders the Workspace boot splash's images into the theme directory.

Plymouth draws pictures, not terminal text, so the logo (installer/logo.txt,
shared with the installer) and the labels are rendered here once and
committed. Run after changing the logo or a label:

    uv run --with pillow python system/plymouth/render-assets.py
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
THEME = Path(__file__).resolve().parent / "root/usr/share/plymouth/themes/workspace"
FONT = "/usr/share/fonts/TTF/JetBrainsMonoNerdFontMono-Regular.ttf"

ACCENT = (238, 238, 238, 255)
DIM = (118, 118, 118, 255)
FAINT = (58, 58, 58, 255)
DANGER = (215, 95, 95, 255)

# Rendered at twice the usual size; the script scales everything to the screen.
LOGO_FONT_SIZE = 36
LABEL_FONT_SIZE = 26


def render_logo() -> None:
    font = ImageFont.truetype(FONT, LOGO_FONT_SIZE)
    ascent, descent = font.getmetrics()
    cell_width = round(font.getlength("M"))
    cell_height = ascent + descent
    rows = (ROOT / "installer/logo.txt").read_text().rstrip("\n").split("\n")
    columns = max(len(row) for row in rows)
    image = Image.new("RGBA", (columns * cell_width, len(rows) * cell_height))
    draw = ImageDraw.Draw(image)
    for row_index, row in enumerate(rows):
        for column_index, char in enumerate(row):
            left, top = column_index * cell_width, row_index * cell_height
            if char == "█":
                # A filled cell, not the glyph: the glyph stops short of the
                # cell's edges and leaves seams between neighbouring blocks.
                draw.rectangle((left, top, left + cell_width - 1, top + cell_height - 1), fill=ACCENT)
            elif char != " ":
                draw.text((left, top), char, font=font, fill=ACCENT)
    image.save(THEME / "logo.png")


def render_label(name: str, text: str, color: tuple[int, int, int, int]) -> None:
    font = ImageFont.truetype(FONT, LABEL_FONT_SIZE)
    left, top, right, bottom = font.getbbox(text)
    image = Image.new("RGBA", (right - left, bottom - top))
    ImageDraw.Draw(image).text((-left, -top), text, font=font, fill=color)
    image.save(THEME / f"{name}.png")


def render_dot() -> None:
    size = 14
    image = Image.new("RGBA", (size, size))
    ImageDraw.Draw(image).ellipse((0, 0, size - 1, size - 1), fill=ACCENT)
    image.save(THEME / "dot.png")


# A padlock on a pixel grid, drawn as hard-edged squares like the logo's blocks.
LOCK = (
    "..XXXXX..",
    ".XX...XX.",
    ".X.....X.",
    ".X.....X.",
    "XXXXXXXXX",
    "XXXXXXXXX",
    "XXXX.XXXX",
    "XXXX.XXXX",
    "XXXXXXXXX",
    "XXXXXXXXX",
)
LOCK_PIXEL = 6


def render_lock() -> None:
    image = Image.new("RGBA", (len(LOCK[0]) * LOCK_PIXEL, len(LOCK) * LOCK_PIXEL))
    draw = ImageDraw.Draw(image)
    for row, line in enumerate(LOCK):
        for column, cell in enumerate(line):
            if cell == "X":
                left, top = column * LOCK_PIXEL, row * LOCK_PIXEL
                draw.rectangle((left, top, left + LOCK_PIXEL - 1, top + LOCK_PIXEL - 1), fill=DIM)
    image.save(THEME / "lock.png")


def render_solid(name: str, color: tuple[int, int, int, int]) -> None:
    Image.new("RGBA", (1, 1), color).save(THEME / f"{name}.png")


THEME.mkdir(parents=True, exist_ok=True)
render_logo()
render_label("wrong", "WRONG PASSWORD", DANGER)
render_dot()
render_lock()
render_solid("faint", FAINT)
