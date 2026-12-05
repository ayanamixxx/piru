# Journal Graph: build and testing

## Verified build routes

The checked-in Android README documents a **macOS/Xcode** build: `android/tools/setup.sh`, `pipeline/fetch-db.sh`, `android/tools/build-app.sh`, then `android/tools/package-apk.sh`. Staging copies shared Swift, applies path-sensitive patches, and adds Android stand-ins and Kotlin/Compose bridges. The build uses Skip Fuse, Swift Android SDK, Android SDK/NDK and JDK 21; see `android/README.md` and `android/AGENTS.md` for exact paths, versions and patch rules. The two-phase build generates the bridge against real SwiftUI; packaging alone does not restage. The bundled database is not tracked and `pipeline/fetch-db.sh` verifies it against the committed manifest.

On Arch, `python3 android/tools/stage.py --check` is a useful local patch-context check; ordinary source inspection and suitable Python checks are also possible. A complete native Linux Android build is **not established by this repository**: the documented bridge generation requires macOS and Xcode. Do not assume a Linux Gradle invocation builds the shared Swift/bridge. A remote Mac or the existing Actions workflow is the documented route.

`.github/workflows/android-apk.yml` is manually triggered (`workflow_dispatch`) on `macos-latest`, with a 300-minute timeout; it installs the toolchain and Skip CLI, builds an ARM64 release APK and uploads artifacts, signed with a throwaway key. This is feasible where Actions and macOS runner capacity are available, but runner availability, quotas and cost depend on the fork/account and were not checked. The test-signed APK cannot update an installation signed by the release key. Workflow changes or release signing are unnecessary for this phase.

`.github/workflows/ci.yml` runs Python/data checks on Ubuntu and Swift formatting/lint plus iOS simulator build/tests on macOS, with a fetched DB. `CLAUDE.md` and `CONTRIBUTING.md` document pinned lint versions and prefer Xcode MCP when available; `pipeline/run-tests.sh` is the documented bounded fallback for wedged local test hosts. Simulator availability and Xcode version must match the runner. Android CI APK construction is not itself an Android UI test.

## Verification after implementation

- Run `python3 android/tools/stage.py --check` whenever shared/app Swift changes; fix affected patch contexts. Run pinned formatting/lint and appropriate iOS build/tests; fetch the matching DB first.
- Target `PiruTests/JournalModelTests.swift`, `JournalGroupingMigrationTests.swift`, `InteractionCheckerTests.swift`, `InteractionRelevanceGatingTests.swift`, `InteractionOverlapTests.swift`, `TrayInteractionCheckTests.swift`, `TimelineCurveModelTests.swift`, `TimelineScrubSampleTests.swift`, and timeline window tests as relevant. Add behavioral coverage for mode persistence, unfiltered warning inputs, severity and refresh after add/edit/delete/time; avoid testing the new UI by duplicating its implementation.
- Build the Android APK on macOS and exercise a phone/emulator: switching and reopening each mode, scroll/jump, empty log, filter and legend toggles, warning collapse/detail link, long histories, repeated and missing-data doses, add/edit/delete, elapsed time and foreground return. Verify drag, double-tap and hold inspection as implemented in the Android gesture patch; verify pinch, pan and scrub on iOS. Check portrait, narrow widths, larger text, screen reader and dark theme.
- If overlays are pursued, test absolute-time clipping and pan/zoom alignment independently, compare the existing overlap helper with its own known inputs, and verify persistent/missing-data warnings stay visible even without shading. Test visual labels against the risk of treating a plotted endpoint as a safe time.

No builds or tests were run for this documentation-only audit. The proposed integration and on-device behavior remain unverified.

## Opt-in Piru Dev APK (Phase 2)

The downloaded baseline from run `47512224834` has package `glass.kagerou.piru`, label `Piru`, version name `1.16`, version code `89`, and only `arm64-v8a` native libraries. Its signed APK contains v2 and v3 signing blocks; its v2 certificate has subject `CN=Piru CI` and SHA-256 fingerprint `42:58:8F:26:CF:95:09:4F:CC:A6:23:F4:A6:17:20:01:81:15:E9:52:D7:9C:47:2E:4E:49:78:9B:B1:5F:C5:59`. The unsigned artifact has no APK signing block. These observations inspect the artifact; cryptographic signature verification with `apksigner` was unavailable on the Arch host. The workflow describes a newly generated throwaway key per run, so its signed APK cannot provide stable updates.

The workflow now has a `development` dispatch input, default `false`. When true, `PIRU_DEV=1` sets the release application ID suffix `.dev` and launcher name `Piru Dev`. The Gradle namespace and Skip bridge stay `piru.module`; they are code identifiers, not the application ID. The template's `Skip.env` supplies the production bundle ID, Skip's Gradle plugin supplies the application ID, and `stage.py` copies the template and fills version fields from the Xcode project. The Android package name is separately fixed in `ANDROID_PACKAGE_NAME`. The launcher shortcut now uses a build-specific package resource. FileProvider and AndroidX Startup authorities use `${applicationId}`; the document bridge uses `activity.packageName`. Standard requested permissions are per installation. The `piru://` and HTTPS intent filters are shared, however: Android may offer a chooser, and the development signature will not match the production website's App Links verification. File sharing intents may also appear for both apps. The fixed `piru.module` Kotlin class names, explicit activity targets, ProGuard keep rule and native bridge are intentionally unchanged.

A distinct Android application ID provides a separate app sandbox and permits side-by-side installation. Updating the same development ID with the same signing key normally preserves its data. Clearing data, uninstalling, losing the key, version downgrades and incompatibilities in app data can still prevent an update or lose access. The existing app's data is not automatically copied. The dev build has not yet been built or run; coexistence, launch, shortcut, deep links, providers, bridge, storage and update behavior require device verification. Production's default ID and label remain the same by configuration, but both build paths need a regression build.

