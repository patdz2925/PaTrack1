import React from "react";
import { Composition } from "remotion";
import { ACTIVE_DURATION_FRAMES } from "./active-scenes";
import { PROMO_CONFIG } from "./config";
import { PaTrackPromo } from "./PaTrackPromo";

export const RemotionRoot: React.FC = () => {
  const { vertical, wide, fps } = PROMO_CONFIG.video;

  return (
    <>
      <Composition
        id={vertical.id}
        component={PaTrackPromo}
        durationInFrames={ACTIVE_DURATION_FRAMES}
        fps={fps}
        width={vertical.width}
        height={vertical.height}
      />
      <Composition
        id={wide.id}
        component={PaTrackPromo}
        durationInFrames={ACTIVE_DURATION_FRAMES}
        fps={fps}
        width={wide.width}
        height={wide.height}
      />
    </>
  );
};
