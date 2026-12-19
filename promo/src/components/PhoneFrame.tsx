import React from "react";
import { Img, OffthreadVideo, staticFile, useCurrentFrame } from "remotion";
import { PROMO_CONFIG } from "../config";
import {
  AVAILABLE_CLIPS,
  AVAILABLE_SCREENS,
  SCREEN_DIMENSIONS,
} from "../generated-assets";

export type ScreenKey = keyof typeof PROMO_CONFIG.screens;
export type ClipKey = keyof typeof PROMO_CONFIG.clips;

/** Standard iPhone 19.5:9 portrait aspect ratio (height / width). */
const PHONE_ASPECT_RATIO = 2532 / 1170;

interface PhoneFrameProps {
  screenKey: ScreenKey;
  /** Optional video clip in public/clips/ to play instead of the still screenshot. */
  clipKey?: ClipKey;
  /** Explicit outer width in pixels (ignored if height is provided). */
  width?: number;
  /** Explicit outer height in pixels (width is derived cleanly from iPhone aspect ratio). */
  height?: number;
  tiltYDeg?: number;
  tiltXDeg?: number;
  floatAmplitude?: number;
  floatPhaseOffset?: number;
}

export const PhoneFrame: React.FC<PhoneFrameProps> = ({
  screenKey,
  clipKey,
  width: explicitWidth,
  height: explicitHeight,
  tiltYDeg = 0,
  tiltXDeg = 3,
  floatAmplitude = 10,
  floatPhaseOffset = 0,
}) => {
  const frame = useCurrentFrame();

  const height = explicitHeight
    ? Math.round(explicitHeight)
    : Math.round((explicitWidth ?? 480) * PHONE_ASPECT_RATIO);
  const width = explicitHeight
    ? Math.round(height / PHONE_ASPECT_RATIO)
    : Math.round(explicitWidth ?? 480);

  const bezel = Math.max(10, Math.round(width * 0.032));
  const outerRadius = Math.round(width * 0.145);
  const innerRadius = Math.max(18, outerRadius - bezel);
  const innerW = width - bezel * 2;
  const innerH = height - bezel * 2;

  const screenPath = PROMO_CONFIG.screens[screenKey];
  const screenFile = screenPath.split("/").pop() ?? "";
  const hasScreen = Boolean(AVAILABLE_SCREENS[screenFile]);

  const clipCfg = clipKey ? PROMO_CONFIG.clips[clipKey] : undefined;
  const clipFile = clipCfg ? clipCfg.path.split("/").pop() ?? "" : "";
  const hasClip = Boolean(clipCfg && AVAILABLE_CLIPS[clipFile]);

  // Privacy blur boxes in the screenshot's own pixel coordinates,
  // mapped precisely through object-fit: cover inside the transformed container.
  const blurRegions = PROMO_CONFIG.blurRegions[screenKey] ?? [];
  const naturalDims = SCREEN_DIMENSIONS[screenFile] ?? {
    width: 1170,
    height: 2532,
  };
  const coverScale = Math.max(
    innerW / naturalDims.width,
    innerH / naturalDims.height
  );
  const coverOffsetX = (innerW - naturalDims.width * coverScale) / 2;
  const coverOffsetY = (innerH - naturalDims.height * coverScale) / 2;

  const floatY =
    Math.sin((frame + floatPhaseOffset) * 0.07) * floatAmplitude;
  const subtleRoll =
    Math.cos((frame + floatPhaseOffset) * 0.05) * 0.9;

  return (
    <div
      style={{
        width,
        height,
        position: "relative",
        transform: `perspective(1400px) translateY(${floatY}px) rotateX(${tiltXDeg}deg) rotateY(${tiltYDeg}deg) rotateZ(${subtleRoll}deg)`,
      }}
    >
      {/* Subtle luminous blue back halo */}
      <div
        style={{
          position: "absolute",
          inset: -18,
          borderRadius: outerRadius + 16,
          background:
            "radial-gradient(circle at 50% 40%, rgba(76, 155, 255, 0.25), rgba(76, 155, 255, 0) 70%)",
          filter: "blur(26px)",
          zIndex: 0,
        }}
      />

      {/* Metallic titanium-dark phone chassis */}
      <div
        style={{
          position: "relative",
          zIndex: 1,
          width: "100%",
          height: "100%",
          borderRadius: outerRadius,
          padding: bezel,
          background:
            "linear-gradient(145deg, #3A3D45 0%, #1B1C20 35%, #0B0B0D 75%, #2C2F37 100%)",
          boxShadow:
            "0 36px 80px rgba(0, 0, 0, 0.72), 0 0 0 1.5px rgba(255, 255, 255, 0.18), inset 0 1px 2px rgba(255, 255, 255, 0.28)",
          boxSizing: "border-box",
        }}
      >
        {/* Inner screen area */}
        <div
          style={{
            position: "relative",
            width: "100%",
            height: "100%",
            borderRadius: innerRadius,
            overflow: "hidden",
            backgroundColor: "#0E0E0E",
          }}
        >
          {hasClip && clipCfg ? (
            <OffthreadVideo
              src={staticFile(clipCfg.path)}
              muted
              startFrom={clipCfg.startFromFrames}
              endAt={clipCfg.endAtFrames}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                display: "block",
              }}
            />
          ) : hasScreen ? (
            <Img
              src={staticFile(screenPath)}
              style={{
                width: "100%",
                height: "100%",
                objectFit: "cover",
                display: "block",
              }}
            />
          ) : null}

          {/* Frosted privacy blur boxes inside the same transformed container */}
          {blurRegions.map((region, idx) => {
            const boxLeft = coverOffsetX + region.x * coverScale;
            const boxTop = coverOffsetY + region.y * coverScale;
            const boxW = region.width * coverScale;
            const boxH = region.height * coverScale;
            const boxRadius = Math.max(
              6,
              Math.round((region.radius ?? 18) * coverScale)
            );
            return (
              <div
                key={idx}
                style={{
                  position: "absolute",
                  left: boxLeft,
                  top: boxTop,
                  width: boxW,
                  height: boxH,
                  borderRadius: boxRadius,
                  overflow: "hidden",
                  border: "1px solid rgba(255, 255, 255, 0.42)",
                  boxShadow: "0 4px 14px rgba(0, 0, 0, 0.12)",
                  pointerEvents: "none",
                }}
              >
                {/* Clipped Gaussian-blurred media layer (immune to Chromium 3D backdrop-filter flattening) */}
                {hasScreen && !hasClip ? (
                  <Img
                    src={staticFile(screenPath)}
                    style={{
                      position: "absolute",
                      left: -boxLeft,
                      top: -boxTop,
                      width: innerW,
                      height: innerH,
                      objectFit: "cover",
                      filter: "blur(12px)",
                      display: "block",
                    }}
                  />
                ) : null}
                {/* Frosted translucent white overlay */}
                <div
                  style={{
                    position: "absolute",
                    inset: 0,
                    backgroundColor: "rgba(255, 255, 255, 0.34)",
                    backdropFilter: "blur(14px)",
                    WebkitBackdropFilter: "blur(14px)",
                  }}
                />
              </div>
            );
          })}

          {/* Dynamic Island notch */}
          <div
            style={{
              position: "absolute",
              top: Math.round(width * 0.026),
              left: "50%",
              transform: "translateX(-50%)",
              width: Math.round(width * 0.27),
              height: Math.round(width * 0.068),
              borderRadius: 999,
              backgroundColor: "#0A0A0C",
              boxShadow: "inset 0 0 0 1px rgba(255,255,255,0.08)",
              display: "flex",
              alignItems: "center",
              justifyContent: "flex-end",
              paddingRight: Math.round(width * 0.022),
              boxSizing: "border-box",
            }}
          >
            <div
              style={{
                width: Math.round(width * 0.026),
                height: Math.round(width * 0.026),
                borderRadius: "50%",
                background:
                  "radial-gradient(circle at 35% 35%, #263B59, #090C12)",
              }}
            />
          </div>

          {/* Subtle glass screen reflection sheen */}
          <div
            style={{
              position: "absolute",
              inset: 0,
              background:
                "linear-gradient(125deg, rgba(255,255,255,0.10) 0%, rgba(255,255,255,0) 34%)",
              pointerEvents: "none",
            }}
          />
        </div>
      </div>
    </div>
  );
};