### Prerequisites and next build

On Arch, provide Android SDK build-tools containing `aapt`, `zipalign` and `apksigner`, plus `adb`, JDK `keytool` and authenticated `gh`. Set `ANDROID_BUILD_TOOLS` to the build-tools directory, or set `ANDROID_HOME` / `ANDROID_SDK_ROOT`. The helper does not install these tools. Its generated artifacts are under ignored `build/journal-graph-android/`. Key files are ignored, and by default the keystore is outside the checkout at `${XDG_DATA_HOME:-$HOME/.local/share}/piru-dev/signing.p12`; use `PIRU_DEV_KEYSTORE` to choose another private path. Keep a secure backup of the keystore and its password; do not upload either. The helper prompts for the keystore password rather than storing it.

After reviewing and committing these changes locally and **only when authorized to push and trigger a workflow**, publish the branch and dispatch the opt-in build:

```bash
git push origin feature/journal-graph-view
gh workflow run android-apk.yml --repo ayanamixxx/piru --ref feature/journal-graph-view -f development=true
```

GitHub requires the workflow to be discoverable for manual dispatch on the default branch; if this changed workflow has not yet been made available there, use the Actions UI or the repository's normal workflow-enablement process. Confirm that the selected run actually uses the desired branch and development input. The workflow still uploads its throwaway-signed APK, but **use the unsigned APK** for durable local signing.

```bash
android/tools/dev-apk.sh init-key                 # once; prompts for a password
android/tools/dev-apk.sh download RUN_ID
android/tools/dev-apk.sh sign build/journal-graph-android/RUN_ID/Piru-arm64-unsigned.apk
android/tools/dev-apk.sh verify build/journal-graph-android/signed/Piru-Dev.apk
android/tools/dev-apk.sh install build/journal-graph-android/signed/Piru-Dev.apk
```

Replace `RUN_ID` with the development run's numeric ID. `sign`, `verify` and `install` require the exact development ID; an official or unknown package is rejected. Signing aligns first, signs with the persistent key, and verifies alignment and signature. `install` verifies before `adb install -r`; run it only after installation is authorized and the correct device is selected (for example with `ANDROID_SERIAL`). Android itself rejects an update signed by a different key. On a Mac, `PIRU_DEV=1 PIRU_CONFIG=release PIRU_UNSIGNED=1` must be set for both the bridge/build and packaging; `package-apk.sh` rejects a dev build that could be signed or installed through its ordinary path.

### AGP resource-value configuration failure

Run `47521651653` at `e8430ddd` reached Gradle after the Swift/Skip bridge completed, then failed configuring `:app`: `defaultConfig contains custom resource values, but the feature is disabled`. The baseline APK's `META-INF/com/android/build/gradle/app-metadata.properties` identifies AGP 9.2.0; the workflow installs Gradle 9.4.1 (the checked-in wrapper instead names 9.0.0). AGP 9 disables resource-value generation by default. `resValue("string", "piru_shortcut_package", ...)` needs `android.buildFeatures.resValues = true` in the app module for both production and development builds. This opts in only the needed module; it does not change the IDs. See [AGP 9 release notes](https://developer.android.com/build/releases/agp-9-0-0-release-notes#default-changes).

Review of the commit found no further *confirmed* AGP 9 incompatibility in its new DSL, but resource shrinking and plugin interactions have not been tested with the new resource. The shortcut references `@string/piru_shortcut_package`; the values match the configured production ID and expected `.dev` suffix. The manifest label placeholder has both branches, and provider authorities use `${applicationId}`. These are source-level checks, not proof of the merged manifest or compiled APK: Skip's plugin must still supply the base application ID and its interaction with the release suffix needs validation. The suffix is configured only for `release`; use the documented release build path.

For a cheaper check on a Mac with a previously staged project and generated Skip plugin outputs, rerun staging after edits and run Gradle configuration without executing the bridge or compilation tasks, for example from `$PIRU_ANDROID_STAGE/Android`:

```bash
PIRU_DEV=1 SKIP_BRIDGE_ANDROID_BUILD_DISABLED=1 SKIP_BRIDGE_ROBOLECTRIC_BUILD_DISABLED=1 gradle :app:processReleaseResources --dry-run --console=plain
```

This checks project configuration and task graph only, not resource compilation, merged manifest, final ID or APK. Without `--dry-run`, `:app:processReleaseResources` can exercise resource generation, manifest merge and linking without assembling the APK, but its dependencies and generated Skip outputs must be available; inspect `--dry-run` first and do not assume it never invokes additional work. Repeat with `PIRU_DEV=0` for production. Validate merged manifests and final IDs for both variants and test release resource shrinking after a real build. On this Arch host there is no Gradle executable, Skip CLI, Android platform `android.jar`, or generated staged plugin/build tree; the template's settings invokes `skip plugin --no-prebuild`, so a real configuration/resource-link test was not possible without additional setup or importing a complete usable staged environment. No toolchains or host Java settings were changed.

Local checks after the fix: the `stage_template` function copied the Gradle file, manifest and shortcut byte-for-byte; XML references and configured values were checked statically; installed `aapt2` compiled `shortcuts.xml` (without resource linking); 41 source patches applied to 736 staged Swift files. Full `stage.py --check` still stops at the missing catalog verification, and no Gradle build was run. The previously downloaded baseline APK was also verified with the now-available `apksigner` (v3, `CN=Piru CI`); this does not verify a development APK.
