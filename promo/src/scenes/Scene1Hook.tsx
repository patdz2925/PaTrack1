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
import { HAS_LOGO, HAS_POP } from "../generated-assets";
import { FONT_FAMILY, glowingBlueGlassStyle } from "../theme";

export const Scene1Hook: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const isWide = width > height;
  const cfg = PROMO_CONFIG.scenes.hook;

  // Fast kinetic zoom-in for the opening hook headline
  const textSpring1 = spring({
    frame,
    fps,
    config: { damping: 13, stiffness: 230, mass: 0.7 },
  });

  const textSpring2 = spring({
    frame: Math.max(0, frame - 5),
    fps,
    config: { damping: 13, stiffness: 230, mass: 0.7 },
  });

  const scale1 = interpolate(textSpring1, [0, 1], [0.58, 1]);
  const blur1 = interpolate(textSpring1, [0, 0.75, 1], [14, 0, 0]);

  const scale2 = interpolate(textSpring2, [0, 1], [0.54, 1]);
  const blur2 = interpolate(textSpring2, [0, 0.75, 1], [14, 0, 0]);

  const gentleZoom = interpolate(frame, [0, 100], [1, 1.05]);

  // Peso coin entrance & 3D flip
  const coinEnter = spring({
    frame: Math.max(0, frame - 20),
    fps,
    config: { damping: 12, stiffness: 165, mass: 0.85 },
  });

  const flipProgress = spring({
    frame: Math.max(0, frame - 22),
    fps,
    config: { damping: 18, stiffness: 90, mass: 1.05 },
  });
  const coinRotateY = interpolate(flipProgress, [0, 1], [-180, 720]);
  const coinFloatY = Math.sin(frame * 0.1) * 8;

  // Hook transition: hand off from peso coin to the real PaTrack logo at frame 68
  const logoTransition = HAS_LOGO
    ? spring({
        frame: Math.max(0, frame - 68),
        fps,
        config: { damping: 13, stiffness: 190, mass: 0.8 },
      })
    : 0;

  const coinFadeOut = interpolate(logoTransition, [0, 0.65], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const coinExitScale = interpolate(logoTransition, [0, 1], [1, 0.55]);

  const logoScale = interpolate(logoTransition, [0, 1], [0.4, 1]);
  const logoOpacity = interpolate(logoTransition, [0, 0.35], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const emblemSize = isWide ? 300 : 260;
  const shineX = interpolate(frame, [30, 68], [-emblemSize * 0.8, emblemSize], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  const badgeSpring = spring({
    frame: Math.max(0, frame - 36),
    fps,
    config: { damping: 15, stiffness: 170 },
  });

  const headlineBlock = (
    <div
      style={{
        display: "flex",
        flexDirection: "column",
        alignItems: isWide ? "flex-start" : "center",
        textAlign: isWide ? "left" : "center",
        transform: `scale(${gentleZoom})`,
        transformOrigin: isWide ? "left center" : "center center",
        gap: 8,
      }}
    >
      <div
        style={{
          fontSize: isWide ? 94 : 88,
          fontWeight: 800,
          lineHeight: 1.04,
          letterSpacing: -3,
          color: PROMO_CONFIG.colors.white,
          opacity: interpolate(textSpring1, [0, 0.3], [0, 1], {
            extrapolateRight: "clamp",
          }),
          transform: `scale(${scale1})`,
          filter: `blur(${blur1}px)`,
          textShadow: "0 12px 36px rgba(0,0,0,0.5)",
        }}
      >
        {cfg.headlineTop}
      </div>
      <div
        style={{
          fontSize: isWide ? 104 : 98,
          fontWeight: 900,
          lineHeight: 1.04,
          letterSpacing: -3.2,
          color: PROMO_CONFIG.colors.accentBlue,
          opacity: interpolate(textSpring2, [0, 0.3], [0, 1], {
            extrapolateRight: "clamp",
          }),
          transform: `scale(${scale2})`,
          filter: `blur(${blur2}px)`,
          textShadow:
            "0 0 46px rgba(76, 155, 255, 0.52), 0 12px 32px rgba(0, 0, 0, 0.55)",
        }}
      >
        {cfg.headlineAccent}
      </div>

      {isWide ? (
        <div
          style={{
            marginTop: 34,
            ...glowingBlueGlassStyle({
              borderRadius: 999,
              padding: "18px 40px",
            }),
            opacity: interpolate(badgeSpring, [0, 0.5], [0, 1], {
              extrapolateRight: "clamp",
            }),
            transform: `translateY(${interpolate(badgeSpring, [0, 1], [28, 0])}px)`,
          }}
        >
          <span
            style={{
              fontSize: 32,
              fontWeight: 700,
              color: PROMO_CONFIG.colors.white,
              letterSpacing: -0.4,
            }}
          >
            {cfg.subBadge}
          </span>
        </div>
      ) : null}
    </div>
  );

  const emblemBlock = (
    <div
      style={{
        width: emblemSize,
        height: emblemSize,
        position: "relative",
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
      }}
    >
      {/* 3D Flipping Peso Coin */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          perspective: 1100,
          opacity:
            interpolate(coinEnter, [0, 0.35], [0, 1], {
              extrapolateRight: "clamp",
            }) * coinFadeOut,
          transform: `translateY(${interpolate(coinEnter, [0, 1], [110, 0]) + coinFloatY}px) scale(${interpolate(coinEnter, [0, 1], [0.25, 1]) * coinExitScale})`,
        }}
      >
        <div
          style={{
            position: "absolute",
            inset: -52,
            borderRadius: "50%",
            background:
              "radial-gradient(circle, rgba(76,155,255,0.45) 0%, rgba(76,155,255,0) 70%)",
            filter: "blur(32px)",
          }}
        />
        <div
          style={{
            width: emblemSize,
            height: emblemSize,
            borderRadius: "50%",
            transform: `rotateY(${coinRotateY}deg)`,
            transformStyle: "preserve-3d",
            position: "relative",
            background:
              "linear-gradient(145deg, #6BB0FF 0%, #2F7DE1 48%, #153973 100%)",
            boxShadow:
              "0 28px 64px rgba(0, 0, 0, 0.65), 0 0 55px rgba(76, 155, 255, 0.45), inset 0 4px 8px rgba(255, 255, 255, 0.45)",
            border: "6px solid rgba(255, 255, 255, 0.45)",
            display: "flex",
            alignItems: "center",
            justifyContent: "center",
            overflow: "hidden",
            boxSizing: "border-box",
          }}
        >
          <div
            style={{
              position: "absolute",
              inset: 16,
              borderRadius: "50%",
              border: "2.5px dashed rgba(255, 255, 255, 0.38)",
            }}
          />
          <div
            style={{
              position: "absolute",
              top: -40,
              left: shineX,
              width: 96,
              height: emblemSize + 100,
              background:
                "linear-gradient(90deg, rgba(255,255,255,0), rgba(255,255,255,0.34), rgba(255,255,255,0))",
              transform: "rotate(24deg)",
            }}
          />
          <div
            style={{
              fontSize: isWide ? 162 : 144,
              fontWeight: 900,
              color: PROMO_CONFIG.colors.white,
              lineHeight: 1,
              textShadow: "0 8px 24px rgba(10, 26, 62, 0.45)",
              position: "relative",
              zIndex: 2,
            }}
          >
            {cfg.currencySymbol}
          </div>
        </div>
      </div>

      {/* Real PaTrack App Logo transition reveal */}
      {HAS_LOGO && frame >= 66 ? (
        <div
          style={{
            position: "relative",
            zIndex: 4,
            opacity: logoOpacity,
            transform: `scale(${logoScale})`,
          }}
        >
          <AppLogo size={Math.round(emblemSize * 0.88)} withGlow />
        </div>
      ) : null}
    </div>
  );

  return (
    <AbsoluteFill>
      <AmbientBackdrop glowOffset={0} />

      {HAS_POP ? (
        <Sequence from={0} durationInFrames={18}>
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
          gap: isWide ? 120 : 60,
          boxSizing: "border-box",
        }}
      >
        {headlineBlock}
        {emblemBlock}

        {!isWide ? (
          <div
            style={{
              ...glowingBlueGlassStyle({
                borderRadius: 999,
                padding: "18px 40px",
              }),
              opacity: interpolate(badgeSpring, [0, 0.5], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `translateY(${interpolate(badgeSpring, [0, 1], [32, 0])}px) scale(${interpolate(badgeSpring, [0, 1], [0.9, 1])})`,
            }}
          >
            <span
              style={{
                fontSize: 32,
                fontWeight: 700,
                color: PROMO_CONFIG.colors.white,
                letterSpacing: -0.4,
              }}
            >
              {cfg.subBadge}
            </span>
          </div>
        ) : null}
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
