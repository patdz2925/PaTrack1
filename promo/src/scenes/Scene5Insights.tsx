import React from "react";
import {
  AbsoluteFill,
  Easing,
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

// Synthetic decorative curve points (no real app data)
const CHART_POINTS: Array<[number, number]> = [
  [24, 188],
  [124, 168],
  [226, 152],
  [330, 118],
  [432, 126],
  [538, 76],
  [642, 62],
  [736, 30],
];

function buildSmoothLinePath(points: Array<[number, number]>): string {
  if (points.length === 0) return "";
  let d = `M ${points[0][0]} ${points[0][1]}`;
  for (let i = 0; i < points.length - 1; i++) {
    const [x0, y0] = points[i];
    const [x1, y1] = points[i + 1];
    const cx = (x0 + x1) / 2;
    d += ` C ${cx} ${y0}, ${cx} ${y1}, ${x1} ${y1}`;
  }
  return d;
}

function samplePointOnPolyline(
  points: Array<[number, number]>,
  t: number
): [number, number] {
  const clamped = Math.max(0, Math.min(1, t));
  const scaled = clamped * (points.length - 1);
  const idx = Math.min(points.length - 2, Math.floor(scaled));
  const localT = scaled - idx;
  const smoothT = localT * localT * (3 - 2 * localT);
  const [x0, y0] = points[idx];
  const [x1, y1] = points[idx + 1];
  return [x0 + (x1 - x0) * localT, y0 + (y1 - y0) * smoothT];
}

const LINE_PATH = buildSmoothLinePath(CHART_POINTS);
const AREA_PATH = `${LINE_PATH} L ${CHART_POINTS[CHART_POINTS.length - 1][0]} 210 L ${CHART_POINTS[0][0]} 210 Z`;

export const Scene5Insights: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, fps } = useVideoConfig();
  const isWide = width > height;
  const cfg = PROMO_CONFIG.scenes.insights;

  const phoneSpring = spring({
    frame: Math.max(0, frame - 4),
    fps,
    config: { damping: 14, stiffness: 140, mass: 0.9 },
  });

  const chartCardSpring = spring({
    frame: Math.max(0, frame - 18),
    fps,
    config: { damping: 14, stiffness: 155, mass: 0.85 },
  });

  const drawProgress = interpolate(frame, [26, 92], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.out(Easing.cubic),
  });

  const [dotX, dotY] = samplePointOnPolyline(CHART_POINTS, drawProgress);
  const revealWidth = interpolate(drawProgress, [0, 1], [24, 760]);

  const badgeSpring = spring({
    frame: Math.max(0, frame - 78),
    fps,
    config: { damping: 13, stiffness: 180 },
  });

  const chartCard = (
    <div
      style={{
        opacity: interpolate(chartCardSpring, [0, 0.35], [0, 1], {
          extrapolateRight: "clamp",
        }),
        transform: `translateY(${interpolate(chartCardSpring, [0, 1], [120, 0])}px) scale(${interpolate(chartCardSpring, [0, 1], [0.9, 1])})`,
      }}
    >
      <div
        style={{
          ...glowingBlueGlassStyle({
            borderRadius: 36,
            padding: isWide ? "28px 34px 24px" : "24px 30px 20px",
            background: "rgba(15, 20, 32, 0.88)",
          }),
          fontFamily: FONT_FAMILY,
        }}
      >
        <div
          style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            marginBottom: 12,
          }}
        >
          <div
            style={{
              fontSize: 27,
              fontWeight: 700,
              color: PROMO_CONFIG.colors.white,
              letterSpacing: -0.5,
            }}
          >
            {cfg.chartLabel}
          </div>
          <div
            style={{
              fontSize: 21,
              fontWeight: 700,
              color: PROMO_CONFIG.colors.accentBlue,
              backgroundColor: "rgba(76, 155, 255, 0.16)",
              border: "1px solid rgba(76, 155, 255, 0.4)",
              borderRadius: 999,
              padding: "7px 18px",
              opacity: interpolate(badgeSpring, [0, 0.4], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `scale(${interpolate(badgeSpring, [0, 1], [0.8, 1])})`,
            }}
          >
            {cfg.chartHighlight}
          </div>
        </div>

        <svg
          width="100%"
          height={isWide ? "225" : "200"}
          viewBox="0 0 760 220"
          style={{ overflow: "visible", display: "block" }}
        >
          <defs>
            <linearGradient id="patrackAreaFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#4C9BFF" stopOpacity="0.48" />
              <stop offset="100%" stopColor="#4C9BFF" stopOpacity="0.0" />
            </linearGradient>
            <linearGradient id="patrackStroke" x1="0" y1="0" x2="1" y2="0">
              <stop offset="0%" stopColor="#7DC0FF" />
              <stop offset="50%" stopColor="#4C9BFF" />
              <stop offset="100%" stopColor="#34D399" />
            </linearGradient>
            <clipPath id="patrackRevealClip">
              <rect x="0" y="0" width={revealWidth} height="220" />
            </clipPath>
          </defs>

          {[46, 100, 154, 208].map((y) => (
            <line
              key={y}
              x1="20"
              y1={y}
              x2="740"
              y2={y}
              stroke="rgba(255,255,255,0.09)"
              strokeWidth="1.5"
              strokeDasharray="6 8"
            />
          ))}

          <path
            d={AREA_PATH}
            fill="url(#patrackAreaFill)"
            clipPath="url(#patrackRevealClip)"
          />

          <path
            d={LINE_PATH}
            fill="none"
            stroke="url(#patrackStroke)"
            strokeWidth="7"
            strokeLinecap="round"
            strokeLinejoin="round"
            pathLength={1000}
            strokeDasharray={1000}
            strokeDashoffset={1000 * (1 - drawProgress)}
          />

          {drawProgress > 0.02 ? (
            <g>
              <line
                x1={dotX}
                y1={dotY}
                x2={dotX}
                y2={208}
                stroke="rgba(76, 155, 255, 0.45)"
                strokeWidth="2.5"
                strokeDasharray="5 5"
              />
              <circle
                cx={dotX}
                cy={dotY}
                r="18"
                fill="rgba(76, 155, 255, 0.30)"
              />
              <circle
                cx={dotX}
                cy={dotY}
                r="9"
                fill="#FFFFFF"
                stroke="#4C9BFF"
                strokeWidth="4.5"
              />
            </g>
          ) : null}
        </svg>
      </div>
    </div>
  );

  if (isWide) {
    return (
      <AbsoluteFill>
        <AmbientBackdrop glowOffset={360} />

        <AbsoluteFill
          style={{
            display: "flex",
            flexDirection: "row",
            alignItems: "center",
            justifyContent: "space-between",
            padding: `0 ${Math.round(width * 0.075)}px`,
            gap: 88,
            boxSizing: "border-box",
          }}
        >
          <div
            style={{
              flex: 1,
              display: "flex",
              flexDirection: "column",
              alignItems: "flex-start",
              gap: 40,
            }}
          >
            <KineticHeadline
              line1={cfg.headline}
              line2={cfg.headlineAccent}
              fontSize={82}
              align="left"
              delay={0}
            />
            <div style={{ width: "100%", maxWidth: 840 }}>{chartCard}</div>
          </div>

          <div
            style={{
              flexShrink: 0,
              marginRight: 24,
              opacity: interpolate(phoneSpring, [0, 0.35], [0, 1], {
                extrapolateRight: "clamp",
              }),
              transform: `translateY(${interpolate(phoneSpring, [0, 1], [220, 0])}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])})`,
            }}
          >
            <PhoneFrame
              screenKey="progress"
              height={Math.round(height * 0.8)}
              tiltYDeg={-7}
              tiltXDeg={3}
              floatAmplitude={7}
              floatPhaseOffset={20}
            />
          </div>
        </AbsoluteFill>
      </AbsoluteFill>
    );
  }

  return (
    <AbsoluteFill>
      <AmbientBackdrop glowOffset={360} />

      <div
        style={{
          position: "absolute",
          top: 180,
          left: 60,
          right: 60,
          zIndex: 10,
        }}
      >
        <KineticHeadline
          line1={cfg.headline}
          line2={cfg.headlineAccent}
          fontSize={78}
          delay={0}
        />
      </div>

      <div
        style={{
          position: "absolute",
          top: 430,
          left: 0,
          right: 0,
          display: "flex",
          justifyContent: "center",
          opacity: interpolate(phoneSpring, [0, 0.35], [0, 1], {
            extrapolateRight: "clamp",
          }),
          transform: `translateY(${interpolate(phoneSpring, [0, 1], [240, 0])}px) scale(${interpolate(phoneSpring, [0, 1], [0.9, 1])})`,
          zIndex: 5,
        }}
      >
        <PhoneFrame
          screenKey="progress"
          width={410}
          tiltYDeg={-6}
          tiltXDeg={3}
          floatAmplitude={6}
          floatPhaseOffset={20}
        />
      </div>

      <div
        style={{
          position: "absolute",
          bottom: 270,
          left: 64,
          right: 64,
          zIndex: 14,
        }}
      >
        {chartCard}
      </div>
    </AbsoluteFill>
  );
};
