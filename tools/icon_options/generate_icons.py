import math
import os
from PIL import Image, ImageDraw

OUT_DIR = os.path.dirname(os.path.abspath(__file__))

BG = (14, 14, 14)          # #0E0E0E near-black
WHITE = (255, 255, 255)    # #FFFFFF
BLUE = (76, 155, 255)      # #4C9BFF accent blue
MINT = (52, 211, 153)      # #34D399 optional second accent (used sparingly in Option 3)

S = 4096  # 4x supersampling for crisp 1024x1024 Lanczos downsampling


def new_canvas():
    return Image.new("RGB", (S, S), BG)


def draw_capsule(draw, x1, y1, x2, y2, thickness, color):
    """Draw a thick rounded-cap line segment cleanly at 4x resolution."""
    r = thickness / 2.0
    dx = x2 - x1
    dy = y2 - y1
    length = math.hypot(dx, dy)
    if length < 1e-6:
        draw.ellipse((x1 - r, y1 - r, x1 + r, y1 + r), fill=color)
        return
    nx = -dy / length * r
    ny = dx / length * r
    polygon = [
        (x1 + nx, y1 + ny),
        (x2 + nx, y2 + ny),
        (x2 - nx, y2 - ny),
        (x1 - nx, y1 - ny),
    ]
    draw.polygon(polygon, fill=color)
    draw.ellipse((x1 - r, y1 - r, x1 + r, y1 + r), fill=color)
    draw.ellipse((x2 - r, y2 - r, x2 + r, y2 + r), fill=color)


def draw_thick_arc(img, cx, cy, radius, thickness, start_deg, end_deg, color, rounded_caps=True):
    """Draw a crisp circular arc (0 deg = 3 o'clock, clockwise in image coords) with rounded caps."""
    draw = ImageDraw.Draw(img)
    r_half = thickness / 2.0
    outer_r = radius + r_half
    inner_r = max(1.0, radius - r_half)

    # Dense polygon ring for razor-sharp edges at 4096px
    span = end_deg - start_deg
    steps = max(90, int(abs(span) * 2))
    outer_pts = []
    inner_pts = []
    for i in range(steps + 1):
        ang = math.radians(start_deg + span * (i / steps))
        cos_a = math.cos(ang)
        sin_a = math.sin(ang)
        outer_pts.append((cx + outer_r * cos_a, cy + outer_r * sin_a))
        inner_pts.append((cx + inner_r * cos_a, cy + inner_r * sin_a))

    poly = outer_pts + list(reversed(inner_pts))
    draw.polygon(poly, fill=color)

    if rounded_caps:
        for deg in (start_deg, end_deg):
            ang = math.radians(deg)
            px = cx + radius * math.cos(ang)
            py = cy + radius * math.sin(ang)
            draw.ellipse((px - r_half, py - r_half, px + r_half, py + r_half), fill=color)


def render_option_1():
    """Option 1: Architectural Geometric Peso — heavy white P crossed by two bold blue pill bars."""
    img = new_canvas()
    draw = ImageDraw.Draw(img)

    # All geometry strictly inside center 76% (0.12*S .. 0.88*S)
    stroke = S * 0.122
    stem_x = S * 0.345
    top_y = S * 0.195
    bot_y = S * 0.805
    bowl_bot_y = S * 0.585
    bowl_r = (bowl_bot_y - top_y) / 2.0
    bowl_cy = (top_y + bowl_bot_y) / 2.0
    bowl_straight_end_x = S * 0.545

    # White geometric P (stem + horizontal legs + semicircular right bowl)
    draw_capsule(draw, stem_x, top_y, stem_x, bot_y, stroke, WHITE)
    draw_capsule(draw, stem_x, top_y, bowl_straight_end_x, top_y, stroke, WHITE)
    draw_capsule(draw, stem_x, bowl_bot_y, bowl_straight_end_x, bowl_bot_y, stroke, WHITE)
    draw_thick_arc(img, bowl_straight_end_x, bowl_cy, bowl_r, stroke, -90, 90, WHITE, rounded_caps=True)

    # Two bold electric-blue peso bars with a clean unified negative-space channel (zero hairlines)
    bar_h = S * 0.074
    gap_pad = S * 0.024
    bar_left = S * 0.190
    bar_right = S * 0.820
    bar1_y = S * 0.326
    bar2_y = S * 0.454

    draw.rectangle(
        (bar_left, bar1_y - bar_h / 2.0 - gap_pad, bar_right, bar2_y + bar_h / 2.0 + gap_pad),
        fill=BG,
    )
    for by in (bar1_y, bar2_y):
        draw_capsule(draw, bar_left, by, bar_right, by, bar_h + gap_pad * 2, BG)
    for by in (bar1_y, bar2_y):
        draw_capsule(draw, bar_left, by, bar_right, by, bar_h, BLUE)

    return img


