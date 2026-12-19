export interface BlurRegion {
  /** Left coordinate in the screenshot's own pixels (e.g. 1170x2532). */
  x: number;
  /** Top coordinate in the screenshot's own pixels (e.g. 1170x2532). */
  y: number;
  /** Width in the screenshot's own pixels. */
  width: number;
  /** Height in the screenshot's own pixels. */
  height: number;
  /** Optional corner radius in screenshot pixels (default 18). */
  radius?: number;
}

export interface ClipConfig {
  /** Path relative to public/ */
  path: string;
  /** Trim start in frames (at 30fps, 30 = 1 second). */
  startFromFrames: number;
  /** Optional trim end in frames (undefined = play to end of scene). */
  endAtFrames?: number;
}

export const PROMO_CONFIG = {
  video: {
    fps: 30,
    /** Overlap between active scenes in frames. */
    transitionFrames: 10,
    vertical: {
      id: "PromoVertical",
      width: 1080,
      height: 1920,
    },
    wide: {
      id: "PromoWide",
      width: 1920,
      height: 1080,
    },
  },

  logo: {
    /** 1024x1024 square app icon in public/logo/logo.png */
    path: "logo/logo.png",
    /** iOS rounded-square corner radius ratio (22.5% of size). */
    cornerRadiusRatio: 0.225,
    /** Subtle corner watermark opacity. */
    watermarkOpacity: 0.7,
  },

  colors: {
    background: "#0E0E0E",
    backgroundElevated: "#16181D",
    white: "#FFFFFF",
    accentBlue: "#4C9BFF",
    accentMint: "#34D399",
    accentPurple: "#8B5CF6",
    accentPeach: "#FB923C",
    cardLight: "#F2F2F4",
    textMuted: "rgba(255, 255, 255, 0.72)",
    glassBg: "rgba(255, 255, 255, 0.08)",
    glassBorder: "rgba(255, 255, 255, 0.22)",
    glassBlueBorder: "rgba(76, 155, 255, 0.48)",
  },

  audio: {
    /** Drop your royalty-free MP3 here; skipped cleanly if missing. */
    path: "audio/music.mp3",
    /** Target music volume (0.0 to 1.0). */
    volume: 0.6,
    /** Fade-in duration in seconds at the start of the video. */
    fadeInSec: 0.5,
    /** Fade-out duration in seconds at the end of the video. */
    fadeOutSec: 1.5,
    /** Optional sound effects in public/audio/ (skipped if missing). */
    sfx: {
      whooshPath: "audio/whoosh.mp3",
      whooshVolume: 0.35,
      popPath: "audio/pop.mp3",
      popVolume: 0.3,
    },
  },

  screens: {
    home: "screens/home.png",
    addTransaction: "screens/add-transaction.png",
    transactions: "screens/transactions.png",
    accounts: "screens/accounts.png",
    progress: "screens/progress.png",
    utang: "screens/utang.png",
    installments: "screens/installments.png",
    more: "screens/more.png",
  },

  clips: {
    walletOpen: {
      path: "clips/wallet-open.mp4",
      startFromFrames: 0,
      endAtFrames: 130,
    } as ClipConfig,
    quickAdd: {
      path: "clips/quick-add.mp4",
      startFromFrames: 0,
      endAtFrames: 130,
    } as ClipConfig,
  },

  /**
   * Privacy blur boxes per screen, specified in the screenshot's own pixel coordinates
   * (e.g. 1170x2532 for a standard iPhone PNG screenshot).
   * Leave a screen's array empty [] to show it unblurred.
   */
  blurRegions: {
    home: [
      // Wallet top-right balance
      { x: 880, y: 590, width: 185, height: 70, radius: 16 },
      // Wallet big Total Balance
      { x: 115, y: 890, width: 315, height: 100, radius: 20 },
      // PayLater Available amount
      { x: 395, y: 1295, width: 200, height: 56, radius: 14 },
      // PayLater Owed amount
      { x: 850, y: 1255, width: 235, height: 80, radius: 18 },
      // Total I owe breakdown & total
      { x: 350, y: 1585, width: 735, height: 75, radius: 16 },
      // Recent transaction #1 name & amount
      { x: 255, y: 2190, width: 210, height: 56, radius: 14 },
      { x: 860, y: 2190, width: 225, height: 60, radius: 14 },
      // Recent transaction #2 name & amount
      { x: 255, y: 2440, width: 315, height: 70, radius: 14 },
      { x: 850, y: 2440, width: 235, height: 70, radius: 14 },
    ] as BlurRegion[],
    addTransaction: [] as BlurRegion[],
    transactions: [] as BlurRegion[],
    accounts: [] as BlurRegion[],
    progress: [] as BlurRegion[],
    utang: [] as BlurRegion[],
    installments: [] as BlurRegion[],
    more: [] as BlurRegion[],
  },

  scenes: {
    hook: {
      durationFrames: 100, // ~0-3s
      headlineTop: "Where did my",
      headlineAccent: "allowance go?",
      subBadge: "Every single week.",
      currencySymbol: "₱",
    },
    home: {
      durationFrames: 130, // ~3-7s
      headline: "See all your money",
      headlineAccent: "in one place",
      chips: ["Cash", "GCash", "Maya"],
    },
    quickAdd: {
      durationFrames: 130, // ~7-11s
      headline: "Log an expense",
      headlineAccent: "in 3 taps",
      controlCenterLabel: "Add expense from Control Center",
      controlCenterSub: "Quick Action · Instant Save",
    },
    utangInstallments: {
      durationFrames: 130, // ~11-15s
      headline: "Track utang and",
      headlineAccent: "monthly dues",
      leftLabel: "Utang",
      rightLabel: "Installments",
    },
    insights: {
      durationFrames: 130, // ~15-19s
      headline: "Know where",
      headlineAccent: "it goes",
      chartLabel: "Monthly Spending Trend",
      chartHighlight: "Live Insights",
    },
    private: {
      durationFrames: 100, // ~19-22s
      lines: ["No account.", "No cloud.", "Stays on your phone."],
      badge: "100% Offline · On-Device",
    },
    cta: {
      durationFrames: 90, // ~22-25s
      appName: "PaTrack",
      iconLetter: "P",
      tagline: "Your pocket, tracked.",
      /** Easy-to-edit call-to-action line */
      ctaPlaceholder: "Available for iPhone · Link in bio",
    },
  },
} as const;
