import React from "react";
import {
  AbsoluteFill,
  interpolate,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { AmbientBackdrop } from "../components/AmbientBackdrop";
import { KineticHeadline } from "../components/KineticText";
import { PhoneFrame } from "../components/PhoneFrame";
import { PROMO_CONFIG } from "../config";
import { FONT_FAMILY, glowingBlueGlassStyle } from "../theme";

const CHIP_ACCENTS = [
  PROMO_CONFIG.colors.accentMint,
  PROMO_CONFIG.colors.accentBlue,
  PROMO_CONFIG.colors.accentPurple,
];

export const Scene2Home: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const isWide = width > height;
  const cfg = PROMO_CONFIG.scenes.home;

  const phoneSpring = spring({
    frame: Math.max(0, frame - 4),
    fps,
    config: { damping: 14, stiffness: 130, mass: 0.9 },
  });

  const phoneY = interpolate(phoneSpring, [0, 1], [isWide ? 240 : 380, 0]);
  const phoneScale = interpolate(phoneSpring, [0, 1], [0.88, 1]);
  const phoneOpacity = interpolate(phoneSpring, [0, 0.35], [0, 1], {
    extrapolateRight: "clamp",
  });

  const renderChip = (
    label: string,
    idx: number,
    delay: number,
    rotate: number
  ) => {
    const chipSpring = spring({
      frame: Math.max(0, frame - delay),
      fps,
      config: { damping: 13, stiffness: 180, mass: 0.8 },
    });
    const popScale = interpolate(chipSpring, [0, 1], [0.45, 1]);
    const popOpacity = interpolate(chipSpring, [0, 0.35], [0, 1], {
      extrapolateRight: "clamp",
    });
    const driftY = Math.sin((frame + idx * 24) * 0.08) * 7;

    return (
      <div
        key={label}
        style={{
          opacity: popOpacity,
          transform: `translateY(${driftY}px) scale(${popScale}) rotate(${rotate}deg)`,
        }}
      >
        <div
          style={{
            ...glowingBlueGlassStyle({
              borderRadius: 999,
              padding: "18px 34px",
            }),
            display: "flex",
            alignItems: "center",
            gap: 14,
            fontFamily: FONT_FAMILY,
          }}
        >
          <div
            style={{
              width: 16,
              height: 16,
              borderRadius: "50%",
              backgroundColor: CHIP_ACCENTS[idx % CHIP_ACCENTS.length],
              boxShadow: `0 0 18px ${CHIP_ACCENTS[idx % CHIP_ACCENTS.length]}`,
            }}
          />
          <span
            style={{
              fontSize: 32,
              fontWeight: 800,
              color: PROMO_CONFIG.colors.white,
              letterSpacing: -0.5,
            }}
          >
            {label}
          </span>
        </div>
      </div>
    );
  };

  if (isWide) {
    return (
      <AbsoluteFill>
        <AmbientBackdrop glowOffset={90} />

        <AbsoluteFill
          style={{
            display: "flex",
            flexDirection: "row",
            alignItems: "center",
            justifyContent: "space-between",
            padding: `0 ${Math.round(width * 0.08)}px`,
            gap: 80,
            boxSizing: "border-box",
          }}
        >
          {/* Left side: headline + floating generic chips */}
          <div
            style={{
              flex: 1,
              display: "flex",
              flexDirection: "column",
              alignItems: "flex-start",
              gap: 44,
            }}
          >
            <KineticHeadline
              line1={cfg.headline}
              line2={cfg.headlineAccent}
              fontSize={82}
              align="left"
              delay={0}
            />
            <div
              style={{
                display: "flex",
                flexWrap: "wrap",
                gap: 22,
                alignItems: "center",
              }}
            >
              {cfg.chips.map((label, idx) =>
                renderChip(label, idx, 18 + idx * 8, idx === 1 ? 2 : -2)
              )}
            </div>
          </div>

          {/* Right side: phone at ~80% of 16:9 height */}
          <div
            style={{
              flexShrink: 0,
              opacity: phoneOpacity,
              transform: `translateY(${phoneY}px) scale(${phoneScale})`,
              marginRight: 30,
            }}
          >
            <PhoneFrame
              screenKey="home"
              clipKey="walletOpen"
              height={Math.round(height * 0.8)}
              tiltYDeg={-7}
              tiltXDeg={3}
              floatAmplitude={8}
            />
          </div>
        </AbsoluteFill>
      </AbsoluteFill>
    );
  }

  // Vertical 9:16 layout with TikTok safe margins
  const verticalChipPositions: Array<{
    top?: number;
    bottom?: number;
    left?: number;
    right?: number;
    delay: number;
    rotate: number;
  }> = [
    { top: 585, left: 62, delay: 18, rotate: -4 },
    { top: 820, right: 56, delay: 26, rotate: 4 },
    { bottom: 325, left: 74, delay: 34, rotate: -3 },
  ];

  return (
    <AbsoluteFill>
      <AmbientBackdrop glowOffset={90} />

      <div
        style={{
          position: "absolute",
          top: 185,
          left: 60,
          right: 60,
          zIndex: 10,
        }}
      >
        <KineticHeadline
          line1={cfg.headline}
          line2={cfg.headlineAccent}
          fontSize={74}
          delay={0}
        />
      </div>

      <div
        style={{
          position: "absolute",
          top: 470,
          left: 0,
          right: 0,
          display: "flex",
          justifyContent: "center",
          opacity: phoneOpacity,
          transform: `translateY(${phoneY}px) scale(${phoneScale})`,
          zIndex: 5,
        }}
      >
        <PhoneFrame
          screenKey="home"
          clipKey="walletOpen"
          width={480}
          tiltYDeg={-5}
          tiltXDeg={3}
          floatAmplitude={9}
        />
      </div>

      {cfg.chips.map((label, idx) => {
        const pos = verticalChipPositions[idx % verticalChipPositions.length];
        return (
          <div
            key={label}
            style={{
              position: "absolute",
              top: pos.top,
              bottom: pos.bottom,
              left: pos.left,
              right: pos.right,
              zIndex: 12,
            }}
          >
            {renderChip(label, idx, pos.delay, pos.rotate)}
          </div>
        );
      })}
    </AbsoluteFill>
  );
};
