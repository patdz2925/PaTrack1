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
import { AppLogo } from "../components/AppLogo";
import { PROMO_CONFIG } from "../config";
import { HAS_POP } from "../generated-assets";
import { FONT_FAMILY, glowingBlueGlassStyle } from "../theme";

export const Scene7CTA: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const isWide = width > height;
  const cfg = PROMO_CONFIG.scenes.cta;

  const iconSpring = spring({
    frame,
    fps,
    config: { damping: 12, stiffness: 170, mass: 0.85 },
  });

  const nameSpring = spring({
    frame: Math.max(0, frame - 10),
    fps,
    config: { damping: 14, stiffness: 175, mass: 0.8 },
  });

  const taglineSpring = spring({
    frame: Math.max(0, frame - 20),
    fps,
    config: { damping: 14, stiffness: 165, mass: 0.8 },
  });

  const ctaSpring = spring({
    frame: Math.max(0, frame - 32),
    fps,
    config: { damping: 13, stiffness: 165, mass: 0.8 },
  });

  const iconFloat = Math.sin(frame * 0.08) * 6;
  const iconSize = isWide ? 280 : 256;

  return (
    <AbsoluteFill>
      <AmbientBackdrop glowOffset={540} />

      {HAS_POP ? (
        <Sequence from={10} durationInFrames={18}>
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
          padding: isWide ? "0 120px" : "180px 72px 270px",
          gap: isWide ? 96 : 0,
          fontFamily: FONT_FAMILY,
          boxSizing: "border-box",
        }}
      >
        {/* Real PaTrack Logo (iOS rounded-square mask, untouched artwork) */}
        <div
          style={{
            marginBottom: isWide ? 0 : 48,
            opacity: interpolate(iconSpring, [0, 0.35], [0, 1], {
              extrapolateRight: "clamp",
            }),
            transform: `translateY(${iconFloat}px) scale(${interpolate(iconSpring, [0, 1], [0.4, 1])})`,
          }}
        >
          <AppLogo size={iconSize} withGlow />
        </div>

        {/* App name + tagline + CTA pill (beside in 16:9, below in 9:16) */}
        <div
          style={{
            display: "flex",
            flexDirection: "column",
            alignItems: isWide ? "flex-start" : "center",
            textAlign: isWide ? "left" : "center",
          }}
        >
          <div
            style={{
              fontSize: isWide ? 116 : 110,
              fontWeight: 900,
              color: PROMO_CONFIG.colors.white,
              letterSpacing: -3.5,
              lineHeight: 1,
              opacity: interpolate(nameSpring, [0, 0.35], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `translateY(${interpolate(nameSpring, [0, 1], [36, 0])}px) scale(${interpolate(nameSpring, [0, 1], [0.88, 1])})`,
              textShadow: "0 12px 38px rgba(0,0,0,0.5)",
            }}
          >
            {cfg.appName}
          </div>

          <div
            style={{
              fontSize: isWide ? 48 : 46,
              fontWeight: 700,
              color: PROMO_CONFIG.colors.accentBlue,
              letterSpacing: -1,
              marginTop: 18,
              opacity: interpolate(taglineSpring, [0, 0.35], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `translateY(${interpolate(taglineSpring, [0, 1], [28, 0])}px)`,
              textShadow: "0 0 32px rgba(76, 155, 255, 0.42)",
            }}
          >
            {cfg.tagline}
          </div>

          <div
            style={{
              marginTop: isWide ? 44 : 60,
              opacity: interpolate(ctaSpring, [0, 0.4], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `translateY(${interpolate(ctaSpring, [0, 1], [36, 0])}px) scale(${interpolate(ctaSpring, [0, 1], [0.9, 1])})`,
            }}
          >
            <div
              style={{
                ...glowingBlueGlassStyle({
                  borderRadius: 999,
                  padding: "24px 48px",
                  background:
                    "linear-gradient(135deg, rgba(76,155,255,0.28) 0%, rgba(22,34,58,0.8) 100%)",
                }),
                fontSize: 33,
                fontWeight: 800,
                color: PROMO_CONFIG.colors.white,
                letterSpacing: -0.5,
                textAlign: "center",
              }}
            >
              {cfg.ctaPlaceholder}
            </div>
          </div>
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
