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
