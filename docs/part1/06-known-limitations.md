# Known limitations (Part 1)

1. **No local Android SDK.** `flutter doctor` reports no Android toolchain on
   this machine. APK builds run in GitHub Actions; on-device profiling is not
   possible until the SDK/emulator is installed.
2. **Glass is an approximation.** Flutter cannot reproduce true optical
   refraction. The implementation layers blur, tint, specular highlight and
   hairline border, and documents that limit instead of claiming parity.
3. **Shell only.** Home, Gallery and Settings render truthful empty states.
   There is no create button, no account menu, and no settings navigation yet,
   because those features belong to later parts. Nothing pretends to work.
4. **No backend.** Firebase, Supabase, OpenRouter and SiliconFlow are not
   configured or referenced anywhere.
5. **No golden tests.** Cross-platform font rendering makes goldens noisy;
   layout is covered by widget tests at five widths and 1.3× text scale.
6. **No device FPS measurements.** Performance guarantees are structural
   (single blur layer, RepaintBoundary, no looping animations) pending real
   hardware profiling.
7. **Application namespace** remains `com.afnan.welcome_app`; only the
   `applicationId` is `com.stillcraft.app`. Renaming the Kotlin namespace is
   deferred to avoid churn before Firebase is configured.
