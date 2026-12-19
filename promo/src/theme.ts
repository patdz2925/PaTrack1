import { loadFont } from "@remotion/google-fonts/Poppins";
import type React from "react";
import { PROMO_CONFIG } from "./config";

const { fontFamily } = loadFont("normal", {
  weights: ["600", "700", "800", "900"],
  subsets: ["latin"],
});

export const FONT_FAMILY = fontFamily;

export const glassPanelStyle = (
  extra: React.CSSProperties = {}
): React.CSSProperties => ({
  background: PROMO_CONFIG.colors.glassBg,
  border: `1.5px solid ${PROMO_CONFIG.colors.glassBorder}`,
  backdropFilter: "blur(24px)",
  WebkitBackdropFilter: "blur(24px)",
  boxShadow:
    "0 20px 50px rgba(0, 0, 0, 0.45), inset 0 1px 0 rgba(255, 255, 255, 0.25)",
  ...extra,
});

export const glowingBlueGlassStyle = (
  extra: React.CSSProperties = {}
): React.CSSProperties => ({
  background: "rgba(22, 34, 58, 0.65)",
  border: `1.5px solid ${PROMO_CONFIG.colors.glassBlueBorder}`,
  backdropFilter: "blur(24px)",
  WebkitBackdropFilter: "blur(24px)",
  boxShadow:
    "0 0 36px rgba(76, 155, 255, 0.28), 0 18px 44px rgba(0, 0, 0, 0.5), inset 0 1px 0 rgba(255, 255, 255, 0.3)",
  ...extra,
});
