import React from "react";
import {
  AbsoluteFill,
  Audio,
  interpolate,
  Sequence,
  staticFile,
  useVideoConfig,
} from "remotion";
import { linearTiming, TransitionSeries } from "@remotion/transitions";
import { fade } from "@remotion/transitions/fade";
import { slide } from "@remotion/transitions/slide";
import {
  ACTIVE_SCENES,
  ACTIVE_TRANSITION_STARTS,
  type SceneId,
} from "./active-scenes";
import { AppLogo } from "./components/AppLogo";
import { PROMO_CONFIG } from "./config";
import { HAS_LOGO, HAS_MUSIC, HAS_WHOOSH } from "./generated-assets";
import { Scene1Hook } from "./scenes/Scene1Hook";
import { Scene2Home } from "./scenes/Scene2Home";
import { Scene3QuickAdd } from "./scenes/Scene3QuickAdd";
import { Scene4UtangInstallments } from "./scenes/Scene4UtangInstallments";
import { Scene5Insights } from "./scenes/Scene5Insights";
import { Scene6Private } from "./scenes/Scene6Private";
import { Scene7CTA } from "./scenes/Scene7CTA";

const renderSceneById = (id: SceneId): React.ReactNode => {
  switch (id) {
    case "hook":
      return <Scene1Hook />;
    case "home":
      return <Scene2Home />;
    case "quickAdd":
      return <Scene3QuickAdd />;
    case "utangInstallments":
      return <Scene4UtangInstallments />;
    case "insights":
      return <Scene5Insights />;
    case "private":
      return <Scene6Private />;
    case "cta":
      return <Scene7CTA />;
  }
};

export const PaTrackPromo: React.FC = () => {
  const { width, height, fps, durationInFrames } = useVideoConfig();
  const isWide = width > height;
  const t = PROMO_CONFIG.video.transitionFrames;
  const audioCfg = PROMO_CONFIG.audio;

  const fadeInFrames = Math.max(1, Math.round(audioCfg.fadeInSec * fps));
  const fadeOutFrames = Math.max(1, Math.round(audioCfg.fadeOutSec * fps));
  const fadeOutStart = Math.max(fadeInFrames, durationInFrames - fadeOutFrames);

  // Subtle corner watermark: ~8% of width in 9:16 (86px) and proportional in 16:9 (104px),
  // 70% opacity, placed within safe margins.
  const watermarkSize = isWide
    ? Math.round(Math.min(width * 0.08, height * 0.095))
    : Math.round(width * 0.08);

  return (
    <AbsoluteFill style={{ backgroundColor: PROMO_CONFIG.colors.background }}>
      {/* Optional soundtrack: trimmed to active duration, 0.5s fade-in, 1.5s fade-out */}
      {HAS_MUSIC ? (
        <Audio
          src={staticFile(audioCfg.path)}
          endAt={durationInFrames}
          volume={(f) => {
            const inGain = interpolate(f, [0, fadeInFrames], [0, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            });
            const outGain = interpolate(
              f,
              [fadeOutStart, durationInFrames],
              [1, 0],
              {
                extrapolateLeft: "clamp",
                extrapolateRight: "clamp",
              }
            );
            return audioCfg.volume * Math.min(inGain, outGain);
          }}
        />
      ) : null}

      {/* Optional soft whoosh SFX synced to each active transition */}
      {HAS_WHOOSH
        ? ACTIVE_TRANSITION_STARTS.map((startFrame, idx) => (
            <Sequence
              key={`whoosh-${idx}`}
              from={startFrame}
              durationInFrames={24}
            >
              <Audio
                src={staticFile(audioCfg.sfx.whooshPath)}
                volume={audioCfg.sfx.whooshVolume}
              />
            </Sequence>
          ))
        : null}

      {/* Active scenes only (missing screenshot/clip scenes are skipped automatically) */}
      <TransitionSeries>
        {ACTIVE_SCENES.map((scene, idx) => {
          const isLast = idx === ACTIVE_SCENES.length - 1;
          const presentation =
            scene.transitionType === "slide-bottom"
              ? slide({ direction: "from-bottom" })
              : scene.transitionType === "slide-right"
              ? slide({ direction: "from-right" })
              : fade();

          return (
            <React.Fragment key={scene.id}>
              <TransitionSeries.Sequence durationInFrames={scene.durationFrames}>
                {renderSceneById(scene.id)}
              </TransitionSeries.Sequence>

              {!isLast ? (
                <TransitionSeries.Transition
                  presentation={presentation}
                  timing={linearTiming({ durationInFrames: t })}
                />
              ) : null}
            </React.Fragment>
          );
        })}
      </TransitionSeries>

      {/* Subtle corner watermark for the whole video, within safe margins */}
      {HAS_LOGO ? (
        <div
          style={{
            position: "absolute",
            top: isWide ? 42 : 168,
            right: isWide ? 48 : 44,
            zIndex: 50,
            pointerEvents: "none",
          }}
        >
          <AppLogo
            size={watermarkSize}
            opacity={PROMO_CONFIG.logo.watermarkOpacity}
          />
        </div>
      ) : null}
    </AbsoluteFill>
  );
};
