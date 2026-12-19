# PaTrack

Offline-first native iPhone budget tracker built with SwiftUI, SwiftData, Swift Charts, and App Intents (iOS 18.0+, Swift 5, Philippine Peso `₱` using `Decimal`).

## Starter Accounts & Credit Line Support

Fresh installs seed four protected starter accounts (none of which can be deleted, and no card numbers, expiry dates, CVVs, or logins are stored):
- **Cash** (default wallet)
- **GCash** (wallet)
- **Maya Savings** (savings account; pairs with the **Interest** income category)
- **TikTok PayLater** (credit line with default `₱3,000.00` limit and optional monthly `dueDay`)

Existing installs automatically run a one-time launch check that adds **Maya Savings** and **TikTok PayLater** only if no account with those names exists, leaving existing accounts and transactions untouched.

Credit-line behavior:
- Expenses on a credit-line account reduce its balance below zero; on the **Accounts** screen it displays **Owed**, **Available** (`limit - owed`), a usage bar, an optional `"Due on the Nth"` label, **Edit credit line** (limit and due day), and **Pay bill** (opens Transfer with destination preset to PayLater and amount preset to the amount owed; credit-line accounts cannot be selected as the Transfer source).
- **Home** total balance excludes credit-line accounts and shows a separate **PayLater owed** card beneath the wallets with **Owed**, **Available**, **Due this month** (unpaid PayLater plans due this month plus monthly fees, overdue items in red), a **Pay all due** action, and an informational consistency notice if PayLater owed differs from active PayLater plans.
- **TikTok PayLater Installments & Calculator**: Toggle **"Paid with TikTok PayLater"** when adding or editing an installment to use the built-in `Decimal` flat-rate calculator (`Utilities/PayLaterInstallmentCalculator.swift`): enter the **Original price**, choose a term (**1 month**, **3 months**, or **Custom** 2–12 months), set the **Flat monthly rate** (default `6%`, editable) or enter an optional **Actual monthly amount from TikTok** override (which computes the effective flat monthly rate), and review a live breakdown table (*Original price*, *Monthly installment*, *Total amount paid*, *Total interest paid*, *Monthly interest amount*, *Flat/Effective monthly rate*, *Total markup*). When **"Record the purchase on PayLater now"** is on, only the **original price** (principal) is logged once on PayLater. Paying a computed plan (`monthlyPaymentTotal > 0`) splits each month's payment into a **principal transfer** to PayLater (with the final payment absorbing rounding so principals sum exactly to the original price) plus a separate **Bills** expense for the **interest** part (`"<item> interest"`), ignoring legacy `monthlyFee`; **Undo last payment** and linked-transaction deletion remove both transactions together. **Due this month**, installment cards (showing `"incl. interest ₱X"`), and **Reminders** display the full `monthlyPaymentTotal`. Existing plans with `monthlyPaymentTotal == 0` continue to work identically.
- **Overdue** totals count PayLater installments the same way as regular installments and exclude plan-covered balances from the generic credit-line overdue rule so nothing is double-counted.
- Recording an expense that would exceed the credit limit displays a red warning while still allowing the user to save.

## Launch Arguments (UI Preview & Testing)

The app supports optional launch arguments for automated screenshot capture and local testing. They are ignored during normal app launches from the Home Screen:

- `-screen <name>` — Opens the app directly on the specified screen.
- `-recapSlide <n>` — When paired with `-screen recap`, opens directly on recap slide `n` (`0` through `7`, default `0`).
- `-loadSampleData` — Populates sample accounts (`Cash`, `GCash`, `Maya Savings`, `TikTok PayLater`), transactions (across both the current and previous month so Recap comparisons populate), Utang, and installments (including three 6% PayLater calculator sample plans: `₱329.00` × 3 mo = `₱129.41/mo`, `₱385.20` × 3 mo = `₱151.51/mo`, and `₱329.00` × 1 mo = `₱348.74/mo`) on launch **only if the SwiftData store is empty**. (Normal launches seed the four starter accounts with `₱0.00` balance instead.)
- `-loadMinimalData` — Populates only 4 transactions in the current month (2 expenses in different categories, 1 income, 1 transfer) with no previous month, no Utang, and no installments **only if the SwiftData store is empty**. Used by `screenshots.yml` to verify PaTrack Recap works with minimal data (`recap-minimal-0.png`, `recap-minimal-1.png`).
- `-noAnimation` — Skips wallet hero open and swipe animations so automated screenshots capture the final settled state immediately.

