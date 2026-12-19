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
import { FONT_FAMILY, glassPanelStyle } from "../theme";

export const Scene4UtangInstallments: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const isWide = width > height;
  const cfg = PROMO_CONFIG.scenes.utangInstallments;

  const leftSpring = spring({
    frame: Math.max(0, frame - 6),
    fps,
    config: { damping: 14, stiffness: 145, mass: 0.85 },
  });

  const rightSpring = spring({
    frame: Math.max(0, frame - 14),
    fps,
    config: { damping: 14, stiffness: 145, mass: 0.85 },
  });

  const leftX = interpolate(leftSpring, [0, 1], [-120, 0]);
  const leftY = interpolate(leftSpring, [0, 1], [200, 0]);

  const rightX = interpolate(rightSpring, [0, 1], [120, 0]);
  const rightY = interpolate(rightSpring, [0, 1], [240, isWide ? 16 : 30]);

  const labelSpring = spring({
    frame: Math.max(0, frame - 26),
    fps,
    config: { damping: 14, stiffness: 170 },
  });

  const phoneHeightWide = Math.round(height * 0.76);

  const twoPhones = (
    <div
      style={{
        display: "flex",
        justifyContent: "center",
        alignItems: "flex-start",
        gap: isWide ? 34 : 38,
      }}
    >
      <div
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 22,
          opacity: interpolate(leftSpring, [0, 0.35], [0, 1], {
            extrapolateRight: "clamp",
          }),
          transform: `translate(${leftX}px, ${leftY}px)`,
        }}
      >
        <PhoneFrame
          screenKey="utang"
          height={isWide ? phoneHeightWide : undefined}
          width={isWide ? undefined : 410}
          tiltYDeg={7}
          tiltXDeg={3}
          floatAmplitude={8}
          floatPhaseOffset={0}
        />
        <div
          style={{
            ...glassPanelStyle({
              borderRadius: 999,
              padding: "14px 32px",
            }),
            opacity: interpolate(labelSpring, [0, 0.5], [0, 1], {
              extrapolateRight: "clamp",
            }),
            transform: `scale(${interpolate(labelSpring, [0, 1], [0.85, 1])})`,
            fontFamily: FONT_FAMILY,
            fontSize: 28,
            fontWeight: 800,
            color: PROMO_CONFIG.colors.white,
            letterSpacing: -0.4,
          }}
        >
          {cfg.leftLabel}
        </div>
      </div>

      <div
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 22,
          opacity: interpolate(rightSpring, [0, 0.35], [0, 1], {
            extrapolateRight: "clamp",
          }),
          transform: `translate(${rightX}px, ${rightY}px)`,
        }}
      >
        <PhoneFrame
          screenKey="installments"
          height={isWide ? phoneHeightWide : undefined}
          width={isWide ? undefined : 410}
          tiltYDeg={-7}
          tiltXDeg={3}
          floatAmplitude={8}
          floatPhaseOffset={35}
        />
        <div
          style={{
            ...glassPanelStyle({
              borderRadius: 999,
              padding: "14px 32px",
              border: `1.5px solid ${PROMO_CONFIG.colors.glassBlueBorder}`,
            }),
            opacity: interpolate(labelSpring, [0, 0.5], [0, 1], {
              extrapolateRight: "clamp",
            }),
            transform: `scale(${interpolate(labelSpring, [0, 1], [0.85, 1])})`,
            fontFamily: FONT_FAMILY,
            fontSize: 28,
            fontWeight: 800,
            color: PROMO_CONFIG.colors.accentBlue,
            letterSpacing: -0.4,
          }}
        >
          {cfg.rightLabel}
        </div>
      </div>
    </div>
  );

  if (isWide) {
    return (
      <AbsoluteFill>
        <AmbientBackdrop glowOffset={270} />

        <AbsoluteFill
          style={{
            display: "flex",
            flexDirection: "row",
            alignItems: "center",
            justifyContent: "space-between",
            padding: `0 ${Math.round(width * 0.065)}px`,
            gap: 64,
            boxSizing: "border-box",
          }}
        >
          <div style={{ flex: 1, maxWidth: 740 }}>
            <KineticHeadline
              line1={cfg.headline}
              line2={cfg.headlineAccent}
              fontSize={78}
              align="left"
              delay={0}
            />
          </div>

          <div style={{ flexShrink: 0 }}>{twoPhones}</div>
        </AbsoluteFill>
      </AbsoluteFill>
    );
  }

  return (
    <AbsoluteFill>
      <AmbientBackdrop glowOffset={270} />

      <div
        style={{
          position: "absolute",
          top: 185,
          left: 56,
          right: 56,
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
          top: 495,
          left: 0,
          right: 0,
          zIndex: 6,
        }}
      >
        {twoPhones}
      </div>
    </AbsoluteFill>
  );
};
