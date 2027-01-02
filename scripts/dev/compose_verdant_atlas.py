"""
ELYNDRA — Handcrafted Parchment Atlas Compositor for The Verdant Reach
Combines Deface Games' aged parchment, topography, mountains, trees, and compass rose
with exact mathematical geography from scripts/world/verdant_reach_runtime.gd:
  World bounds: X in [-48, +48], Z in [-48, +48] (96m x 96m)
  UV mapping:   u = (x + 48) / 96,  v = (z + 48) / 96
Outputs: assets/ui/world_map/verdant_reach_atlas.png (1024x1024, mobile-optimized)
"""

import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageOps

STAGING = "/tmp/elyndra_map_staging/fantasy_lite/Assets"
KENNEY = "/Users/emerson/development/ELYNDRA/assets/ui/world_map/cartography"
OUT_PATH = "/Users/emerson/development/ELYNDRA/assets/ui/world_map/verdant_reach_atlas.png"
SIZE = 1024


def w2p(wx: float, wz: float):
    u = (wx + 48.0) / 96.0
    v = (wz + 48.0) / 96.0
    return (u * SIZE, v * SIZE)


def brook_x(z: float) -> float:
    return -14.0 + math.sin(z * 0.10) * 2.2


def trail_x(z: float) -> float:
    return math.sin(z * 0.12) * 1.6


def tint_ink_stamp(path: str, target_size: int, tint_rgb, alpha_mult: float = 0.85) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    im.thumbnail((target_size, target_size), Image.Resampling.LANCZOS)
    r, g, b, a = im.split()
    a = a.point(lambda v: int(v * alpha_mult))
    colored = Image.new("RGBA", im.size, (*tint_rgb, 255))
    colored.putalpha(a)
    return colored