def render_option_2():
    """Option 2: P-Track Pulse — bold geometric P fused with an ascending blue trend line and dot."""
    img = new_canvas()
    draw = ImageDraw.Draw(img)

    stroke = S * 0.128
    stem_x = S * 0.275
    top_y = S * 0.215
    bot_y = S * 0.785
    bowl_bot_y = S * 0.530
    bowl_r = (bowl_bot_y - top_y) / 2.0
    bowl_cy = (top_y + bowl_bot_y) / 2.0
    bowl_cx = S * 0.468

    # Bold white geometric P
    draw_capsule(draw, stem_x, top_y, stem_x, bot_y, stroke, WHITE)
    draw_capsule(draw, stem_x, top_y, bowl_cx, top_y, stroke, WHITE)
    draw_capsule(draw, stem_x, bowl_bot_y, bowl_cx, bowl_bot_y, stroke, WHITE)
    draw_thick_arc(img, bowl_cx, bowl_cy, bowl_r, stroke, -90, 90, WHITE, rounded_caps=True)

    # Bold rising blue progress path climbing smoothly to a top-right milestone dot
    trend_stroke = S * 0.096
    p0 = (S * 0.425, S * 0.750)
    p1 = (S * 0.565, S * 0.605)
    p2 = (S * 0.640, S * 0.665)
    p3 = (S * 0.795, S * 0.460)

    # Crisp knockout gap where the trend line passes the P
    ko = trend_stroke + S * 0.048
    draw_capsule(draw, p0[0], p0[1], p1[0], p1[1], ko, BG)
    draw_capsule(draw, p1[0], p1[1], p2[0], p2[1], ko, BG)
    draw_capsule(draw, p2[0], p2[1], p3[0], p3[1], ko, BG)

    # Crisp blue trend segments
    draw_capsule(draw, p0[0], p0[1], p1[0], p1[1], trend_stroke, BLUE)
    draw_capsule(draw, p1[0], p1[1], p2[0], p2[1], trend_stroke, BLUE)
    draw_capsule(draw, p2[0], p2[1], p3[0], p3[1], trend_stroke, BLUE)

    # Bold blue milestone tracking dot at the peak
    dot_r = S * 0.086
    draw.ellipse((p3[0] - dot_r, p3[1] - dot_r, p3[0] + dot_r, p3[1] + dot_r), fill=BLUE)

    return img


