import json
import math
import os
from PIL import Image, ImageDraw

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
APPICON_DIR = os.path.join(ROOT_DIR, "App", "Assets.xcassets", "AppIcon.appiconset")
TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))

BG = (14, 14, 14)        # #0E0E0E near-black
WHITE = (255, 255, 255)  # #FFFFFF
BLUE = (76, 155, 255)    # #4C9BFF accent blue

S = 4096  # 4x supersampling for razor-sharp edges


def eval_cubic(p0, p1, p2, p3, t):
    u = 1.0 - t
    x = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
    y = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
    return (x, y)


def draw_smooth_thick_curve(draw, points, thickness, color):
    """Draw a constant-width smooth ribbon along densely sampled curve points with round caps."""
    r = thickness / 2.0
    n = len(points)
    left_pts = []
    right_pts = []

    for i in range(n):
        if i == 0:
            dx = points[1][0] - points[0][0]
            dy = points[1][1] - points[0][1]
        elif i == n - 1:
            dx = points[-1][0] - points[-2][0]
            dy = points[-1][1] - points[-2][1]
        else:
            dx = points[i + 1][0] - points[i - 1][0]
            dy = points[i + 1][1] - points[i - 1][1]

        length = math.hypot(dx, dy)
        if length < 1e-6:
            continue
        nx = -dy / length * r
        ny = dx / length * r
        px, py = points[i]
        left_pts.append((px + nx, py + ny))
        right_pts.append((px - nx, py - ny))

    polygon = left_pts + list(reversed(right_pts))
    draw.polygon(polygon, fill=color)

    # Round start and end caps
    for px, py in (points[0], points[-1]):
        draw.ellipse((px - r, py - r, px + r, py + r), fill=color)


def render_rising_trail():
    img = Image.new("RGB", (S, S), BG)
    draw = ImageDraw.Draw(img)

    # Two C1-continuous cubic Bezier segments forming the smooth rising S-wave trail
    p0 = (S * 0.195, S * 0.765)
    c1 = (S * 0.345, S * 0.765)
    c2 = (S * 0.395, S * 0.595)
    p1 = (S * 0.520, S * 0.495)
    c3 = (S * 0.645, S * 0.395)
    c4 = (S * 0.715, S * 0.345)
    p2 = (S * 0.780, S * 0.235)

    samples = []
    steps = 160
    for i in range(steps + 1):
        samples.append(eval_cubic(p0, c1, c2, p1, i / steps))
    for i in range(1, steps + 1):
        samples.append(eval_cubic(p1, c3, c4, p2, i / steps))

    stroke = S * 0.114
    draw_smooth_thick_curve(draw, samples, stroke, WHITE)

    # Bold electric-blue dot crowning the top-right peak of the trail
    dot_cx = S * 0.790
    dot_cy = S * 0.228
    dot_r = S * 0.098
    draw.ellipse(
        (dot_cx - dot_r, dot_cy - dot_r, dot_cx + dot_r, dot_cy + dot_r),
        fill=BLUE,
    )

    return img


def main():
    os.makedirs(APPICON_DIR, exist_ok=True)
    hi_res = render_rising_trail()

    sizes = [
        ("Icon-20@2x.png", 40),
        ("Icon-20@3x.png", 60),
        ("Icon-29@2x.png", 58),
        ("Icon-29@3x.png", 87),
        ("Icon-40@2x.png", 80),
        ("Icon-40@3x.png", 120),
        ("Icon-60@2x.png", 120),
        ("Icon-60@3x.png", 180),
        ("Icon-1024.png", 1024),
    ]

    for filename, px in sizes:
        resized = hi_res.resize((px, px), Image.Resampling.LANCZOS)
        out_path = os.path.join(APPICON_DIR, filename)
        resized.save(out_path, format="PNG", optimize=True)
        print(f"Wrote {out_path} ({px}x{px}, {resized.mode})")

    # Save a reference master copy in tools/icon_options/
    master = hi_res.resize((1024, 1024), Image.Resampling.LANCZOS)
    master_path = os.path.join(TOOLS_DIR, "rising-trail-1024.png")
    master.save(master_path, format="PNG", optimize=True)

    # Ensure AppIcon.appiconset/Contents.json is valid and up to date
    appicon_contents = {
        "images": [
            {"filename": "Icon-20@2x.png", "idiom": "iphone", "scale": "2x", "size": "20x20"},
            {"filename": "Icon-20@3x.png", "idiom": "iphone", "scale": "3x", "size": "20x20"},
            {"filename": "Icon-29@2x.png", "idiom": "iphone", "scale": "2x", "size": "29x29"},
            {"filename": "Icon-29@3x.png", "idiom": "iphone", "scale": "3x", "size": "29x29"},
            {"filename": "Icon-40@2x.png", "idiom": "iphone", "scale": "2x", "size": "40x40"},
            {"filename": "Icon-40@3x.png", "idiom": "iphone", "scale": "3x", "size": "40x40"},
            {"filename": "Icon-60@2x.png", "idiom": "iphone", "scale": "2x", "size": "60x60"},
            {"filename": "Icon-60@3x.png", "idiom": "iphone", "scale": "3x", "size": "60x60"},
            {"filename": "Icon-1024.png", "idiom": "ios-marketing", "scale": "1x", "size": "1024x1024"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    with open(os.path.join(APPICON_DIR, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(appicon_contents, f, indent=2)

    print("Updated AppIcon.appiconset cleanly!")


if __name__ == "__main__":
    main()
