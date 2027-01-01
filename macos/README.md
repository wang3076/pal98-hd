# macOS Apple Silicon（arm64）构建与打包

一键脚本：`macos/build_macos_arm.sh`。在 Apple Silicon Mac（或装了 Xcode 的 Intel Mac）上编译出原生 **arm64** 的《仙剑98高清》。`.app`，并打成可直接分发的 `.dmg` / `.zip`。

## 环境要求

- macOS 13 或更新（产物最低支持 macOS 13.0）
- Xcode 15 或更新（含命令行工具，`xcode-select -p` 能正常输出）
- 源码里的 `3rd/SDL`（SDL3 子模块）和 `scripts` 子模块：脚本会先尝试 `git submodule update --init`，没有 git 信息时自动下载 SDL `release-3.4.22` 源码；`scripts` 缺失时会用临时占位脚本生成 `generated.h`（不会留在仓库里）。
- 不需要 Mac App Store 开发者账号：默认用 ad-hoc 临时签名，本机可直接运行。

> 为什么不能在 Windows/Linux 上直接产出这个包：macOS 版必须用 Apple 的 SDK / Xcode 工具链链接 `Cocoa`、`Metal`、`AudioToolbox`、`ImageIO` 等系统框架，并生成 arm64 Mach-O 与 `SDL3.framework`。本仓库的构建脚本因此只能在 macOS 上运行。

## 一键构建

在仓库根目录：

```bash
bash macos/build_macos_arm.sh
```

成功后会打印产物，默认在 `dist/`：

| 文件 | 说明 |
|---|---|
| `仙剑98高清-macOS-arm64.dmg` | 磁盘映像：`仙剑98高清.app` + `Applications` 快捷方式 + `使用说明.txt` |
| `仙剑98高清-macOS-arm64.zip` | 单独压缩的 App（`ditto` 打包，保留符号链接和签名） |
| `SHA256SUMS.txt` | 上面两个文件的 SHA-256 |

脚本做的事：

1. 检查 Xcode / 系统版本，准备 `3rd/SDL` 与 `generated.h`，应用 `patches/sdl/*.patch`。
2. `xcodebuild -project macos/Pal.xcodeproj -scheme SDLPal -configuration Release ARCHS=arm64 ONLY_ACTIVE_ARCH=NO`（见下方手动命令），固定编译 **arm64**，不依赖当前 CPU 架构。
3. 把 `Pal.app` 整理为 `仙剑98高清.app`：补 `install_bg.jpg` / 图标 / `PkgInfo`、展开 Info.plist 模板变量、检查 `@rpath` 与 `SDL3.framework` 依赖。
4. 断言主程序与 `SDL3.framework` 都含 `arm64` 架构（`lipo -archs`），防止误打成 x86_64。
5. 签名（默认 ad-hoc；也可指定 Developer ID）并校验。
6. 生成 dmg / zip 和校验和。

常用选项：

```bash
# 把资源包一起放进 dmg，做出单文件安装包
bash macos/build_macos_arm.sh --pack ~/Downloads/仙剑98高清资源包.pal98pak

# 指定输出目录 / 版本号
bash macos/build_macos_arm.sh --out ~/Desktop/release --version 1.0.1

# 只打 dmg，或只打 zip
bash macos/build_macos_arm.sh --no-zip
bash macos/build_macos_arm.sh --no-dmg

# 清掉 DerivedData 重新编
bash macos/build_macos_arm.sh --clean

# 查看全部选项
bash macos/build_macos_arm.sh --help
```

资源包（`.pal98pak`）不随仓库提供：按 [docs/README.md](../docs/README.md) 下载「美术资源包」和「游戏资源包」，用 `pal98hd/merge_packs.py` 合并成 `仙剑98高清资源包.pal98pak`，再通过 `--pack` 打进 dmg 即可。

## 安装与首次启动

