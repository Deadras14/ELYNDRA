"""
ELYNDRA — Official Branding & Transparent Logo Asset Generator
Generates 5 crisp, supersampled RGBA PNG branding variants:
  1. assets/ui/branding/elyndra_logo_main.png (1200x460, transparent)
  2. assets/ui/branding/elyndra_logo_charselect.png (900x240, transparent)
  3. assets/ui/branding/elyndra_logo_loading.png (1024x512, transparent)
  4. assets/ui/branding/elyndra_app_icon.png (512x512, rounded badge)
  5. assets/ui/branding/elyndra_hud_emblem.png (128x128, transparent)
"""

import math
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT_DIR = "/Users/emerson/development/ELYNDRA/assets/ui/branding"
os.makedirs(OUT_DIR, exist_ok=True)

GOLD_LIGHT = (248, 224, 152, 255)
GOLD_MID = (212, 174, 96, 255)
GOLD_DARK = (146, 110, 48, 255)
EMERALD_DARK = (18, 56, 42, 255)
EMERALD_MID = (36, 118, 82, 255)
TURQ_BRIGHT = (118, 246, 234, 255)
TURQ_MID = (44, 198, 192, 255)
TURQ_DEEP = (18, 114, 126, 255)
SLATE_DARK = (14, 22, 28, 255)


def load_font(size: int, bold: bool = True):
    candidates = [
        "/System/Library/Fonts/Supplemental/Cinzel-Bold.ttf",
        "/System/Library/Fonts/Supplemental/Georgia Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Georgia.ttf",
        "/System/Library/Fonts/Supplemental/Palatino.ttc",
        "/System/Library/Fonts/Supplemental/Times New Roman Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Times New Roman.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                continue
    return ImageFont.load_default()


def draw_emblem(img: Image.Image, cx: float, cy: float, r: float, with_bg: bool = False) -> None:
    # Subtle soft turquoise glow behind crystal (restrained, no washout)
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((cx - r * 0.65, cy - r * 0.65, cx + r * 0.65, cy + r * 0.65), fill=(44, 210, 200, 72))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(4, int(r * 0.14))))
    img.alpha_composite(glow)

    d = ImageDraw.Draw(img)

    if with_bg:
        # App icon dark slate-emerald rounded medallion
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=SLATE_DARK, outline=GOLD_MID, width=max(3, int(r * 0.06)))
        d.ellipse((cx - r * 0.88, cy - r * 0.88, cx + r * 0.88, cy + r * 0.88), fill=EMERALD_DARK, outline=GOLD_DARK, width=max(2, int(r * 0.025)))
    else:
        # Ornamental octagonal gold-and-emerald ring crest
        outer_pts = []
        inner_pts = []
        for i in range(8):
            a = math.radians(i * 45.0 + 22.5)
            outer_pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
            inner_pts.append((cx + math.cos(a) * r * 0.84, cy + math.sin(a) * r * 0.84))
        d.polygon(outer_pts, fill=SLATE_DARK, outline=GOLD_MID)
        d.line(outer_pts + [outer_pts[0]], fill=GOLD_LIGHT, width=max(3, int(r * 0.05)))
        d.polygon(inner_pts, fill=EMERALD_DARK, outline=GOLD_DARK)
        d.line(inner_pts + [inner_pts[0]], fill=GOLD_DARK, width=max(2, int(r * 0.025)))

    # Four gold cardinal filigree diamonds + emerald leaf accents
    for i in range(4):
        a = math.radians(i * 90.0)
        px = cx + math.cos(a) * r * 0.90
        py = cy + math.sin(a) * r * 0.90
        s = r * 0.11
        d.polygon([(px, py - s), (px + s, py), (px, py + s), (px - s, py)], fill=GOLD_LIGHT, outline=GOLD_DARK)

    # Diagonal emerald leaf blades framing the crystal
    for i in range(4):
        a = math.radians(45.0 + i * 90.0)
        dx, dy = math.cos(a), math.sin(a)
        nx, ny = -dy, dx
        p_base = (cx + dx * r * 0.25, cy + dy * r * 0.25)
        p_tip = (cx + dx * r * 0.72, cy + dy * r * 0.72)
        p_l = (cx + dx * r * 0.48 + nx * r * 0.13, cy + dy * r * 0.48 + ny * r * 0.13)
        p_r = (cx + dx * r * 0.48 - nx * r * 0.13, cy + dy * r * 0.48 - ny * r * 0.13)
        d.polygon([p_base, p_l, p_tip, p_r], fill=EMERALD_MID, outline=GOLD_MID)

    # Centerpiece faceted turquoise magical crystal
    top = (cx, cy - r * 0.66)
    bot = (cx, cy + r * 0.66)
    left = (cx - r * 0.34, cy)
    right = (cx + r * 0.34, cy)
    mid_c = (cx, cy)
    d.polygon([top, left, mid_c], fill=TURQ_BRIGHT)
    d.polygon([top, right, mid_c], fill=TURQ_MID)
    d.polygon([bot, left, mid_c], fill=TURQ_MID)
    d.polygon([bot, right, mid_c], fill=TURQ_DEEP)
    d.line([top, right, bot, left, top], fill=GOLD_LIGHT, width=max(2, int(r * 0.035)))
    # Inner bright facet highlight
    d.polygon([
        (cx, cy - r * 0.34),
        (cx + r * 0.14, cy),
        (cx, cy + r * 0.34),
        (cx - r * 0.14, cy),
    ], fill=(205, 255, 250, 220))


