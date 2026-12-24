## 5.0.0-dev.1

 - Bump version to keep all packages in the workspace in lockstep.

## 5.0.0-dev.0

> Note: This release has breaking changes.

 - **BREAKING** **REFACTOR**(bridge): migrate Android and iOS platform channels to Pigeon (#329).

    Migration:
    - Apps using the public `SpotifySdk` API, models, and streams require no code changes.
    - Custom subclasses or tests importing `MethodChannelSpotifySdk`, `PlatformChannelGateway`, or `platform_channels.dart` should target `SpotifySdkPlatform` / `PigeonSpotifySdk` instead.


## 4.5.0

 - **FEAT**: v4.5.0 compliance & parity patch (typed exceptions, Web /v1/me/library, iOS SPTSessionManager & podcast speed, 160/160 pana gate, CI hardening) (#325).

## 4.4.1

 - Bump version to keep all packages in the workspace in lockstep.

## 4.4.0

 - **FEAT**(deps): upgrade Flutter to 3.50.0 and update Dart and Gradle dependencies (#291).

## 4.3.4

 - **FIX**(android,ios): register all EventChannel stream handlers on engine attach (#281).

## 4.3.3

 - Bump version to keep all packages in the workspace in lockstep.

## 4.3.2

 - **FIX**: upgrade flutter to 3.47.6, update dependencies to very_good_analysis 11.0.0, and establish coding standards (#274).

## 4.3.1

 - **FIX**: upgrade flutter to 3.47.6, update dependencies to very_good_analysis 11.0.0, and establish coding standards (#274).

## 4.3.0

 - **FEAT**: upgrade to Flutter 3.47.1 and update dependencies (#268).

## 4.2.1

 - **REFACTOR**: synchronize native event channels and centralize Android constants (#262).
 - **FIX**: decouple gradle AAR download and align iOS deployment targets (#263) (#263).

## 4.2.0

 - **FEAT**: update to gradle 9 (#261).
 - **FEAT**: add test coverage report step summary, sticky PR comment, and ign… (#258).

## 4.1.0

 - **FEAT**: release version 4.0.0 with native iOS playback features and improved pub.dev Pana compliance across all packages.

## 4.0.0

 - **FEAT**: update version to 4.0.0 and update package description length for pub.dev Pana compliance.

## 4.0.0-dev.4

> Note: This release has breaking changes.

 - **REFACTOR**: web plugin deepening (#257).
 - **REFACTOR**: introduce PlatformChannelGateway to centralize method chann… (#256).
 - **FIX**: resolve Web/WASM, SwiftPM and Kotlin scoring warnings on pub.dev (#254).
 - **BREAKING** **FEAT**: update all to latest (#251).

## 3.0.0

> Note: This release has breaking changes.

 - **REFACTOR**: introduce PlatformChannelGateway to centralize method chann… (#256).
 - **FIX**: resolve Web/WASM, SwiftPM and Kotlin scoring warnings on pub.dev (#254).
 - **BREAKING** **FEAT**: update all to latest (#251).

## 2.0.0

> Note: This release has breaking changes.

 - **FIX**: resolve Web/WASM, SwiftPM and Kotlin scoring warnings on pub.dev (#254).
 - **BREAKING** **FEAT**: update all to latest (#251).

## 1.0.0
* Initial release of Android platform implementation.
