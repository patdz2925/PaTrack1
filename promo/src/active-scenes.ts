import { PROMO_CONFIG } from "./config";
import { AVAILABLE_CLIPS, AVAILABLE_SCREENS } from "./generated-assets";

export type SceneId =
  | "hook"
  | "home"
  | "quickAdd"
  | "utangInstallments"
  | "insights"
  | "private"
  | "cta";

export interface ActiveSceneEntry {
  id: SceneId;
  durationFrames: number;
  transitionType: "slide-bottom" | "fade" | "slide-right";
}

const ALL_SCENES: Array<ActiveSceneEntry & { isAvailable: () => boolean }> = [
  {
    id: "hook",
    durationFrames: PROMO_CONFIG.scenes.hook.durationFrames,
    transitionType: "slide-bottom",
    isAvailable: () => true,
  },
  {
    id: "home",
    durationFrames: PROMO_CONFIG.scenes.home.durationFrames,
    transitionType: "fade",
    isAvailable: () =>
      Boolean(AVAILABLE_SCREENS["home.png"] || AVAILABLE_CLIPS["wallet-open.mp4"]),
  },
  {
    id: "quickAdd",
    durationFrames: PROMO_CONFIG.scenes.quickAdd.durationFrames,
    transitionType: "slide-right",
    isAvailable: () =>
      Boolean(
        AVAILABLE_SCREENS["add-transaction.png"] || AVAILABLE_CLIPS["quick-add.mp4"]
      ),
  },
  {
    id: "utangInstallments",
    durationFrames: PROMO_CONFIG.scenes.utangInstallments.durationFrames,
    transitionType: "fade",
    isAvailable: () =>
      Boolean(
        AVAILABLE_SCREENS["utang.png"] && AVAILABLE_SCREENS["installments.png"]
      ),
  },
  {
    id: "insights",
    durationFrames: PROMO_CONFIG.scenes.insights.durationFrames,
    transitionType: "slide-bottom",
    isAvailable: () => Boolean(AVAILABLE_SCREENS["progress.png"]),
  },
  {
    id: "private",
    durationFrames: PROMO_CONFIG.scenes.private.durationFrames,
    transitionType: "fade",
    isAvailable: () => true,
  },
  {
    id: "cta",
    durationFrames: PROMO_CONFIG.scenes.cta.durationFrames,
    transitionType: "fade",
    isAvailable: () => true,
  },
];

export const ACTIVE_SCENES: ActiveSceneEntry[] = ALL_SCENES.filter((s) =>
  s.isAvailable()
).map(({ id, durationFrames, transitionType }) => ({
  id,
  durationFrames,
  transitionType,
}));

const t = PROMO_CONFIG.video.transitionFrames;
const transitionCount = Math.max(0, ACTIVE_SCENES.length - 1);

export const ACTIVE_DURATION_FRAMES =
  ACTIVE_SCENES.reduce((sum, s) => sum + s.durationFrames, 0) -
  transitionCount * t;

export const ACTIVE_TRANSITION_STARTS: number[] = (() => {
  const starts: number[] = [];
  let cursor = 0;
  for (let i = 0; i < ACTIVE_SCENES.length - 1; i++) {
    cursor += ACTIVE_SCENES[i].durationFrames - t;
    starts.push(cursor);
  }
  return starts;
})();