def render_option_3():
    """Option 3: Geometric Wallet Dip — chunky white curved-dip pocket with bold blue & mint peeking bills."""
    img = new_canvas()
    draw = ImageDraw.Draw(img)

    # Back mint card/bill peeking slightly higher on the left-center
    mint_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    mdraw = ImageDraw.Draw(mint_layer)
    mdraw.rounded_rectangle(
        (int(S * 0.23), int(S * 0.185), int(S * 0.74), int(S * 0.56)),
        radius=int(S * 0.065),
        fill=MINT + (255,),
    )
    mint_rot = mint_layer.rotate(6.5, resample=Image.Resampling.BICUBIC, center=(S * 0.5, S * 0.48))
    img.paste(mint_rot, (0, 0), mint_rot)

    # Front electric-blue card/bill peeking prominently through the curved dip
    blue_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(blue_layer)
    bdraw.rounded_rectangle(
        (int(S * 0.24), int(S * 0.235), int(S * 0.79), int(S * 0.62)),
        radius=int(S * 0.065),
        fill=BLUE + (255,),
    )
    blue_rot = blue_layer.rotate(-4.0, resample=Image.Resampling.BICUBIC, center=(S * 0.5, S * 0.50))
    img.paste(blue_rot, (0, 0), blue_rot)

    # Build chunky white wallet pocket polygon with smooth curved top-center U-dip
    left = S * 0.145
    right = S * 0.855
    top = S * 0.385
    bottom = S * 0.825
    dip_depth = S * 0.125
    corner_r = S * 0.105

    def cubic(p0, p1, p2, p3, n=48):
        pts = []
        for i in range(n + 1):
            t = i / n
            u = 1 - t
            x = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
            y = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
            pts.append((x, y))
        return pts

    def arc_pts(cx, cy, r, a0, a1, n=28):
        pts = []
        for i in range(n + 1):
            ang = math.radians(a0 + (a1 - a0) * (i / n))
            pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
        return pts

    def pocket_polygon(pad=0.0):
        l = left - pad
        r = right + pad
        t = top - pad
        b = bottom + pad
        w = r - l
        cr = corner_r + pad * 0.6
        sh1 = l + w * 0.25
        sh2 = l + w * 0.75
        cx = (l + r) / 2.0
        dip_y = t + dip_depth

        pts = []
        pts.extend(arc_pts(l + cr, t + cr, cr, 180, 270))
        pts.append((sh1, t))
        pts.extend(cubic((sh1, t), (sh1 + w * 0.11, t), (cx - w * 0.13, dip_y), (cx, dip_y)))
        pts.extend(cubic((cx, dip_y), (cx + w * 0.13, dip_y), (sh2 - w * 0.11, t), (sh2, t)))
        pts.extend(arc_pts(r - cr, t + cr, cr, 270, 360))
        pts.extend(arc_pts(r - cr, b - cr, cr, 0, 90))
        pts.extend(arc_pts(l + cr, b - cr, cr, 90, 180))
        return pts

    # Crisp dark separation rim around the front pocket so it lifts cleanly off the blue bill
    draw.polygon(pocket_polygon(pad=S * 0.032), fill=BG)
    draw.polygon(pocket_polygon(pad=0.0), fill=WHITE)

    # Minimal high-contrast peso-inspired twin bar clasp in near-black inside the lower pocket
    clasp_h = S * 0.052
    clasp_left = S * 0.34
    clasp_right = S * 0.66
    draw_capsule(draw, clasp_left, S * 0.625, clasp_right, S * 0.625, clasp_h, BG)
    draw_capsule(draw, clasp_left, S * 0.715, S * 0.56, S * 0.715, clasp_h, BLUE)

    return img


def render_option_4():
    """Option 4: Bauhaus P-Ring & Track Dot — monumental white P formed from an open progress ring + bold blue tracking dot."""
    img = new_canvas()
    draw = ImageDraw.Draw(img)

    # Center the monumental P-ring so visually balanced inside center 80%
    stroke = S * 0.145
    ring_cx = S * 0.515
    ring_cy = S * 0.435
    ring_r = S * 0.225

    # Vertical stem tangent cleanly to the left side of the circular ring
    stem_x = ring_cx - ring_r
    stem_top_y = ring_cy
    stem_bot_y = S * 0.795

    draw_capsule(draw, stem_x, stem_top_y, stem_x, stem_bot_y, stroke, WHITE)

    # Open progress ring leaving balanced breathing room around the 2-o'clock blue tracking dot
    draw_thick_arc(img, ring_cx, ring_cy, ring_r, stroke, 38, 286, WHITE, rounded_caps=True)

    # Bold electric-blue tracking dot nestled squarely in the open top-right gap of the ring
    dot_angle = math.radians(-18)
    dot_cx = ring_cx + ring_r * math.cos(dot_angle)
    dot_cy = ring_cy + ring_r * math.sin(dot_angle)
    dot_r = S * 0.088
    draw.ellipse((dot_cx - dot_r, dot_cy - dot_r, dot_cx + dot_r, dot_cy + dot_r), fill=BLUE)

    return img


