import React from "react";
import { Img, staticFile } from "remotion";
import { PROMO_CONFIG } from "../config";
import { HAS_LOGO } from "../generated-assets";

interface AppLogoProps {
  size: number;
  opacity?: number;
  withGlow?: boolean;
  style?: React.CSSProperties;
}

/**
 * Renders the real PaTrack 1024x1024 app icon (public/logo/logo.png)
 * inside an iOS-style rounded-square mask (22.5% corner radius) with a soft shadow.
 * Never redraws or alters the logo artwork.
 */
export const AppLogo: React.FC<AppLogoProps> = ({
  size,
  opacity = 1,
  withGlow = false,
  style,
}) => {
  if (!HAS_LOGO) {
    return null;
  }

  const radius = Math.round(size * PROMO_CONFIG.logo.cornerRadiusRatio);

  return (
    <div
      style={{
        position: "relative",
        width: size,
        height: size,
        opacity,
        flexShrink: 0,
        ...style,
      }}
    >
      {withGlow ? (
        <div
          style={{
            position: "absolute",
            inset: -Math.round(size * 0.22),
            borderRadius: radius + Math.round(size * 0.14),
            background:
              "radial-gradient(circle, rgba(76,155,255,0.48) 0%, rgba(76,155,255,0) 70%)",
            filter: "blur(34px)",
            pointerEvents: "none",
          }}
        />
      ) : null}

      <div
        style={{
          position: "relative",
          width: "100%",
          height: "100%",
          borderRadius: radius,
          overflow: "hidden",
          boxShadow: withGlow
            ? "0 26px 64px rgba(0, 0, 0, 0.68), 0 0 36px rgba(76, 155, 255, 0.28)"
            : "0 12px 30px rgba(0, 0, 0, 0.45)",
        }}
      >
        <Img
          src={staticFile(PROMO_CONFIG.logo.path)}
          style={{
            width: "100%",
            height: "100%",
            objectFit: "cover",
            display: "block",
          }}
        />
      </div>
    </div>
  );
};
