import React from "react";
import {
  AbsoluteFill,
  Audio,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { AmbientBackdrop } from "../components/AmbientBackdrop";
import { PROMO_CONFIG } from "../config";
import { HAS_POP } from "../generated-assets";
import { FONT_FAMILY, glowingBlueGlassStyle } from "../theme";

export const Scene6Private: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const isWide = width > height;
  const cfg = PROMO_CONFIG.scenes.private;

  const lockSpring = spring({
    frame,
    fps,
    config: { damping: 13, stiffness: 165, mass: 0.85 },
  });

  const shackleSnap = spring({
    frame: Math.max(0, frame - 14),
    fps,
    config: { damping: 12, stiffness: 220, mass: 0.7 },
  });
  const shackleY = interpolate(shackleSnap, [0, 1], [-18, 0]);

  const clickGlow = interpolate(frame, [16, 30, 52], [0, 1, 0.25], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const badgeSpring = spring({
    frame: Math.max(0, frame - 46),
    fps,
    config: { damping: 14, stiffness: 160 },
  });

  const lockSize = isWide ? 270 : 244;

  return (
    <AbsoluteFill>
      <AmbientBackdrop glowOffset={450} />

      {HAS_POP ? (
        <Sequence from={8} durationInFrames={18}>
          <Audio
            src={staticFile(PROMO_CONFIG.audio.sfx.popPath)}
            volume={PROMO_CONFIG.audio.sfx.popVolume}
          />
        </Sequence>
      ) : null}

      <AbsoluteFill
        style={{
          display: "flex",
          flexDirection: isWide ? "row" : "column",
          alignItems: "center",
          justifyContent: "center",
          padding: isWide
            ? `0 ${Math.round(width * 0.08)}px`
            : "180px 72px 270px",
          fontFamily: FONT_FAMILY,
          gap: isWide ? 110 : 56,
          boxSizing: "border-box",
        }}
      >
        {/* Glowing Frosted Shield + Animated SVG Lock */}
        <div
          style={{
            position: "relative",
            flexShrink: 0,
            opacity: interpolate(lockSpring, [0, 0.35], [0, 1], {
              extrapolateRight: "clamp",
            }),
            transform: `scale(${interpolate(lockSpring, [0, 1], [0.55, 1])})`,
          }}
        >
          <div
            style={{
              position: "absolute",
              inset: -52,
              borderRadius: "50%",
              background:
                "radial-gradient(circle, rgba(76,155,255,0.48) 0%, rgba(76,155,255,0) 70%)",
              filter: "blur(32px)",
              opacity: 0.45 + clickGlow * 0.55,
            }}
          />

          <div
            style={{
              ...glowingBlueGlassStyle({
                width: lockSize,
                height: lockSize,
                borderRadius: Math.round(lockSize * 0.27),
              }),
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              position: "relative",
            }}
          >
            <svg
              width={Math.round(lockSize * 0.55)}
              height={Math.round(lockSize * 0.55)}
              viewBox="0 0 120 120"
              fill="none"
            >
              <path
                d="M38 56V38C38 25.85 47.85 16 60 16C72.15 16 82 25.85 82 38V56"
                stroke="#4C9BFF"
                strokeWidth="12"
                strokeLinecap="round"
                transform={`translate(0, ${shackleY})`}
              />
              <rect
                x="24"
                y="52"
                width="72"
                height="54"
                rx="18"
                fill="#FFFFFF"
              />
              <circle cx="60" cy="75" r="7" fill="#0E0E0E" />
              <rect
                x="56.5"
                y="79"
                width="7"
                height="14"
                rx="3.5"
                fill="#0E0E0E"
              />
            </svg>
          </div>
        </div>

        {/* Staggered 3-beat privacy lines + offline pill */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: isWide ? "flex-start" : "center",
            textAlign: isWide ? "left" : "center",
            gap: isWide ? 18 : 16,
          }}
        >
          {cfg.lines.map((line, idx) => {
            const delay = 8 + idx * 13;
            const s = spring({
              frame: Math.max(0, frame - delay),
              fps,
              config: { damping: 14, stiffness: 195, mass: 0.78 },
            });
            const isLast = idx === cfg.lines.length - 1;
            const blur = interpolate(s, [0, 0.75, 1], [12, 0, 0]);

            return (
              <div
                key={line}
                style={{
                  fontSize: isWide ? (isLast ? 86 : 78) : isLast ? 80 : 74,
                  fontWeight: isLast ? 900 : 800,
                  lineHeight: 1.08,
                  letterSpacing: -2.4,
                  color: isLast
                    ? PROMO_CONFIG.colors.accentBlue
                    : PROMO_CONFIG.colors.white,
                  opacity: interpolate(s, [0, 0.35], [0, 1], {
                    extrapolateRight: "clamp",
                  }),
                  transform: `translateY(${interpolate(s, [0, 1], [44, 0])}px) scale(${interpolate(s, [0, 1], [0.85, 1])})`,
                  filter: `blur(${blur}px)`,
                  textShadow: isLast
                    ? "0 0 42px rgba(76, 155, 255, 0.45), 0 10px 28px rgba(0,0,0,0.5)"
                    : "0 10px 28px rgba(0,0,0,0.45)",
                }}
              >
                {line}
              </div>
            );
          })}

          <div
            style={{
              marginTop: isWide ? 24 : 36,
              ...glowingBlueGlassStyle({
                borderRadius: 999,
                padding: "18px 38px",
              }),
              opacity: interpolate(badgeSpring, [0, 0.45], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `translateY(${interpolate(badgeSpring, [0, 1], [28, 0])}px)`,
              display: "flex",
              alignItems: "center",
              gap: 14,
            }}
          >
            <div
              style={{
                width: 14,
                height: 14,
                borderRadius: "50%",
                backgroundColor: PROMO_CONFIG.colors.accentMint,
                boxShadow: `0 0 16px ${PROMO_CONFIG.colors.accentMint}`,
              }}
            />
            <span
              style={{
                fontSize: 30,
                fontWeight: 700,
                color: PROMO_CONFIG.colors.white,
                letterSpacing: -0.3,
              }}
            >
              {cfg.badge}
            </span>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