def main() -> None:
    # 1. Aged parchment base from Fantasy Map Assets LITE
    bg_path = os.path.join(STAGING, "backgrounds", "base-paper-2.png")
    bg = Image.open(bg_path).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)

    # Warm fantasy parchment wash + subtle radial vignette
    wash = Image.new("RGBA", (SIZE, SIZE), (222, 198, 152, 42))
    bg = Image.alpha_composite(bg, wash)

    # Subtle topography contour overlay
    topo_path = os.path.join(STAGING, "bg-overlays-black", "topography1.png")
    if os.path.exists(topo_path):
        topo = tint_ink_stamp(topo_path, SIZE, (108, 86, 56), alpha_mult=0.14)
        topo = topo.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
        bg = Image.alpha_composite(bg, topo)

    # 2. Hand-painted watercolor forest washes (matching actual playable clearings & groves)
    paint = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pd = ImageDraw.Draw(paint)
    # Lush forest interior wash
    pd.ellipse((70, 70, SIZE - 70, SIZE - 70), fill=(116, 152, 92, 68))
    # Mossy Hollow west grove wash (-24, -4)
    hx, hy = w2p(-24.0, -4.0)
    pd.ellipse((hx - 95, hy - 95, hx + 95, hy + 95), fill=(88, 140, 84, 88))
    # Forgotten Shrine northern terrace warm sandstone wash (0, -24)
    sx, sy = w2p(0.0, -24.0)
    pd.ellipse((sx - 115, sy - 85, sx + 115, sy + 85), fill=(186, 170, 128, 82))
    # Sunken Watchpost eastern ruin wash (16, -2)
    wx, wy = w2p(16.0, -2.0)
    pd.ellipse((wx - 85, wy - 85, wx + 85, wy + 85), fill=(162, 146, 112, 74))
    paint = paint.filter(ImageFilter.GaussianBlur(radius=28))
    bg = Image.alpha_composite(bg, paint)

    # 3. Winding Whispering Brook (exact _brook_center_x(z) equation!)
    water_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    wd = ImageDraw.Draw(water_layer)
    brook_pts = [w2p(brook_x(float(z)), float(z)) for z in range(-44, 45, 2)]
    wd.line(brook_pts, fill=(58, 128, 138, 175), width=36, joint="curve")
    wd.line(brook_pts, fill=(96, 174, 182, 195), width=22, joint="curve")
    wd.line(brook_pts, fill=(164, 218, 222, 130), width=8, joint="curve")
    water_layer = water_layer.filter(ImageFilter.GaussianBlur(radius=2))
    bg = Image.alpha_composite(bg, water_layer)

    # 4. Ancient Stone Trail + Brook Ford + Eastern Return Loop (exact coordinates!)
    road_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    rd = ImageDraw.Draw(road_layer)
    trail_pts = [w2p(trail_x(float(z)), float(z)) for z in range(-28, 24, 2)]
    rd.line(trail_pts, fill=(142, 112, 74, 165), width=22, joint="curve")
    rd.line(trail_pts, fill=(184, 156, 112, 160), width=12, joint="curve")
    # Branch trail to Mossy Hollow across the ford (-14, -4)
    ford_pts = [w2p(trail_x(-4.0), -4.0), w2p(-14.0, -4.0), w2p(-24.0, -4.0)]
    rd.line(ford_pts, fill=(142, 112, 74, 145), width=14, joint="curve")
    # Eastern return loop past Sunken Watchpost
    loop_pts = [w2p(2.0, -20.0), w2p(14.0, -14.0), w2p(16.0, -2.0), w2p(14.0, 12.0), w2p(0.0, 22.0)]
    rd.line(loop_pts, fill=(142, 112, 74, 120), width=12, joint="curve")
    bg = Image.alpha_composite(bg, road_layer)

    # 5. Hand-drawn mountains around the actual natural cliff rim (r = 38..44m)
    mtn_files = [os.path.join(STAGING, "mountains-black", f"mount{i}.png") for i in [1, 2, 3, 4, 5, 6] if os.path.exists(os.path.join(STAGING, "mountains-black", f"mount{i}.png"))]
    rng = random.Random(606)
    if mtn_files:
        for k in range(22):
            ang = (k / 22.0) * math.tau + rng.uniform(-0.08, 0.08)
            rad = rng.uniform(37.5, 43.0)
            mx, my = w2p(math.cos(ang) * rad, math.sin(ang) * rad)
            stamp = tint_ink_stamp(mtn_files[k % len(mtn_files)], rng.randint(76, 108), (78, 60, 42), 0.72)
            bg.alpha_composite(stamp, (int(mx - stamp.width / 2), int(my - stamp.height / 2)))

    # 6. Hand-drawn stylized forest trees matching actual interior & rim groves
    tree_dir = os.path.join(STAGING, "trees-black")
    tree_files = [os.path.join(tree_dir, f) for f in sorted(os.listdir(tree_dir)) if f.endswith(".png")] if os.path.isdir(tree_dir) else []
    if tree_files:
        for k in range(44):
            wx_t = rng.uniform(-35.0, 35.0)
            wz_t = rng.uniform(-35.0, 33.0)
            if abs(wx_t - brook_x(wz_t)) < 5.0:
                continue
            if abs(wx_t - trail_x(wz_t)) < 5.0 and -28.0 < wz_t < 24.0:
                continue
            if math.hypot(wx_t, wz_t - 22.0) < 7.0 or math.hypot(wx_t, wz_t + 22.0) < 8.5:
                continue
            tx, ty = w2p(wx_t, wz_t)
            stamp = tint_ink_stamp(tree_files[k % len(tree_files)], rng.randint(44, 66), (48, 86, 46), 0.78)
            bg.alpha_composite(stamp, (int(tx - stamp.width / 2), int(ty - stamp.height / 2)))

    # 7. Subtle cartographic ruin illustrations at actual ruin locations
    ruins_stamp = os.path.join(KENNEY, "runis.png")
    gate_stamp = os.path.join(KENNEY, "gate.png")
    bridge_stamp = os.path.join(KENNEY, "bridge.png")
    if os.path.exists(gate_stamp):
        st = tint_ink_stamp(gate_stamp, 58, (66, 52, 38), 0.85)
        gx, gy = w2p(0.0, -28.0)
        bg.alpha_composite(st, (int(gx - st.width / 2), int(gy - st.height / 2)))
    if os.path.exists(ruins_stamp):
        for rx, rz in [(16.0, -2.0), (-24.0, -4.0), (0.0, -21.5)]:
            st = tint_ink_stamp(ruins_stamp, 48, (74, 58, 42), 0.80)
            px, py = w2p(rx, rz)
            bg.alpha_composite(st, (int(px - st.width / 2), int(py - st.height / 2)))
    if os.path.exists(bridge_stamp):
        st = tint_ink_stamp(bridge_stamp, 44, (82, 62, 42), 0.82)
        bx, by = w2p(-14.0, -4.0)
        bg.alpha_composite(st, (int(bx - st.width / 2), int(by - st.height / 2)))

    # 8. Decorative Compass Rose in bottom-right corner
    compass_path = os.path.join(STAGING, "misc-black", "compass.png")
    if os.path.exists(compass_path):
        comp = tint_ink_stamp(compass_path, 132, (82, 60, 36), 0.76)
        bg.alpha_composite(comp, (SIZE - 164, SIZE - 164))

    # 9. Ornamental gold-ink map border
    border_d = ImageDraw.Draw(bg)
    border_d.rectangle((14, 14, SIZE - 15, SIZE - 15), outline=(146, 112, 56, 220), width=5)
    border_d.rectangle((24, 24, SIZE - 25, SIZE - 25), outline=(92, 68, 38, 180), width=2)

    bg.convert("RGB").save(OUT_PATH, "PNG", optimize=True)
    print(f"COMPOSED ATLAS: {OUT_PATH} ({os.path.getsize(OUT_PATH)/1024.0:.1f} KB, {SIZE}x{SIZE})")


if __name__ == "__main__":
    main()
