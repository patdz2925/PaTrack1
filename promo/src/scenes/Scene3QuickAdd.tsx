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

export const Scene3QuickAdd: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const isWide = width > height;
  const cfg = PROMO_CONFIG.scenes.quickAdd;

  const phoneSpring = spring({
    frame: Math.max(0, frame - 3),
    fps,
    config: { damping: 14, stiffness: 145, mass: 0.85 },
  });

  const phoneY = interpolate(phoneSpring, [0, 1], [isWide ? 220 : 300, 0]);
  const phoneScale = interpolate(phoneSpring, [0, 1], [0.9, 1]);

  const pillSpring = spring({
    frame: Math.max(0, frame - 36),
    fps,
    config: { damping: 13, stiffness: 170, mass: 0.8 },
  });

  const pillY = interpolate(pillSpring, [0, 1], [140, 0]);
  const pillScale = interpolate(pillSpring, [0, 1], [0.78, 1]);
  const pillOpacity = interpolate(pillSpring, [0, 0.3], [0, 1], {
    extrapolateRight: "clamp",
  });

  const pulseCycle = Math.max(0, (frame - 52) % 36);
  const pulseScale = interpolate(pulseCycle, [0, 35], [1, 1.55], {
    extrapolateRight: "clamp",
  });
  const pulseOpacity = interpolate(pulseCycle, [0, 35], [0.55, 0], {
    extrapolateRight: "clamp",
  });

  const controlCenterPill = (
    <div
      style={{
        opacity: pillOpacity,
        transform: `translateY(${pillY}px) scale(${pillScale})`,
      }}
    >
      <div
        style={{
          ...glowingBlueGlassStyle({
            borderRadius: 40,
            padding: "26px 32px",
            background: "rgba(18, 22, 32, 0.86)",
          }),
          display: "flex",
          alignItems: "center",
          gap: 24,
          fontFamily: FONT_FAMILY,
        }}
      >
        <div
          style={{
            position: "relative",
            width: 86,
            height: 86,
            flexShrink: 0,
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
          }}
        >
          {frame >= 52 ? (
            <div
              style={{
                position: "absolute",
                inset: 0,
                borderRadius: "50%",
                border: `3px solid ${PROMO_CONFIG.colors.accentBlue}`,
                transform: `scale(${pulseScale})`,
                opacity: pulseOpacity,
              }}
            />
          ) : null}
          <div
            style={{
              width: 86,
              height: 86,
              borderRadius: "50%",
              background: "linear-gradient(145deg, #6EB2FF 0%, #2F7DE1 100%)",
              boxShadow: "0 10px 28px rgba(76, 155, 255, 0.45)",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
            }}
          >
            <svg
              width="42"
              height="42"
              viewBox="0 0 24 24"
              fill="none"
              stroke="#FFFFFF"
              strokeWidth="3.2"
              strokeLinecap="round"
            >
              <line x1="12" y1="5" x2="12" y2="19" />
              <line x1="5" y1="12" x2="19" y2="12" />
            </svg>
          </div>
        </div>

        <div style={{ display: "flex", flexDirection: "column", gap: 6 }}>
          <div
            style={{
              fontSize: isWide ? 34 : 31,
              fontWeight: 800,
              color: PROMO_CONFIG.colors.white,
              lineHeight: 1.16,
              letterSpacing: -0.7,
            }}
          >
            {cfg.controlCenterLabel}
          </div>
          <div
            style={{
              fontSize: 23,
              fontWeight: 600,
              color: PROMO_CONFIG.colors.accentBlue,
              letterSpacing: -0.2,
            }}
          >
            {cfg.controlCenterSub}
          </div>
        </div>
      </div>
    </div>
  );

  if (isWide) {
    return (
      <AbsoluteFill>
        <AmbientBackdrop glowOffset={180} />

        <AbsoluteFill
          style={{
            display: "flex",
            flexDirection: "row",
            alignItems: "center",
            justifyContent: "space-between",
            padding: `0 ${Math.round(width * 0.08)}px`,
            gap: 96,
            boxSizing: "border-box",
          }}
        >
          {/* Left side: phone at ~80% of 16:9 height */}
          <div
            style={{
              flexShrink: 0,
              marginLeft: 30,
              opacity: interpolate(phoneSpring, [0, 0.35], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `translateY(${phoneY}px) scale(${phoneScale})`,
            }}
          >
            <PhoneFrame
              screenKey="addTransaction"
              clipKey="quickAdd"
              height={Math.round(height * 0.8)}
              tiltYDeg={7}
              tiltXDeg={3}
              floatAmplitude={8}
              floatPhaseOffset={15}
            />
          </div>

          {/* Right side: Headline + Control Center pill */}
          <div
            style={{
              flex: 1,
              display: "flex",
              flexDirection: "column",
              alignItems: "flex-start",
              gap: 48,
            }}
          >
            <KineticHeadline
              line1={cfg.headline}
              line2={cfg.headlineAccent}
              fontSize={82}
              align="left"
              delay={0}
            />
            <div style={{ width: "100%", maxWidth: 820 }}>{controlCenterPill}</div>
          </div>
        </AbsoluteFill>
      </AbsoluteFill>
    );
  }

  // Vertical 9:16 layout with TikTok safe margins
  const phoneShiftUp = interpolate(pillSpring, [0, 1], [0, -34]);

  return (
    <AbsoluteFill>
      <AmbientBackdrop glowOffset={180} />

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
          top: 445,
          left: 0,
          right: 0,
          display: "flex",
          justifyContent: "center",
          opacity: interpolate(phoneSpring, [0, 0.35], [0, 1], {
            extrapolateRight: "clamp",
          }),
          transform: `translateY(${phoneY + phoneShiftUp}px) scale(${phoneScale})`,
          zIndex: 5,
        }}
      >
        <PhoneFrame
          screenKey="addTransaction"
          clipKey="quickAdd"
          width={435}
          tiltYDeg={5}
          tiltXDeg={3}
          floatAmplitude={7}
          floatPhaseOffset={15}
        />
      </div>

      <div
        style={{
          position: "absolute",
          bottom: 275,
          left: 64,
          right: 64,
          zIndex: 15,
        }}
      >
        {controlCenterPill}
      </div>
    </AbsoluteFill>
  );
};
