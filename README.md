# AGH Manager

A cross-platform Flutter client (iOS/iPadOS + Android) that monitors and fully
administers a remote **AdGuard Home 0.107.x** server over its `/control` HTTP
API. It targets feature parity with the AdGuard Home web UI, with saved server
profiles, HTTP Basic auth, an in-app health center and charts.

The app is built and installed **without a Mac and without a paid Apple
Developer account**:

- **Android**: a release APK signed with your own keystore, installed directly.
- **iOS/iPadOS**: an unsigned IPA produced by GitHub Actions, re-signed with a
  free personal Apple ID using Flarestore on Windows.

---

## Hard constraints (read this first)

| Constraint | Detail |
|---|---|
| Unsigned IPA | An unsigned IPA **cannot be installed on stock iOS**. It must be re-signed (Flarestore does this with your Apple ID). |
| Free Apple ID | ~7-day provisioning expiry, max 3 sideloaded apps, needs Developer Mode on iOS 16+, and **no** APNs push, Network Extension, App Groups or HealthKit. |
| Alerts | Health alerts are **in-app only**. Push notifications require a paid account. |
| macOS CI minutes | A private repo gets ~2,000 Actions minutes/month, but macOS is billed at 10x → roughly 200 macOS minutes/month (~15–25 IPA builds). The iOS workflow therefore runs only on tags and manual dispatch. |
| Local builds | This Linux dev machine has no Flutter/Dart/Java toolchain installed. Android builds need Flutter + Android SDK + JDK 17; iOS builds are impossible locally (no Xcode). |

## Architecture

```
lib/
  main.dart                 bootstrap: SharedPreferences + secure storage + ProviderScope
  app/                      router.dart, shell.dart (bottom nav / iPad rail), theme.dart,
                            providers.dart (dio + active connection), server_providers.dart,
                            more_screen.dart
  core/                     errors.dart (AppError), result.dart, http_client.dart (dio factory,
                            auth + redacted logging + TLS override), secure_store.dart,
                            settings.dart, formatters.dart, breakpoints.dart, app_info.dart
  data/
    models/                 hand-written immutable DTOs per API group + json_utils.dart
    api/                    one client per OpenAPI tag + api_base.dart + adguard_api.dart
    repositories/           profile_repository.dart (profiles + credential storage + test)
  features/                 profiles, dashboard, querylog, filtering, clients, rewrites,
                            security, dhcp, tls, dns, health, settings
  widgets/                  shared AsyncView/empty/error states, form fields, dialogs
```

Data flow: `createDio(profile)` → `AdGuardApi` → `serverData(...)` Riverpod providers →
screens. Credentials live only in `flutter_secure_storage`; the dio logger redacts the
`Authorization` header and never prints it.

## Running a local AdGuard Home for development

```bash
docker compose up -d
```

This starts a disposable `adguard/adguardhome:v0.107.79` (compose project `agh-test`)
with the admin UI/API on `http://localhost:3300` and DNS on port 5354, plus a one-shot
`init` container that posts `/control/install/configure` so the first-run wizard is
skipped. Credentials: `admin` / `testpass123`. Data lives in named Docker volumes;
`docker compose down -v` wipes it. It never touches a real AdGuard Home on the host.

Add a profile with address `http://10.0.2.2:3300` from an Android emulator, or
`http://<your-lan-ip>:3300` from a device.

Integration tests run the real API layer against it (skipped unless `AGH_TEST_URL` is
set; they write settings, so never point them at production):

```bash
AGH_TEST_URL=http://localhost:3300 flutter test test/integration
```

## Working on the app

```bash
flutter pub get
flutter analyze
flutter test
```

No local Flutter install? Use the Docker image:

```bash
docker run --rm -v "$PWD":/app -w /app ghcr.io/cirruslabs/flutter:3.44.0 \
  bash -c 'flutter pub get && flutter analyze && flutter test'
```

