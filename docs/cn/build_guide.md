# Songloft Flutter 前端构建指南

## 环境要求

[pubspec.yaml](../../pubspec.yaml) 声明 Flutter 3.41.0 和 Dart 3.7.0 为最低版本。复现发布包时，使用[标准版工作流](../../.github/workflows/build-and-release.yml)或[后端 Bundle 工作流](https://github.com/songloft-org/songloft/blob/main/.github/workflows/release.yml)为对应平台固定的 Flutter 版本。Web 和原生作业可以使用不同的 SDK。

- Linux x64 需要 C++ 工具链、CMake、Ninja、pkg-config 和 GTK 3 开发包。播放器还依赖系统的 libmpv，见[平台说明](platform-notes.md#linux)。
- Windows x64 需要 Visual Studio 的 C++ 桌面开发工作负载和 Windows SDK。运行便携包时应保留解压后的完整目录。
- macOS 和 iOS 在 macOS 上使用 Xcode 和 CocoaPods 构建。未签名 iOS IPA 需要重签后才能安装。
- Android 需要 JDK 17，以及 Flutter 和 Gradle 工程要求的 Android SDK 与 NDK。当前客户端最低支持 Android 7.0（API 24）。

## 从客户端仓库构建

在 Flutter 客户端仓库根目录执行。脚本先运行 `flutter pub get`。第二个参数指定输出根目录，省略时输出到与客户端仓库同级的 `songloft-player-build/`。

```bash
bash scripts/build-frontend.sh web ./frontend-build
bash scripts/build-frontend.sh android ./frontend-build
bash scripts/build-frontend.sh all ./frontend-build
```

`all` 并行启动构建，在 Windows 环境启动 Windows 目标，在 macOS 启动 macOS 和 iOS 目标。脚本仍会尝试 Linux 目标。构建单一目标可避开不适用于当前开发机的作业，并降低内存占用。

| 参数 | 相对于输出根目录的产物 |
| --- | --- |
| `web` | `web-standalone/`，可单独部署并在登录页输入 API 地址 |
| `web-embedded` | `web-embedded/`，使用同源 API，包含本地 Web 引擎资源 |
| `linux` | `linux/bundle/`，可选 DEB、RPM、AppImage |
| `windows` | `windows/bundle/`，可选便携 ZIP 和 EXE 安装程序 |
| `macos` | `macos/*.app`，可选 DMG |
| `android` | `android/apk/app-release.apk`（通用 APK）与 `android/bundle/*.aab` |
| `ios` | `ios/*.app` 和 `ios/songloft-ios-nosign.ipa` |

桌面安装包依赖 fastforge 或相应的系统打包工具，缺少工具时先检查基础 bundle。日志位于输出目录的 `.build_logs/`，例如 `web-standalone.log` 和 `android.log`。使用 `DEBUG=1` 可生成 Web source map。官方资产名称见[发布包清单](https://songloft.hanxi.cc/release-packages)。

仓库中旧 Dockerfile 默认固定 Flutter 3.29.3，低于当前项目下限。复用它时须选择符合要求的 `FLUTTER_VERSION`，并按所选 Flutter 版本核对所需的 Android SDK、构建工具和 NDK。官方发布由对应 GitHub Actions 工作流构建。

## 从主仓库构建

在 Songloft 主仓库根目录运行以下命令，默认输出到 `clients/player-build/`。

```bash
make build-frontend-web
make build-frontend-flutter-web-embedded
make build-frontend-android
make build-frontend-all
```

桌面和 iOS 也可分别使用 `make build-frontend-linux`、`make build-frontend-windows`、`make build-frontend-macos` 和 `make build-frontend-ios`。例如 `make build-frontend-web OUTPUT_DIR=./frontend-build` 可指定输出目录。

`make build-frontend-web-embedded` 构建后端完整版默认使用的 Lynx Web。要改用 Flutter 嵌入版，运行 `make build-frontend-flutter-web-embedded` 后再编译 Go 完整版。两个目标默认共用 `clients/player-build/web-embedded/`。

## Bundle 的 FFmpeg 资产

Android 将 `arm64-v8a`、`armeabi-v7a` 和 `x86_64` 的工具放入 APK 的 `lib/<ABI>/`，后端从安装后的 `nativeLibraryDir` 执行它们。Linux、Windows 和 macOS 启动器将包内工具路径交给 Go 后端，macOS 在签应用前签工具。

iOS 通过 `make build-go-mobile-ios SONGLOFT_FFMPEG_IOS_ASSET=/path/to/staged/ios-ffmpeg` 将库链接进 `Songloft.xcframework`。使用主仓库的 `scripts/install-ffmpeg-asset.mjs` 解包已验证的 iOS Release 资产，再将输出目录传给 Make 目标。构建失败时检查解析记录中的 `release_tag`、`source_commit` 和 `manifest_sha256`。发布时固定后端与客户端提交，详见[Bundle 发布指南](https://songloft.hanxi.cc/bundle-mode)。

[English](../en/build_guide.md)