def make_rounded_preview(icon_img, size):
    """Apply an iOS-style rounded mask solely for the comparison preview sheet."""
    resized = icon_img.resize((size, size), Image.Resampling.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size, size), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle((0, 0, size - 1, size - 1), radius=int(size * 0.225), fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(resized, (0, 0), mask)
    return out


def build_preview_sheet(icons):
    """Single preview sheet showing all 4 options at 180px alongside 60px (with iOS rounding preview)."""
    bg_sheet = (242, 242, 244)
    card_bg = (255, 255, 255)
    dark_text = (28, 28, 30)
    muted_text = (110, 110, 115)

    pad = 44
    col_w = 340
    row_h = 260
    sheet_w = pad * 2 + col_w * 2 + 28
    sheet_h = pad * 2 + row_h * 2 + 28

    sheet = Image.new("RGB", (sheet_w, sheet_h), bg_sheet)
    sdraw = ImageDraw.Draw(sheet)

    labels = [
        "1 · Geometric Peso",
        "2 · P-Track Pulse",
        "3 · Wallet Fold",
        "4 · P-Ring & Dot",
    ]

    for idx, icon in enumerate(icons):
        col = idx % 2
        row = idx // 2
        x0 = pad + col * (col_w + 28)
        y0 = pad + row * (row_h + 28)

        # Clean white card backdrop
        sdraw.rounded_rectangle((x0, y0, x0 + col_w, y0 + row_h), radius=26, fill=card_bg)

        # 180px icon on the left
        big = make_rounded_preview(icon, 180)
        sheet.paste(big, (x0 + 24, y0 + 28), big)

        # 60px icon on the right (both light backdrop and subtle dark pill backdrop)
        small = make_rounded_preview(icon, 60)
        sheet.paste(small, (x0 + 240, y0 + 58), small)

        # Subtle dark swatch behind a second 60px icon to judge contrast on dark wallpapers too
        sdraw.rounded_rectangle((x0 + 228, y0 + 132, x0 + 312, y0 + 206), radius=16, fill=(28, 28, 30))
        sheet.paste(small, (x0 + 240, y0 + 139), small)

        # Crisp captions
        sdraw.text((x0 + 26, y0 + 222), labels[idx], fill=dark_text)
        sdraw.text((x0 + 244, y0 + 34), "60px", fill=muted_text)

    sheet.save(os.path.join(OUT_DIR, "preview.png"), format="PNG", optimize=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    renderers = [render_option_1, render_option_2, render_option_3, render_option_4]
    final_icons = []

    for i, fn in enumerate(renderers, start=1):
        hi_res = fn()
        icon_1024 = hi_res.resize((1024, 1024), Image.Resampling.LANCZOS)
        out_path = os.path.join(OUT_DIR, f"option-{i}.png")
        icon_1024.save(out_path, format="PNG", optimize=True)
        final_icons.append(icon_1024)
        print(f"Saved {out_path} ({icon_1024.size[0]}x{icon_1024.size[1]}, {icon_1024.mode})")

    build_preview_sheet(final_icons)
    print(f"Saved {os.path.join(OUT_DIR, 'preview.png')}")


if __name__ == "__main__":
    main()
