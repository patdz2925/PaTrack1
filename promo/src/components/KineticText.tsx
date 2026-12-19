import React from "react";
import {
  Audio,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { PROMO_CONFIG } from "../config";
import { HAS_POP } from "../generated-assets";
import { FONT_FAMILY } from "../theme";

interface KineticHeadlineProps {
  line1: string;
  line2?: string;
  accentSecondLine?: boolean;
  delay?: number;
  fontSize?: number;
  zoomFrom?: number;
  align?: "center" | "left";
}

export const KineticHeadline: React.FC<KineticHeadlineProps> = ({
  line1,
  line2,
  accentSecondLine = true,
  delay = 0,
  fontSize = 76,
  zoomFrom = 0.86,
  align = "center",
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p1 = spring({
    frame: Math.max(0, frame - delay),
    fps,
    config: { damping: 14, stiffness: 180, mass: 0.8 },
  });

  const p2 = spring({
    frame: Math.max(0, frame - delay - 5),
    fps,
    config: { damping: 14, stiffness: 180, mass: 0.8 },
  });

  const scale1 = interpolate(p1, [0, 1], [zoomFrom, 1]);
  const y1 = interpolate(p1, [0, 1], [36, 0]);
  const blur1 = interpolate(p1, [0, 0.7, 1], [10, 0, 0]);

  const scale2 = interpolate(p2, [0, 1], [zoomFrom, 1]);
  const y2 = interpolate(p2, [0, 1], [40, 0]);
  const blur2 = interpolate(p2, [0, 0.7, 1], [10, 0, 0]);

  return (
    <div
      style={{
        fontFamily: FONT_FAMILY,
        textAlign: align,
        display: "flex",
        flexDirection: "column",
        alignItems: align === "center" ? "center" : "flex-start",
        gap: 6,
      }}
    >
      {/* Optional soft pop SFX when headline enters */}
      {HAS_POP ? (
        <Sequence from={delay} durationInFrames={18}>
          <Audio
            src={staticFile(PROMO_CONFIG.audio.sfx.popPath)}
            volume={PROMO_CONFIG.audio.sfx.popVolume}
          />
        </Sequence>
      ) : null}

      <div
        style={{
          fontSize,
          fontWeight: 800,
          lineHeight: 1.06,
          letterSpacing: -2.2,
          color: PROMO_CONFIG.colors.white,
          opacity: interpolate(p1, [0, 0.35], [0, 1], {
            extrapolateRight: "clamp",
          }),
          transform: `translateY(${y1}px) scale(${scale1})`,
          filter: `blur(${blur1}px)`,
          textShadow: "0 8px 28px rgba(0, 0, 0, 0.45)",
        }}
      >
        {line1}
      </div>

      {line2 ? (
        <div
          style={{
            fontSize,
            fontWeight: 900,
            lineHeight: 1.06,
            letterSpacing: -2.2,
            color: accentSecondLine
              ? PROMO_CONFIG.colors.accentBlue
              : PROMO_CONFIG.colors.white,
            opacity: interpolate(p2, [0, 0.35], [0, 1], {
              extrapolateRight: "clamp",
            }),
            transform: `translateY(${y2}px) scale(${scale2})`,
            filter: `blur(${blur2}px)`,
            textShadow: accentSecondLine
              ? "0 0 36px rgba(76, 155, 255, 0.42), 0 8px 24px rgba(0, 0, 0, 0.45)"
              : "0 8px 28px rgba(0, 0, 0, 0.45)",
          }}
        >
          {line2}
        </div>
      ) : null}
    </div>
  );
};