`android/` and `ios/` are committed. They were created with `flutter create` and then
patched by `scripts/prepare_platform.py` (idempotent; re-run it if a Flutter upgrade
regenerates platform files), which applies the AGH Manager customisations:

- Android: `INTERNET` permission, `android:label="AGH Manager"`, a scoped
  `network_security_config.xml`, adaptive launcher icon, `minSdk = 26`,
  `applicationId = dev.jugal.aghmanager`.
- iOS: `CFBundleDisplayName`/`CFBundleName` = `AGH Manager`, deployment target 15.0,
  iPad orientations for split view, no `UIRequiresFullScreen`, and an
  `NSLocalNetworkUsageDescription` for the iOS 14+ local network prompt.

## CI/CD

| Workflow | Trigger | Output |
|---|---|---|
| `ci.yml` | push to `main`, PRs, manual, called by releases | `dart format` check, `flutter analyze`, `flutter test`, plus live-server integration tests against `docker-compose.yml` |
| `android.yml` | push to `main`, manual, called by releases | universal APK plus split-per-abi APKs (signed when secrets exist) |
| `ios-unsigned.yml` | manual, called by releases | `AGHManager-<version>-unsigned.ipa` artifact |
| `release.yml` | `v*` tags | waits for CI, builds each platform once, then publishes a GitHub Release |

### Android signing secrets (required for tag releases)

Generate a keystore once, keep a backup of the `.jks` file and the passwords, and
store the keystore base64-encoded. Android treats the signing certificate as the
app identity: a later APK can update an installed copy only when it is signed with
the same key.

```bash
keytool -genkeypair -v -keystore agh-release.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias agh -storetype JKS
base64 -w0 agh-release.jks   # value for ANDROID_KEYSTORE_B64
```

Repository secrets (Settings → Secrets and variables → Actions):

- `ANDROID_KEYSTORE_B64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS` (use `agh` if you ran the command above)
- `ANDROID_KEY_PASSWORD`

Tag releases fail if any of those secrets is missing. Pushes to `main` still build a
debug-signed APK when the secrets are absent, and the workflow prints a warning.

`android/app/build.gradle.kts` reads the keystore from `AGH_KEYSTORE_PATH`,
`AGH_KEYSTORE_PASSWORD`, `AGH_KEY_ALIAS` and `AGH_KEY_PASSWORD` (the workflows export them
from the secrets). If any of those variables is set, all four must be set and the
keystore file must exist. Local `flutter build apk --release` falls back to debug
signing only when none of them are set.

Previous GitHub Actions APKs were debug-signed because the secrets were unset.
Each hosted runner creates its own debug keystore, so those APKs are not updates of
each other. The private debug keys from those runners cannot be recovered from an
APK. Uninstall the debug-signed app, then install an APK signed with the keystore
above. Uninstalling clears profiles and passwords stored on the device.

## Sideload runbook

**iOS/iPadOS**

1. Actions → *iOS unsigned IPA* → *Run workflow* (or push a `v*` tag).
2. Download `AGHManager-<version>-unsigned-ipa`.
3. On Windows, open Flarestore, connect the iPhone/iPad, import the IPA, sign in with
   your personal Apple ID, and install. Flarestore is the installer used for this app.
4. First install: on the device, Settings → General → VPN & Device Management → trust the
   developer profile, then enable Settings → Privacy & Security → Developer Mode and reboot.
5. Re-sign roughly every 7 days by repeating step 3. Keep fewer than 3 sideloaded apps.

**Android**

Download `AGHManager-<version>-apk` from the release and install the universal APK, or
pick the split APK that matches the phone (`arm64-v8a` on most current devices). Allow
"install unknown apps" for your browser/file manager. No expiry.

## API notes (AdGuard Home 0.107)

- Everything is prefixed with `/control`. HTTP Basic auth is required on every request.
- **404 means "endpoint missing on this server"** and **501 means "feature not available
  on this platform"** (for example DHCP on Windows). Both are surfaced as an
  "unsupported" state and the related controls are disabled instead of failing hard.