### Supported Screen Names

#### Implemented so far (captured by `screenshots.yml`)
- `home` — Home screen with paged stitched black leather wallet carousel (`Total`, `Cash`, `GCash`, `Maya Savings` with peeking SwiftUI peso bills/cards & open/swipe animations), glass PayLater owed strip, glass quick actions, opaque glass recent transactions, dark glass floating tab bar, and Profile/Reminders/Help sheets
- `add-transaction` — Add/Edit Transaction sheet with custom `Decimal` number pad (capped at `₱9,999,999.99`), category chips (including `Interest` income), account picker, credit-limit warning, date, and note
- `transactions` — Full Transactions list grouped by day with search, kind/account filters, tap to edit, and swipe to delete
- `accounts` — Accounts screen with Wallets & Savings, Credit Lines (Owed/Available/usage bar, Edit credit line, Pay bill), collapsible Archived section, add/rename/archive/delete management, and starter-account protection
- `progress` *(also accepts `analytics`)* — Progress screen showing the monthly Analytics section (month selector, big Spent/Income total & toggle, interactive Swift Charts cumulative area chart with drag tooltip and compact `₱` y-axis, Spent/Income/Overdue stat cards, and Top 5 expense categories) above Utang & Installments
- `utang` — Progress screen scrolled to the Utang tab (tappable **Total I owe** card showing Utang + PayLater owed with breakdown sheet and upcoming due payments, **Owed to me** card, All / I owe / Owed to me filter, progress bars, detail screen, and repayment logging linked to transactions)
- `installments` — Progress screen scrolled to the Installments tab (progress bars, overdue highlights, Mark as paid confirm sheet, and Undo last payment)
- `more` — More screen with Recaps month picker, Local Due-Date Notifications settings, and offline Backup & Restore (`Export CSV`, `Export JSON`, `Import JSON backup` merge by ID, and last export timestamp)
- `recap` *(pairs with `-recapSlide 0`..`7`)* — Full-screen interactive **PaTrack Recap** story slides (`recap-0.png` through `recap-7.png`, plus `recap-minimal-0.png` and `recap-minimal-1.png` with `-loadMinimalData` in `screenshots.yml`)

## PaTrack Recap (Monthly Story & Share Card)

An interactive, story-style monthly money summary built in pure SwiftUI (`Utilities/RecapCalculator.swift`, `Utilities/RecapCopy.swift`, `Components/RecapMotionPrimitives.swift`, `Components/RecapShareCard.swift`, `Views/RecapStoryView.swift`, `Views/RecapPickerView.swift`):

- **Eligibility & current month**: Any month with at least **one non-transfer transaction** (expense or income) gets a recap — including the current unfinished month (labeled `"<Month> so far"`). Months are matched using `Calendar.current` half-open bounds `[startOfMonth, startOfNextMonth)`. Missing previous-month data simply hides the `"vs last month"` pill, income-only months skip spending slides and show a friendly `"Money In"` slide, and months without income skip the income slide.
- **8 slides** (skipping any slide with no data, always showing intro, a total slide, and the share slide): Intro (`Your <Month> in pesos`), Total Spent + month-over-month change, Top Category + sweeping donut + money personality title, Biggest Purchase, Busiest Day + calendar heat grid + weekday vs weekend split, Money In vs Money Out, Logging Streak, and the Final Share slide.
- **Motion & story controls**: Animated iOS 18 `MeshGradient` backgrounds per slide, `Decimal` odometer count-ups with overshoot bounce, staggered word-by-word captions + heavy slam words, `Canvas` + `TimelineView` particle bursts (capped at 64 particles, stopping after 2s), `PhaseAnimator` hero badges, circle-wipe transitions, segmented auto-advance progress bars (5.5s per slide), press-and-hold pause, left/right tap navigation, haptics, and full support for `accessibilityReduceMotion` and `-noAnimation`.
- **1080×1920 Share Card**: Rendered statically with `ImageRenderer` (solid fills and simple gradients only) and shared via the iOS Share Sheet (using built-in **Save Image** — no photo library permissions or `Info.plist` keys). Includes a live preview and **"Hide exact amounts"** toggle (default **ON**).
- **Entry points**: A dismissible `"Your <Month> recap is ready"` banner on **Home** during the last 3 days of the month and first 7 days of the next month (per-month dismissal stored in `AppStorage`), plus **More -> Recaps** to replay any month with data.