def draw_gold_text(img: Image.Image, text: str, cx: float, cy: float, font, spacing: int = 4, sub: bool = False) -> None:
    d = ImageDraw.Draw(img)
    # Measure spaced text width
    widths = [d.textbbox((0, 0), ch, font=font)[2] for ch in text]
    total_w = sum(widths) + spacing * max(0, len(text) - 1)
    bbox = d.textbbox((0, 0), text, font=font)
    th = bbox[3] - bbox[1]
    x = cx - total_w / 2.0
    y = cy - th / 2.0 - bbox[1]

    outline_col = (12, 18, 22, 235)
    fill_col = (212, 228, 218, 255) if sub else GOLD_LIGHT
    stroke_w = max(2, int(th * (0.08 if sub else 0.07)))

    for idx, ch in enumerate(text):
        # Soft drop shadow
        d.text((x + stroke_w, y + stroke_w + 2), ch, font=font, fill=(0, 0, 0, 150))
        d.text((x, y), ch, font=font, fill=fill_col, stroke_width=stroke_w, stroke_fill=outline_col)
        x += widths[idx] + spacing


def make_main_logo() -> None:
    W, H = 2400, 920
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_emblem(img, W * 0.5, 250, 195)
    d = ImageDraw.Draw(img)
    # Ornamental gold divider bar
    d.line([(W * 0.16, 488), (W * 0.84, 488)], fill=GOLD_MID, width=5)
    d.polygon([(W * 0.5, 474), (W * 0.5 + 16, 488), (W * 0.5, 502), (W * 0.5 - 16, 488)], fill=TURQ_BRIGHT, outline=GOLD_LIGHT)

    draw_gold_text(img, "ELYNDRA", W * 0.5, 622, load_font(196, bold=True), spacing=24, sub=False)
    draw_gold_text(img, "ECHOES OF THE FORGOTTEN REALM", W * 0.5, 790, load_font(56, bold=False), spacing=10, sub=True)

    out = img.resize((1200, 460), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, "elyndra_logo_main.png")
    out.save(path, "PNG")
    print("GENERATED", path, out.size, out.mode)


def make_charselect_logo() -> None:
    W, H = 1800, 480
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_emblem(img, 240, H * 0.5, 165)
    draw_gold_text(img, "ELYNDRA", 1040, 195, load_font(152, bold=True), spacing=20, sub=False)
    draw_gold_text(img, "ECHOES OF THE FORGOTTEN REALM", 1040, 338, load_font(44, bold=False), spacing=8, sub=True)
    out = img.resize((900, 240), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, "elyndra_logo_charselect.png")
    out.save(path, "PNG")
    print("GENERATED", path, out.size, out.mode)


def make_loading_logo() -> None:
    W, H = 2048, 1024
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_emblem(img, W * 0.5, 340, 265)
    draw_gold_text(img, "ELYNDRA", W * 0.5, 725, load_font(180, bold=True), spacing=22, sub=False)
    draw_gold_text(img, "ECHOES OF THE FORGOTTEN REALM", W * 0.5, 885, load_font(52, bold=False), spacing=10, sub=True)
    out = img.resize((1024, 512), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, "elyndra_logo_loading.png")
    out.save(path, "PNG")
    print("GENERATED", path, out.size, out.mode)


def make_app_icon() -> None:
    W, H = 1024, 1024
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_emblem(img, W * 0.5, H * 0.5, 450, with_bg=True)
    out = img.resize((512, 512), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, "elyndra_app_icon.png")
    out.save(path, "PNG")
    print("GENERATED", path, out.size, out.mode)


def make_hud_emblem() -> None:
    W, H = 512, 512
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_emblem(img, W * 0.5, H * 0.5, 224, with_bg=False)
    out = img.resize((128, 128), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, "elyndra_hud_emblem.png")
    out.save(path, "PNG")
    print("GENERATED", path, out.size, out.mode)


if __name__ == "__main__":
    make_main_logo()
    make_charselect_logo()
    make_loading_logo()
    make_app_icon()
    make_hud_emblem()
    print("ELYNDRA_LOGOS_DONE")