- `/querylog` accepts either `older_than` or `offset`; this app uses `older_than` for both
  the live tail and "load older entries", and de-duplicates by
  `time|client|question|status|reason`. `reason` is a repeated query parameter and is
  mutually exclusive with the deprecated `response_status`.
- `FilteringReason` values are case-sensitive and unusual
  (`FilteredBlackList`, `RewriteEtcHosts`, …) — they are used verbatim.
- `/stats?recent` must be a multiple of one hour and no larger than
  `statistics.interval`; the dashboard look-back selector offers 1/6/12/24/168 hours.
- `cache_enabled: true` requires `cache_size > 0`; the DNS form blocks an invalid save.
- `/filtering/refresh` is intentionally rate limited; the app reports "no lists needed an
  update" and maps HTTP 429 to a friendly message.
- `protection_disabled_until` is a nullable RFC3339 timestamp on `/dns_info`;
  `/protection` takes `enabled` plus an optional `duration` in milliseconds.
- Deprecated endpoints are avoided in favour of `/querylog/config`,
  `/stats/config`, `/blocked_services/all|get|update`, `/clients/search`,
  `/safesearch/settings` and `/rewrite/update`.
- `/apple/{doh,dot}.mobileconfig` returns HTTP 500 when `tls.server_name` is unset and no
  `host` query parameter is supplied; the TLS screen therefore requires a host.
- AdGuard Home 0.107 has no password-change API (`PUT /profile/update` returns 200 but
  ignores `old_password`/`new_password`), so the app does not offer one. Change the
  password in `AdGuardHome.yaml`. Parental control has no sensitivity setting any more.
- AdGuard Home returns 415 for a bodyless POST that claims `Content-Type:
  application/json`, so the client only sends that header with a JSON body.
- Custom rules take effect asynchronously: a `check_host` right after `set_rules` can
  still show the old verdict for a moment.

## Implementation notes / deviations from the plan

- **No `freezed`/`json_serializable` code generation.** Models are hand-written immutable classes with explicit `fromJson`/`toJson` and defensive coercion
  helpers in `lib/data/models/json_utils.dart`. Migrating to `freezed` later is mechanical.
- **Tests use a hand-rolled dio `HttpClientAdapter` stub** (`test/support/stub_adapter.dart`)
  instead of `http_mock_adapter`, which keeps the dependency list short while testing the
  same behaviour (auth header, status mapping, parsing, pagination params).
- **Riverpod 3 with the legacy `StateNotifier` API** (`package:flutter_riverpod/legacy.dart`).
  Automatic provider retry is disabled in `main.dart` so auth and network errors show
  immediately.
- **Verification status**: `flutter analyze` is clean and `flutter test` passes on Flutter
  3.44, and `test/integration` passes against AdGuard Home v0.107.79.

## Android cleartext HTTP

LAN AdGuard Home admin UIs are usually plain HTTP, and Android blocks cleartext by default
on API 28+. `scripts/prepare_platform.py` writes a `network_security_config.xml` with
`cleartextTrafficPermitted="true"` and references it from the manifest instead of setting
`usesCleartextTraffic`. All traffic goes to the single server the user configures; a
stricter per-host config is possible later if you pin your server's hostname. iOS needs no
ATS exception because Flutter's `dart:io` HTTP stack bypasses App Transport Security.

## Open items

- Create the Android signing secrets (above) before the next tag release.
- Optional: mDNS server discovery on the LAN (adds an iOS local-network permission prompt).
- Optional: iPad split-view multitasking beyond the current `NavigationRail` two-pane
  layout.
- Optional future paid Apple Developer account: enables APNs push (real alerts) and removes
  the weekly re-sign. The alert derivation in `lib/features/health/` is deliberately
  decoupled from delivery so it can be reused.