## Local Due-Date Notifications (Offline)

From **More -> Notifications** (`Utilities/NotificationScheduler.swift`, `Views/NotificationSettingsView.swift`), you can enable on-device local notifications using `UserNotifications` — no push capabilities, no entitlements, and no server required:

- **Permission on demand**: Permission is requested only when you turn notifications on (or tap **Send test notification**), never at app launch. If denied, the screen shows a shortcut to open iOS Settings for PaTrack.
- **Sources**: Unpaid installments (including TikTok PayLater plans using the full monthly payment), TikTok PayLater monthly bill summary on its due day, and Utang with due dates (distinct wording for `"Pay <person>"` vs `"<person> should pay you back"`).
- **Timing & privacy**: Toggleable **1 day before** and **On the due day** reminders at a chosen time (default `9:00 AM`), an optional daily **"Log your expenses"** check-in (default off, `8:00 PM`), **Hide amounts in notifications** (default **ON** so no peso figures appear on the lock screen), foreground banner display, and a **Send test notification** button (fires in 5 seconds).
- **Refresh window & sideloading note**: Reminders are scheduled locally for the next **45 days** (sorted soonest first, capped at 60 pending notifications under iOS's 64 limit) and rebuild automatically on launch, when returning to the app, and ~2 seconds after saving changes. Open PaTrack at least once every **2 to 3 weeks** so upcoming reminders stay refreshed — and note that when sideloading with a free Apple ID, the app itself must be renewed every **7 days**.

## Backup, Export & Restore (Offline)

From the **More** tab:
- **Export CSV** creates two RFC 4180-escaped UTF-8 files in the temporary directory (`PaTrack-transactions-YYYY-MM-DD.csv` and `PaTrack-accounts-YYYY-MM-DD.csv`, including `is_credit_line`, `credit_limit`, and `due_day`) with plain `Decimal` amounts (no peso symbol) and ISO 8601 dates, then opens the iOS Share Sheet.
- **Export JSON** creates `PaTrack-backup-YYYY-MM-DD.json` containing a schema `version`, `exportedAt` timestamp, accounts (including `isCreditLine`, `creditLimit`, and `dueDay`), transactions, debts with repayments, and installments (including `paidWithPayLater`, `payLaterAccountUUID`, `monthlyFee`, `flatMonthlyRate`, and `monthlyPaymentTotal`) with all `Decimal` values serialized as strings to avoid precision loss. Older backups without the new fields import cleanly with default `0` values.
- **Import JSON backup** opens the iOS file picker (`.fileImporter`), validates the backup file, asks for confirmation, and **merges** records by UUID (skipping duplicates and never deleting existing data), then displays a summary of imported and skipped records.

## Theme (Minimal Monochrome)

All UI colors come from a single source of truth in [`Utilities/AppTheme.swift`](Utilities/AppTheme.swift) (plus [`Utilities/RecapTheme.swift`](Utilities/RecapTheme.swift) for the dark Recap story and share card) — no raw color literals appear in `Views/`, `Components/`, `Utilities/`, or `Intents/`:

| Token | Value | Usage |
|---|---|---|
| `AppTheme.background` | `#F2F2F4` | Screen canvas (with faint cool-white gradient and `< 8%` blue top glow) |
| `AppTheme.cardBackground` | `#FFFFFF` | White & frosted white cards with `AppTheme.hairline` borders |
| `AppTheme.ink` / `textPrimary` | `#1C1C1E` | Primary text, expense amounts (`-₱…`), monochrome icons, primary buttons |
| `AppTheme.black` | `#0E0E0E` | Floating dark tab bar, Recap dark canvas |
| `AppTheme.textSecondary` | `#636366` | Accessible secondary text (`≥ 5.2:1` contrast) and transfer amounts |
| `AppTheme.textTertiary` | `#8E8E93` | Muted hints, secondary chart labels, leather wallet stitching |
| `AppTheme.hairline` | `#E5E5EA` | Card/chip borders, neutral circular icon backgrounds, Paid/Settled chips |
| `AppTheme.accent` | `#4C9BFF` | Minimal blue accent (logo dot): selected states, primary links, chart line + faint fill, progress bars, top category bar, income amounts (`+₱…`) |
| `AppTheme.danger` | `#DC2626` | Destructive actions, Overdue outlines/text, and over-credit-limit warnings only |

## Visual Design: Leather Wallets & Glassmorphism

- **Stitched Leather Wallet Hero Carousel** (`Components/WalletCardView.swift`, `Components/WalletCarouselView.swift`): Drawn entirely with SwiftUI shapes and gradients (zero embedded images, zero portraits, zero brand logos). Black stitched leather pocket with gray stitching, light blue-gray `1000` peso-style bills for Cash, and monochrome gray/white cards for e-wallets and savings. Plays a staggered open animation and `Decimal` count-up on launch, replays a shorter animation on swipe, and respects `accessibilityReduceMotion` and `-noAnimation`.
- **Glassmorphism System** (`Components/GlassStyle.swift`): Neutral `GlassBackground` (soft gray `#F2F2F4` with faint cool-white gradient and a single `< 8%` blue top glow) so scrolling stays smooth; reusable `glassCard()` modifier (using `.glassEffect` on iOS 26+ behind `#if compiler(>=6.2)` and `#available(iOS 26.0, *)`, with `.ultraThinMaterial` and hairline `#E5E5EA` border fallback on iOS 18–25); dark floating pill tab bar with white selected badge; higher-opacity (`70%` white) frosted cards on transaction rows, Utang, and Installment cards; and clean solid white surfaces for text-heavy notes and keypad amount displays.

## App Icon & Polish

- **App Icon**: Bold geometric **Rising Trail** icon (white curved ascending path with `#4C9BFF` dot on near-black `#0E0E0E`) in `App/Assets.xcassets/AppIcon.appiconset` covering all required iPhone sizes (`20@2x` through `1024×1024`).
- **Home Top Bar**: Avatar opens **Profile & Settings** (editable display name in `AppStorage`), Bell opens **Reminders** (overdue installments, overdue Utang, overdue/upcoming PayLater bills, and installments due within 7 days — badge hides automatically when empty), and Support opens **Help & Tips**.
- **Safety & Accessibility**: Keypad caps amounts at `₱9,999,999.99`, Save buttons disable while saving to prevent double entries, failed saves surface user-facing alerts, and Dynamic Type scales large figures cleanly with accessibility labels on interactive buttons.

## Control Center Quick-Add (Shortcuts)

PaTrack includes a built-in **Add Expense** App Intent (`Intents/AddExpenseIntent.swift`) and App Shortcut (`Intents/PaTrackShortcuts.swift`) inside the main app target — no extensions or App Groups required. It prompts for **Category** and **Amount** (defaulting **Account** to `Cash`, with optional `GCash`, `Maya Savings`, and `TikTok PayLater`) and saves directly into SwiftData without opening the app.

> **Important:** After each install or reinstall on your iPhone, **open PaTrack at least once** so iOS registers its App Intents and the action appears in the Shortcuts app.

### Adding it to iOS 18 Control Center
1. Open the **Shortcuts** app -> tap **+** -> search for **PaTrack** -> add **Add Expense** -> leave **Category** and **Amount** set to *Ask Each Time* (or pick defaults) -> name the shortcut **Add Expense** and tap **Done**.
2. Swipe down from the top-right corner of your iPhone to open **Control Center**.
3. Tap **+** in the top-left corner -> tap **Add a Control** at the bottom.
4. Search for **Shortcuts** -> choose **Run Shortcut** -> tap **Choose** and select your **Add Expense** shortcut.
5. Tap anywhere outside the controls to finish. Tapping the control now logs an expense straight into PaTrack and updates your Home balance automatically.

## GitHub Actions Screenshot Previews

The workflow in [`.github/workflows/screenshots.yml`](.github/workflows/screenshots.yml) runs on every `push` and via manual **Actions -> Screenshot Previews -> Run workflow**:

1. Generates the Xcode project with XcodeGen from `project.yml`.
2. Selects and boots the newest available iPhone simulator on `macos-latest`.
3. Builds the app for `-sdk iphonesimulator` and installs it on the booted simulator.
4. Launches each implemented screen with `-screen <name> -loadSampleData -noAnimation`, waits 4 seconds, captures `<name>.png`, and terminates the app.
5. Uploads all captured PNGs as a single artifact named **`screenshots`**.
