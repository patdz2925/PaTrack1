import React from "react";
import { AbsoluteFill, useCurrentFrame, useVideoConfig } from "remotion";
import { PROMO_CONFIG } from "../config";

interface AmbientBackdropProps {
  /** Accent intensity multiplier for scene variety */
  glowOffset?: number;
}

export const AmbientBackdrop: React.FC<AmbientBackdropProps> = ({
  glowOffset = 0,
}) => {
  const frame = useCurrentFrame();
  const { width, height } = useVideoConfig();
  const phase = (frame + glowOffset) * 0.025;
  const baseDim = Math.min(width, height);

  const blob1Size = Math.round(baseDim * 0.78);
  const blob2Size = Math.round(baseDim * 0.82);
  const blob3Size = Math.round(baseDim * 0.64);

  const blob1X = width * 0.16 + Math.sin(phase) * (width * 0.045);
  const blob1Y = height * 0.16 + Math.cos(phase * 0.8) * (height * 0.035);

  const blob2X = width * 0.85 + Math.cos(phase * 0.9) * (width * 0.04);
  const blob2Y = height * 0.68 + Math.sin(phase * 0.7) * (height * 0.04);

  const blob3X = width * 0.24 + Math.sin(phase * 0.6 + 1.5) * (width * 0.04);
  const blob3Y = height * 0.84 + Math.cos(phase * 0.5) * (height * 0.03);

  return (
    <AbsoluteFill
      style={{
        backgroundColor: PROMO_CONFIG.colors.background,
        overflow: "hidden",
      }}
    >
      {/* Electric blue volumetric glow (upper left) */}
      <div
        style={{
          position: "absolute",
          left: blob1X - blob1Size / 2,
          top: blob1Y - blob1Size / 2,
          width: blob1Size,
          height: blob1Size,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(76,155,255,0.30) 0%, rgba(76,155,255,0.06) 45%, rgba(76,155,255,0) 72%)",
          filter: "blur(55px)",
        }}
      />

      {/* Deep indigo / blue mid-right glow */}
      <div
        style={{
          position: "absolute",
          left: blob2X - blob2Size / 2,
          top: blob2Y - blob2Size / 2,
          width: blob2Size,
          height: blob2Size,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(99,102,241,0.24) 0%, rgba(76,155,255,0.08) 45%, rgba(14,14,14,0) 72%)",
          filter: "blur(65px)",
        }}
      />

      {/* Subtle mint ambient accent bottom-left */}
      <div
        style={{
          position: "absolute",
          left: blob3X - blob3Size / 2,
          top: blob3Y - blob3Size / 2,
          width: blob3Size,
          height: blob3Size,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(52,211,153,0.16) 0%, rgba(52,211,153,0.0) 70%)",
          filter: "blur(60px)",
        }}
      />

      {/* Subtle geometric grid lines for sleek fintech texture */}
      <div
        style={{
          position: "absolute",
          inset: 0,
          backgroundImage:
            "radial-gradient(rgba(255,255,255,0.05) 1.5px, transparent 1.5px)",
          backgroundSize: "48px 48px",
          opacity: 0.45,
        }}
      />
    </AbsoluteFill>
  );
};
