# PaTrack

Offline-first native iPhone budget tracker built with SwiftUI, SwiftData, Swift Charts, and App Intents (iOS 18.0+, Swift 5, Philippine Peso `₱` using `Decimal`).

## Launch Arguments (UI Preview & Testing)

The app supports two optional launch arguments for automated screenshot capture and local testing. They are ignored during normal app launches from the Home Screen:

- `-screen <name>` — Opens the app directly on the specified screen.
- `-loadSampleData` — Populates sample accounts, transactions, Utang, and installments on launch **only if the SwiftData store is empty**. (Normal launches create empty `Cash` and `GCash` starter accounts instead.)

### Supported Screen Names

#### Implemented so far (captured by `screenshots.yml`)
- `home` — Phase 1 summary/home verification screen (replaced by the styled Home screen in Phase 2)

#### Planned for upcoming phases (accepted by `-screen`, added to `screenshots.yml` as built)
- `add-transaction`
- `transactions`
- `analytics`
- `utang`
- `installments`
- `more`

## GitHub Actions Screenshot Previews

The workflow in [`.github/workflows/screenshots.yml`](.github/workflows/screenshots.yml) runs on every `push` and via manual **Actions -> Screenshot Previews -> Run workflow**:

1. Generates the Xcode project with XcodeGen from `project.yml`.
2. Selects and boots the newest available iPhone simulator on `macos-latest`.
3. Builds the app for `-sdk iphonesimulator` and installs it on the booted simulator.
4. Launches each implemented screen with `-screen <name> -loadSampleData`, waits 4 seconds, captures `<name>.png`, and terminates the app.
5. Uploads all captured PNGs as a single artifact named **`screenshots`**.
