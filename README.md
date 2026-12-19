# VertexStock Auto

VertexStock Auto is a local-first stock register for automotive salvage yards and
workshops. It is an inventory and audit tool only: it has no cart, checkout
payment flow, or public marketplace.

## Run

With Flutter 3.24+ and Dart 3.5+ installed:

```sh
flutter create --platforms=android,ios --org com.vertexstock --project-name vertexstock_auto .
flutter pub get
flutter analyze
flutter test
flutter run
```

The create command supplies the generated Android Gradle and iOS Xcode project
scaffolding; the app source and database are platform-independent. Keep the
generated platform directories when upgrading Flutter.

## Source layout

```text
lib/
  core/localization/   Arabic, French, and English strings
  data/local/          SQLite schema and connection
  data/repositories/   Inventory queries and transactional stock movements
  models/              Part and immutable movement records
  services/            Photo capture/compression and backup import/export
  state/               Provider state
  ui/screens/          Dashboard, inventory, part form/details, backups
test/                  Model and persistence-map tests
```

## Features

- SQLite-backed inventory and movement history; no network dependency and no
  production seed/demo data.
- Search by name, OEM/VIN notes, make/model, and storage zone, plus status
  filtering.
- Add/edit parts, capture or select photos, and keep compressed copies in the
  app's private documents directory.
- Confirmed reserve, check-out, return/check-in, and audited location transfer
  actions.
- JSON and CSV backup export/import, including the movement audit trail.
- Dark UI with Arabic RTL, French, and English labels.

## iOS build readiness

After generating the iOS runner, add these descriptions to
`ios/Runner/Info.plist` (the image picker presents the system camera/photo
interfaces):

```xml
<key>NSCameraUsageDescription</key>
<string>Capture part photos for the local inventory record.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Select part photos for the local inventory record.</string>
<key>NSPhotoLibraryAddUsageDescription</key>
<string>Save inventory photos on this device.</string>
```

For Codemagic, select the Flutter workflow, set the working directory to this
project, run `flutter pub get`, and build the iOS app with
`flutter build ipa --release`. Configure signing using Codemagic's App Store
Connect integration or the team's Apple distribution certificate and
provisioning profile. iOS signing and final `.ipa` production require macOS
build infrastructure; no macOS-specific code is used by the Dart application.

## Data and backups

The SQLite database and photo copies live in the app-private documents/support
directories. Backups are explicit user-initiated files shared through the
system share sheet. Import replaces the current inventory and audit log as one
database transaction; keep a backup before importing another yard's data.

## GitHub Pages PWA

A separate static PWA is available in [`docs/`](./docs/), preserving the
Flutter app above. It uses IndexedDB, local photo compression, an offline
service worker, and JSON/CSV backups. Deploy it by selecting the `main` branch
and `/docs` in GitHub **Settings → Pages**. See [`docs/README.md`](./docs/README.md)
for iPhone Safari and Android installation steps. The dashboard, inventory,
part details, part form, stock movement, and backup tools each have their own
HTML page.
"# vertex-stock-auto" 
