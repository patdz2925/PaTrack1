# PaTrack

Offline-first native iPhone budget tracker built with SwiftUI, SwiftData, Swift Charts, and App Intents (iOS 18.0+, Swift 5, Philippine Peso `₱` using `Decimal`).

## Launch Arguments (UI Preview & Testing)

The app supports two optional launch arguments for automated screenshot capture and local testing. They are ignored during normal app launches from the Home Screen:

- `-screen <name>` — Opens the app directly on the specified screen.
- `-loadSampleData` — Populates sample accounts, transactions, Utang, and installments on launch **only if the SwiftData store is empty**. (Normal launches create empty `Cash` and `GCash` starter accounts instead.)

### Supported Screen Names

#### Implemented so far (captured by `screenshots.yml`)
- `home` — Home screen with hero balance card, quick actions, recent transactions, and floating tab bar
- `add-transaction` — Add/Edit Transaction sheet with custom `Decimal` number pad, category chips, account picker, date, and note
- `transactions` — Full Transactions list grouped by day with search, kind/account filters, tap to edit, and swipe to delete
- `accounts` — Accounts screen with live balances, add/rename/archive/delete management, and Cash/GCash protection
- `utang` — Utang & Installments screen (Utang tab with I owe / Owed to me / Overdue summary cards, All / I owe / Owed to me filter, progress bars, detail screen, and repayment logging linked to transactions)
- `installments` — Utang & Installments screen (Installments tab with progress bars, overdue highlights, Mark as paid confirm sheet, and Undo last payment)
- `more` — More screen with offline Backup & Export (`Export CSV` for transactions & accounts, `Export JSON` full backup via iOS Share Sheet, and last export timestamp)

#### Planned for upcoming phases (accepted by `-screen`, added to `screenshots.yml` as built)
- `analytics`

## Backup & Export (Offline)

From the **More** tab:
- **Export CSV** creates two RFC 4180-escaped UTF-8 files in the temporary directory (`PaTrack-transactions-YYYY-MM-DD.csv` and `PaTrack-accounts-YYYY-MM-DD.csv`) with plain `Decimal` amounts (no peso symbol) and ISO 8601 dates, then opens the iOS Share Sheet.
- **Export JSON** creates `PaTrack-backup-YYYY-MM-DD.json` containing a schema `version`, `exportedAt` timestamp, accounts, transactions, debts with repayments, and installments with all `Decimal` values serialized as strings to avoid precision loss.

## GitHub Actions Screenshot Previews

The workflow in [`.github/workflows/screenshots.yml`](.github/workflows/screenshots.yml) runs on every `push` and via manual **Actions -> Screenshot Previews -> Run workflow**:

1. Generates the Xcode project with XcodeGen from `project.yml`.
2. Selects and boots the newest available iPhone simulator on `macos-latest`.
3. Builds the app for `-sdk iphonesimulator` and installs it on the booted simulator.
4. Launches each implemented screen with `-screen <name> -loadSampleData`, waits 4 seconds, captures `<name>.png`, and terminates the app.
5. Uploads all captured PNGs as a single artifact named **`screenshots`**.
