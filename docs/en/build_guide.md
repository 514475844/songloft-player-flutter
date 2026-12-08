# Songloft Flutter build guide

## Requirements

[pubspec.yaml](../../pubspec.yaml) declares Flutter 3.41.0 and Dart 3.7.0 as minimum versions. To reproduce a release, use the Flutter version pinned for your platform in the [standard workflow](../../.github/workflows/build-and-release.yml) or the [backend Bundle workflow](https://github.com/songloft-org/songloft/blob/main/.github/workflows/release.yml). Web and native jobs can use different SDK versions.

- Linux x64 needs a C++ toolchain, CMake, Ninja, pkg-config, and GTK 3 development packages. Playback also needs system libmpv. See the [platform notes](platform-notes.md#linux).
- Windows x64 needs Visual Studio with the Desktop development with C++ workload and the Windows SDK. Keep the complete extracted directory when running the portable package.
- Build macOS and iOS on macOS with Xcode and CocoaPods. Unsigned iOS IPAs need re-signing before installation.
- Android needs JDK 17 and the Android SDK and NDK required by Flutter and the Gradle project. The app requires Android 7.0 (API 24) or later.

## Build from the client repository

Run these commands from the Flutter client repository root. The script runs `flutter pub get` first. The second argument sets the output root. The default is `songloft-player-build/` beside the client repository.

```bash
bash scripts/build-frontend.sh web ./frontend-build
bash scripts/build-frontend.sh android ./frontend-build
bash scripts/build-frontend.sh all ./frontend-build
```

The `all` target launches builds in parallel. It starts Windows on Windows and macOS and iOS on macOS. It also attempts Linux. Choose an individual target to avoid jobs your host cannot build and to reduce memory use.

| Argument | Output under the output root |
| --- | --- |
| `web` | `web-standalone/`, served independently with the API address entered at login |
| `web-embedded` | `web-embedded/`, with same-origin API access and local Web engine resources |
| `linux` | `linux/bundle/`, with optional DEB, RPM, and AppImage packages |
| `windows` | `windows/bundle/`, with optional portable ZIP and EXE installer |
| `macos` | `macos/*.app`, with optional DMG |
| `android` | `android/apk/app-release.apk` (universal APK) and `android/bundle/*.aab` |
| `ios` | `ios/*.app` and `ios/songloft-ios-nosign.ipa` |

Desktop installers need fastforge or the corresponding system packaging tools. If a tool is missing, check the base bundle first. Logs are under the output directory’s `.build_logs/`, for example `web-standalone.log` and `android.log`. Set `DEBUG=1` to produce Web source maps. See the [release package inventory](https://songloft.hanxi.cc/en/release-packages) for official asset names.

The legacy Dockerfile defaults to Flutter 3.29.3, below the project's minimum. To reuse it, select a compatible `FLUTTER_VERSION` and check the Android SDK, build tools and NDK required by that Flutter version. The corresponding GitHub Actions workflows build official releases.

## Build from the main repository

Run these in the Songloft repository root. The default output is `clients/player-build/`.

```bash
make build-frontend-web
make build-frontend-flutter-web-embedded
make build-frontend-android
make build-frontend-all
```

The desktop and iOS targets are `make build-frontend-linux`, `make build-frontend-windows`, `make build-frontend-macos`, and `make build-frontend-ios`. For example, `make build-frontend-web OUTPUT_DIR=./frontend-build` overrides the output directory.

`make build-frontend-web-embedded` builds Lynx Web, the default frontend for the full backend. To embed Flutter, run `make build-frontend-flutter-web-embedded` before compiling the full Go build. Both targets use `clients/player-build/web-embedded/` by default.

## Bundle FFmpeg assets

Android packages tools for `arm64-v8a`, `armeabi-v7a`, and `x86_64` under the APK's `lib/<ABI>/`. The backend executes them from the installed `nativeLibraryDir`. The Linux, Windows, and macOS launchers pass the packaged tool paths to Go. On macOS the tools are signed before the app.

On iOS, `make build-go-mobile-ios SONGLOFT_FFMPEG_IOS_ASSET=/path/to/staged/ios-ffmpeg` links the libraries into `Songloft.xcframework`. Use the main repository's `scripts/install-ffmpeg-asset.mjs` to unpack the verified iOS Release asset and pass the output directory to Make. If the build fails, check `release_tag`, `source_commit`, and `manifest_sha256` in the resolution record. Release jobs pin both backend and client commits. See the [Bundle release guide](https://songloft.hanxi.cc/en/bundle-mode).

[简体中文](../cn/build_guide.md)