1. 打开 dmg，把 `仙剑98高清.app` 拖到「应用程序」。
2. 首次启动（ad-hoc 签名 / 未公证，必做一次）：从浏览器下载带来的 `com.apple.quarantine`
   隔离标记会让 Gatekeeper 拒绝直接双击启动（提示「无法验证开发者」）。这**不是 sudo 权限问题**，
   输入管理员密码不会解除拦截。请在「终端」执行一次（不需要 sudo、不需要密码）：
   ```bash
   xattr -dr com.apple.quarantine "/Applications/仙剑98高清.app"
   ```
   之后直接双击 App 即可运行。也可以在「系统设置 → 隐私与安全性」点「仍要打开」放行一次；
   若下载 zip 并用终端 `unzip` 解压，解压出的 App 不带隔离标记，可直接打开。
3. 首次启动会弹出导入窗口：点「选择资源包」选中 `仙剑98高清资源包.pal98pak`（或把包拖进窗口 / 拖到 App 图标上）。导入完自动进游戏。
4. 游戏文件、高清美术、存档与设置都在 `~/Library/Application Support/Pal98HD/`（`game/`、`hd2d/`、`save/`）。

> 若在 Intel Mac 上运行，本包的 arm64 切片无法直接执行；需要 Intel 版请用同一脚本改成 `--arch` 或在 Xcode 里选 Universal / x86_64 构建（本脚本只面向 Apple Silicon）。

## 签名与 Apple 公证（可选，对外分发建议）

默认 ad-hoc 签名只适合自己用/朋友间传，别人下载后会被 Gatekeeper 拦一次。对外分发用 Apple Developer ID：

```bash
bash macos/build_macos_arm.sh \
  --sign "Developer ID Application: 你的名字 (TEAMID)" \
  --notarize "AC_NOTARY_PROFILE"
```

- `--notarize` 的值是 `xcrun notarytool store-credentials` 保存的钥匙串配置名；脚本会先提交 App 公证、`stapler staple` 装订，再打 dmg/zip。
- 签名时启用 hardened runtime（`--options runtime --timestamp`）；App 未开启 Sandbox。
- 也可以只传 `--sign` 不传 `--notarize`（有签名但未公证）。

## 手动构建（不用脚本）

```bash
git submodule update --init --recursive
bash scripts/gengitrev
xcodebuild -project macos/Pal.xcodeproj -scheme SDLPal -configuration Release \
  -sdk macosx -destination 'generic/platform=macOS' -derivedDataPath build/macos-arm64/DerivedData \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO MACOSX_DEPLOYMENT_TARGET=13.0 \
  ENABLE_USER_SCRIPT_SANDBOXING=NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM="" build
```

产物在 `build/macos-arm64/DerivedData/Build/Products/Release/Pal.app`。直接 Xcode 打开工程构建也支持 Universal（Apple silicon + Intel），脚本只取其 arm64 部分。

## 排错

- **`xcodebuild` 报找不到 SDL3 或 `SDL.xcodeproj`**：`3rd/SDL` 子模块没拉下来。脚本会自动 `git submodule update --init 3rd/SDL`，无 git 时下载 SDL `release-3.4.22`；网络受限时可先手动拉好子模块再跑 `--no-fetch-sdl`。
- **构建失败**：完整日志在 `build/macos-arm64/xcodebuild.log`，脚本失败时会打印末尾 120 行。
- **App 无法启动 / 提示找不到 SDL3.framework**：确认 `Contents/Frameworks/SDL3.framework` 存在且 `lipo -archs` 含 `arm64`；脚本在打包时会检查并修正 `@rpath`。
- **显示「无法验证开发者」/ 直接运行 `.app` 被拦截、输入 sudo 密码也没用**：原因是 ad-hoc 临时签名 + 未公证 + 下载残留 `com.apple.quarantine`，不是权限问题。执行 `xattr -dr com.apple.quarantine "/Applications/仙剑98高清.app"`（无需 sudo）后即可直接打开；根本解决用 `--sign` + `--notarize`。
- **首次启动一直停在导入页**：需要先导入 `.pal98pak` 资源包；包没合并好或下载不完整时参考 `docs/README.md` 重新合并。

## CI

`.github/workflows/macos-arm64.yml` 在 `macos-15`（Apple Silicon）上执行同一脚本并上传 zip/dmg 工件，可手动触发，或推送 `v*` 标签触发。
