---
name: platform-sync
description: Synchronize Pigeon host methods, event streams, and Web implementations across Dart, Android (Kotlin), iOS (Swift), and Web.
---

# Platform Bridge Synchronization (`platform-sync`)

All APIs must be synchronized across Dart, Android, iOS, and Web.

## Reference Map
- **Public Dart API**: [packages/spotify_sdk/lib/spotify_sdk.dart](packages/spotify_sdk/lib/spotify_sdk.dart)
- **Platform Interface**: [packages/spotify_sdk_platform_interface/lib/spotify_sdk_platform_interface.dart](packages/spotify_sdk_platform_interface/lib/spotify_sdk_platform_interface.dart)
- **Canonical Pigeon Schema (Android & iOS)**: [packages/spotify_sdk_platform_interface/pigeons/spotify_sdk_api.dart](packages/spotify_sdk_platform_interface/pigeons/spotify_sdk_api.dart)
- **Shared Mobile Pigeon Bridge**: [packages/spotify_sdk_platform_interface/lib/src/pigeon_spotify_sdk.dart](packages/spotify_sdk_platform_interface/lib/src/pigeon_spotify_sdk.dart)
- **iOS Wrapper**: [packages/spotify_sdk_ios/ios/spotify_sdk_ios/Classes/SpotifySdkPlugin.swift](packages/spotify_sdk_ios/ios/spotify_sdk_ios/Classes/SpotifySdkPlugin.swift)
- **Android Wrapper**: [packages/spotify_sdk_android/android/src/main/kotlin/de/minimalme/spotify_sdk/SpotifySdkPlugin.kt](packages/spotify_sdk_android/android/src/main/kotlin/de/minimalme/spotify_sdk/SpotifySdkPlugin.kt)
- **Web Wrapper**: [packages/spotify_sdk_web/lib/spotify_sdk_web.dart](packages/spotify_sdk_web/lib/spotify_sdk_web.dart)

## Synchronization Workflow

1. **Pigeon Schema & Codegen**: Declare the typed host method, `Stream<T>` (`subscribe*`), and internal `*Dto` types on `SpotifyHostApi` in [spotify_sdk_api.dart](packages/spotify_sdk_platform_interface/pigeons/spotify_sdk_api.dart), then run `melos run generate:all` to regenerate Dart (`spotify_sdk_api.g.dart`), Kotlin (`SpotifySdkApi.g.kt`), and Swift (`SpotifySdkApi.g.swift`).
2. **Dart Interface & Bridge**: Add the method/stream to `SpotifySdkPlatform`, map DTOs to public domain models inside [pigeon_spotify_sdk.dart](packages/spotify_sdk_platform_interface/lib/src/pigeon_spotify_sdk.dart), and expose it on [spotify_sdk.dart](packages/spotify_sdk/lib/spotify_sdk.dart).
3. **iOS Swift**: Implement the generated `SpotifyHostApi` requirement in [SpotifySdkPlugin.swift](packages/spotify_sdk_ios/ios/spotify_sdk_ios/Classes/SpotifySdkPlugin.swift) and delegate to the appropriate domain handler.
4. **Android Kotlin**: Implement the generated `SpotifyHostApi` override in [SpotifySdkPlugin.kt](packages/spotify_sdk_android/android/src/main/kotlin/de/minimalme/spotify_sdk/SpotifySdkPlugin.kt) and delegate to the appropriate domain handler.
5. **Web Interop**: Implement the `SpotifySdkPlatform` override in [spotify_sdk_web.dart](packages/spotify_sdk_web/lib/spotify_sdk_web.dart).
