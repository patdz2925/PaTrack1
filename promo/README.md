# PaTrack Promo Video (Remotion)

Two responsive promotional videos built from the same scenes and config using [Remotion](https://www.remotion.dev/) and TypeScript:

- **`PromoVertical`**: `1080×1920` (9:16, 30 fps) — TikTok, Instagram Reels, YouTube Shorts (with top 150px / bottom 250px safe margins).
- **`PromoWide`**: `1920×1080` (16:9, 30 fps) — YouTube and Facebook (side-by-side layouts with the phone at ~80% of the height).

Both export as H.264 MP4 with AAC audio (`--codec=h264 --audio-codec=aac`).

## Prerequisites

- **Node.js LTS** (18, 20, or 24+) on Windows, macOS, or Linux.

## Quick Start

Run all commands inside the `promo/` folder:

```powershell
cd promo
npm install
```

### Preview in Remotion Studio

```powershell
npm run dev
```

Opens Remotion Studio so you can switch between **`PromoVertical`** (9:16) and **`PromoWide`** (16:9) and scrub through all active scenes live.

### Render Commands

```powershell
# Render 9:16 vertical -> out/patrack-promo-9x16.mp4
npm run render:vertical

# Render 16:9 widescreen -> out/patrack-promo-16x9.mp4
npm run render:wide

# Render both formats sequentially
npm run render:all
```

### Type Check

```powershell
npm run typecheck
```

---

## Real App Logo (`public/logo/logo.png`)

Place your `1024×1024` square PaTrack icon at:

```text
promo/public/logo/logo.png
```

It is rendered untouched inside an iOS-style rounded-square mask (`22.5%` corner radius) with a soft shadow in three places:
1. Hook transition (Scene 1)
2. Final CTA reveal (Scene 7)
3. Subtle corner watermark across the whole video (`70%` opacity, within safe margins)

---

## Real iPhone Screenshots (`public/screens/`)

Place your iPhone PNG screenshots (around `1170×2532`) in `promo/public/screens/`:

- `home.png` → Home scene
- `add-transaction.png` → Quick Add scene
- `utang.png` and `installments.png` → Utang & Installments scene (both required)
- `progress.png` → Insights scene

**Auto-detection & scene skipping:** `npm run scan` (run automatically before `dev` and `render`) detects which files exist and automatically **skips any scene whose screenshot (and video clip) is missing**, adjusting total video duration dynamically with no placeholders or blank frames.

---

## Real Screen Recordings (`public/clips/`)

Drop muted iPhone screen recordings into `promo/public/clips/` to replace the still image in matching scenes using `<OffthreadVideo>`:

- `wallet-open.mp4` → played inside the phone frame in the **Home** scene
- `quick-add.mp4` → played inside the phone frame in the **Quick Add** scene

If a clip is missing, the scene automatically falls back to its still screenshot. Adjust `startFromFrames` and `endAtFrames` for each clip under `PROMO_CONFIG.clips` in `src/config.ts`.

---

## Privacy Blur (`blurRegions` in `src/config.ts`)

To hide real balances, PayLater amounts, or transaction names on top of your screenshots, edit `PROMO_CONFIG.blurRegions` in `src/config.ts`.

Each screen has an array of rectangles in **the screenshot's own pixel coordinates** (for example, `1170×2532`):

```ts
home: [
  { x: 115, y: 890, width: 315, height: 100, radius: 20 }, // Total Balance
  { x: 850, y: 1255, width: 235, height: 80, radius: 18 }, // PayLater Owed
]
```

### How to adjust blur boxes
1. Open your screenshot in any image viewer (or Remotion Studio with `npm run dev`) to find the pixel coordinates `(x, y)` of the top-left corner of the text you want to hide, plus its `width` and `height`.
2. Update the matching array under `PROMO_CONFIG.blurRegions` in `src/config.ts`.
   - Increase `x` to move right, increase `y` to move down.
   - Increase `width` / `height` to expand the frosted box.
   - Set `radius` (optional, default `18`) to change corner roundness.
3. To disable blur on a screen, set its array to `[]`.
4. Blur boxes are rendered inside the same transformed container as the screenshot, so they stay aligned automatically when the phone floats, zooms, or tilts in 3D.

---

## Music & Optional Sound Effects (`public/audio/`)

1. **Background Music** (royalty-free only):
   - Place your track at `promo/public/audio/music.mp3`.
   - Trimmed automatically to the active video duration, fades in over **0.5s**, fades out over the last **1.5s**, at volume **0.6** (configurable in `src/config.ts`).
2. **Optional Sound Effects**:
   - `promo/public/audio/whoosh.mp3` — soft whoosh on scene transitions.
   - `promo/public/audio/pop.mp3` — soft pop when headlines appear.
   - Missing audio files are skipped cleanly with zero errors.
