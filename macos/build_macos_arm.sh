#!/bin/bash
#
# 构建并打包 macOS Apple Silicon（arm64）版《仙剑98高清》
#
# 在 Apple Silicon（或装了 Xcode 的 Intel Mac）上运行：
#     bash macos/build_macos_arm.sh
#
# 产物（默认在 dist/）：
#     仙剑98高清-macOS-arm64.dmg    拖拽安装的磁盘映像（含 .app + 使用说明，可附带 .pal98pak 资源包）
#     仙剑98高清-macOS-arm64.zip    App 压缩包
#     SHA256SUMS.txt                校验和
#
# 详细说明见 macos/README.md。脚本兼容 macOS 自带的 bash 3.2。
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

APP_NAME="仙剑98高清"
EXE_NAME="Pal"
BUNDLE_ID="com.jhz.pal98hd.mac"
MIN_MACOS="13.0"
DEFAULT_SDL_TAG="release-3.4.22"

OUT_DIR="$ROOT/dist"
BUILD_DIR="$ROOT/build/macos-arm64"
PACK=""
SIGN_IDENTITY="-"
NOTARIZE_PROFILE=""
VERSION=""
DO_ZIP=1
DO_DMG=1
DO_CLEAN=0
FETCH_SDL=1

log()  { printf '[build] %s\n' "$*"; }
warn() { printf '[warn ] %s\n' "$*" >&2; }
die()  { printf '[error] %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<EOF
用法：bash macos/build_macos_arm.sh [选项]

选项：
  --out DIR               产物输出目录（默认：$ROOT/dist）
  --build-dir DIR         中间文件目录（默认：$ROOT/build/macos-arm64）
  --pack FILE.pal98pak    把资源包一起放进 dmg（提升为单文件安装包）
  --sign IDENTITY         代码签名证书名（默认 "-" 为 ad-hoc 临时签名；
                          分发建议用 "Developer ID Application: 你的名字 (TEAMID)"）
  --notarize PROFILE      用 notarytool 的钥匙串配置做 Apple 公证并装订（需配合 --sign）
  --version X.Y.Z         写入 Info.plist 的版本号（默认沿用工程的 1.0）
  --no-zip                不打 zip
  --no-dmg                不打 dmg
  --clean                 先清空中间目录（DerivedData 会重编全部源码）
  --no-fetch-sdl          3rd/SDL 子模块缺失时不要自动下载 SDL $DEFAULT_SDL_TAG
  -h, --help              显示本帮助

环境要求：macOS 13+、Xcode 15+（含命令行工具）、3rd/SDL 与 scripts 子模块。
脚本固定以 ARCHS=arm64 编译（不依赖本机 CPU 架构），产出只运行在 Apple Silicon 上。
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --out)           [ $# -ge 2 ] || die "--out 缺参数"; OUT_DIR="$2"; shift 2 ;;
        --build-dir)     [ $# -ge 2 ] || die "--build-dir 缺参数"; BUILD_DIR="$2"; shift 2 ;;
        --pack)          [ $# -ge 2 ] || die "--pack 缺参数"; PACK="$2"; shift 2 ;;
        --sign)          [ $# -ge 2 ] || die "--sign 缺参数"; SIGN_IDENTITY="$2"; shift 2 ;;
        --notarize)      [ $# -ge 2 ] || die "--notarize 缺参数"; NOTARIZE_PROFILE="$2"; shift 2 ;;
        --version)       [ $# -ge 2 ] || die "--version 缺参数"; VERSION="$2"; shift 2 ;;
        --no-zip)        DO_ZIP=0; shift ;;
        --no-dmg)        DO_DMG=0; shift ;;
        --clean)         DO_CLEAN=1; shift ;;
        --no-fetch-sdl)  FETCH_SDL=0; shift ;;
        -h|--help)       usage; exit 0 ;;
        *)               usage >&2; die "未知选项：$1" ;;
    esac
done

# ---------------------------------------------------------------------------
# 0. 环境检查
# ---------------------------------------------------------------------------
if [ "$(uname -s)" != "Darwin" ]; then
    die "此脚本只能在 macOS 上运行（当前系统：$(uname -s)）。因为 macOS 版必须由 Xcode/Apple SDK 生成 arm64 Mach-O，无法在 Windows/Linux 上直接编译。"
fi

for tool in xcodebuild xcrun lipo codesign ditto hdiutil otool plutil; do
    command -v "$tool" >/dev/null 2>&1 || die "找不到 ${tool}，请安装 Xcode（xcode-select --install 或从 App Store 安装）。"
done
command -v /usr/libexec/PlistBuddy >/dev/null 2>&1 || die "找不到 /usr/libexec/PlistBuddy"

xcode-select -p >/dev/null 2>&1 || die "Xcode 未初始化，请运行：sudo xcode-select -s /Applications/Xcode.app"
XCODE_VER="$(xcodebuild -version 2>/dev/null | awk 'NR==1 {print $2}')"
XCODE_MAJOR="${XCODE_VER%%.*}"
case "$XCODE_MAJOR" in
    ''|*[!0-9]*) die "无法识别 Xcode 版本：$XCODE_VER" ;;
esac
[ "$XCODE_MAJOR" -ge 15 ] || die "需要 Xcode 15 或更新版本（当前 ${XCODE_VER}）。"
log "Xcode ${XCODE_VER}；系统 $(sw_vers -productVersion)（$(uname -m)）；目标架构 arm64，最低 macOS $MIN_MACOS"

if [ -n "$PACK" ]; then
    [ -f "$PACK" ] || die "--pack 指定的文件不存在：$PACK"
    case "$PACK" in
        *.pal98pak) ;;
        *) warn "资源包文件名不是 .pal98pak 结尾（${PACK}），仍按原样打包。" ;;
    esac
    PACK="$(cd "$(dirname "$PACK")" && pwd)/$(basename "$PACK")"
fi
if [ -n "$NOTARIZE_PROFILE" ] && [ "$SIGN_IDENTITY" = "-" ]; then
    die "公证（--notarize）需要 Developer ID 签名：请同时传入 --sign \"Developer ID Application: ...\""
fi
if [ -n "$VERSION" ]; then
    case "$VERSION" in
        *[!0-9.]*) die "--version 只接受数字和点号，例如 1.2.0" ;;
    esac
fi

mkdir -p "$OUT_DIR" "$BUILD_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
BUILD_DIR="$(cd "$BUILD_DIR" && pwd)"
if [ "$DO_CLEAN" = "1" ]; then
    log "清理中间目录：$BUILD_DIR"
    rm -rf "$BUILD_DIR/DerivedData" "$BUILD_DIR/stage" "$BUILD_DIR/dmg-root"
fi

# ---------------------------------------------------------------------------
# 1. 子模块与 generated.h
# ---------------------------------------------------------------------------
SDL_DIR="$ROOT/3rd/SDL"
SDL_PROJ="$SDL_DIR/Xcode/SDL/SDL.xcodeproj/project.pbxproj"

ensure_sdl() {
    if [ -f "$SDL_PROJ" ]; then
        return 0
    fi
    if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        log "初始化 3rd/SDL 子模块..."
        if ! git -C "$ROOT" submodule update --init --recursive 3rd/SDL; then
            warn "git submodule update 失败，改为下载 SDL $DEFAULT_SDL_TAG 源码。"
        fi
    fi
    if [ -f "$SDL_PROJ" ]; then
        return 0
    fi
    [ "$FETCH_SDL" = "1" ] || die "缺少 3rd/SDL（SDL3 子模块）。请先执行：git submodule update --init --recursive"

    local tarball="$BUILD_DIR/.cache/SDL-$DEFAULT_SDL_TAG.tar.gz"
    local tmpdir="$BUILD_DIR/.cache/sdl-unpack"
    local url="https://github.com/libsdl-org/SDL/archive/refs/tags/$DEFAULT_SDL_TAG.tar.gz"
    mkdir -p "$BUILD_DIR/.cache"
    if [ ! -s "$tarball" ]; then
        log "下载 SDL3 源码（${DEFAULT_SDL_TAG}）..."
        curl -fL --retry 3 --connect-timeout 20 -o "$tarball.part" "$url" || {
            rm -f "$tarball.part"
            die "下载 SDL3 失败。请检查网络，或在仓库里执行 git submodule update --init --recursive 后再试。"
        }
        mv "$tarball.part" "$tarball"
    fi
    rm -rf "$tmpdir"
    mkdir -p "$tmpdir"
    log "解压 SDL3 到 3rd/SDL ..."
    tar -xzf "$tarball" --strip-components=1 -C "$tmpdir" || die "解压 SDL3 失败：$tarball"
    mkdir -p "$SDL_DIR"
    ( cd "$tmpdir" && tar -cf - . ) | ( cd "$SDL_DIR" && tar -xf - )
    rm -rf "$tmpdir"
    [ -f "$SDL_PROJ" ] || die "下载的 SDL3 源码里没有 Xcode 工程（${SDL_PROJ}），请手动初始化子模块。"
}
ensure_sdl

apply_sdl_patches() {
    [ -d "$ROOT/patches/sdl" ] || return 0
    local p name
    for p in "$ROOT"/patches/sdl/*.patch; do
        [ -f "$p" ] || continue
        name="$(basename "$p")"
        if git -C "$SDL_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
            if git -C "$SDL_DIR" apply --reverse --check "$p" >/dev/null 2>&1; then
                log "SDL 补丁已打过：$name"
                continue
            fi
            if git -C "$SDL_DIR" apply "$p" >/dev/null 2>&1; then
                log "已应用 SDL 补丁：$name"
            else
                warn "SDL 补丁 $name 未能应用（SDL 版本可能不同），继续编译。"
            fi
        else
            if ( cd "$SDL_DIR" && patch -p1 -R --dry-run --force < "$p" >/dev/null 2>&1 ); then
                log "SDL 补丁已打过：$name"
            elif ( cd "$SDL_DIR" && patch -p1 --dry-run --force < "$p" >/dev/null 2>&1 ); then
                if ( cd "$SDL_DIR" && patch -p1 --force < "$p" >/dev/null 2>&1 ); then
                    log "已应用 SDL 补丁：$name"
                else
                    warn "SDL 补丁 $name 应用失败，继续编译。"
                fi
            else
                warn "SDL 补丁 $name 未能应用（SDL 版本可能不同），继续编译。"
            fi
        fi
    done
}
apply_sdl_patches

# scripts 子模块缺失时放一个临时占位 gengitrev（生成根目录 generated.h），构建完再清掉
GENGITREV_CREATED=0
cleanup() {
    if [ "$GENGITREV_CREATED" = "1" ]; then
        rm -f "$ROOT/scripts/gengitrev"
    fi
}
trap cleanup EXIT

ensure_gengitrev() {
    if [ ! -f "$ROOT/scripts/gengitrev" ]; then
        mkdir -p "$ROOT/scripts"
        cat > "$ROOT/scripts/gengitrev" <<'EOS'
#!/bin/sh
# 临时占位脚本：由 macos/build_macos_arm.sh 在 scripts 子模块缺失时生成。
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REV="unknown"
if command -v git >/dev/null 2>&1; then
    REV="$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
fi
{
    printf '#define PAL_GIT_VERSION "pal98hd"\n'
    printf '#define PAL_GIT_REVISION "pal98hd-%s"\n' "$REV"
} > "$ROOT/generated.h"
EOS
        chmod +x "$ROOT/scripts/gengitrev"
        GENGITREV_CREATED=1
        log "scripts 子模块未检出，使用临时 gengitrev 生成 generated.h。"
    elif [ ! -x "$ROOT/scripts/gengitrev" ]; then
        chmod +x "$ROOT/scripts/gengitrev"
    fi
    ( cd "$ROOT/macos" && ../scripts/gengitrev )
}
ensure_gengitrev

# ---------------------------------------------------------------------------
# 2. 编译（arm64）
# ---------------------------------------------------------------------------
DERIVED="$BUILD_DIR/DerivedData"
XCODE_LOG="$BUILD_DIR/xcodebuild.log"

log "开始编译 Release / arm64（日志：${XCODE_LOG}）..."
set +e
xcodebuild \
    -project "$ROOT/macos/Pal.xcodeproj" \
    -scheme SDLPal \
    -configuration Release \
    -sdk macosx \
    -destination "generic/platform=macOS" \
    -derivedDataPath "$DERIVED" \
    ARCHS=arm64 \
    ONLY_ACTIVE_ARCH=NO \
    MACOSX_DEPLOYMENT_TARGET="$MIN_MACOS" \
    ENABLE_USER_SCRIPT_SANDBOXING=NO \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    DEVELOPMENT_TEAM="" \
    build > "$XCODE_LOG" 2>&1
BUILD_RC=$?
set -e
if [ "$BUILD_RC" -ne 0 ]; then
    tail -n 120 "$XCODE_LOG" >&2
    die "xcodebuild 失败（退出码 ${BUILD_RC}）。完整日志：$XCODE_LOG"
fi

BUILT_APP=""
for cand in \
    "$DERIVED/Build/Products/Release/Pal.app" \
    "$DERIVED/Build/Products/Release/$APP_NAME.app"; do
    if [ -d "$cand" ]; then
        BUILT_APP="$cand"
        break
    fi
done
if [ -z "$BUILT_APP" ]; then
    BUILT_APP="$(find "$DERIVED/Build/Products" -maxdepth 3 -name '*.app' -type d 2>/dev/null | head -n 1 || true)"
fi
[ -n "$BUILT_APP" ] && [ -d "$BUILT_APP" ] || die "找不到编译出的 .app（查看 ${XCODE_LOG}）。"
log "编译完成：$BUILT_APP"

# ---------------------------------------------------------------------------
# 3. 整理 App 包
# ---------------------------------------------------------------------------
STAGE="$BUILD_DIR/stage"
APP="$STAGE/$APP_NAME.app"
rm -rf "$STAGE"
mkdir -p "$STAGE"
ditto "$BUILT_APP" "$APP" || die "复制 .app 失败"

# 兜底：工程资源漏拷时补上（hdinstall.m 的等待界面底图 / 图标）
RES="$APP/Contents/Resources"
if [ ! -f "$RES/install_bg.jpg" ] && [ -f "$ROOT/macos/install_bg.jpg" ]; then
    cp "$ROOT/macos/install_bg.jpg" "$RES/install_bg.jpg"
    log "已补入 Resources/install_bg.jpg"
fi
if [ ! -f "$RES/sdlpal.icns" ] && [ -f "$ROOT/macos/sdlpal.icns" ]; then
    cp "$ROOT/macos/sdlpal.icns" "$RES/sdlpal.icns"
fi
[ -f "$APP/Contents/PkgInfo" ] || printf 'APPL????' > "$APP/Contents/PkgInfo"

PLIST="$APP/Contents/Info.plist"
[ -f "$PLIST" ] || die "App 内缺少 Info.plist"
plutil -lint "$PLIST" >/dev/null || die "Info.plist 格式不合法"
PBUDDY=/usr/libexec/PlistBuddy
plist_get() { "$PBUDDY" -c "Print :$1" "$PLIST" 2>/dev/null || true; }
plist_set() { "$PBUDDY" -c "Set :$1 $2" "$PLIST" >/dev/null 2>&1 || "$PBUDDY" -c "Add :$1 string $2" "$PLIST" >/dev/null 2>&1 || true; }

# Xcode 没展开模板变量时兜底
if [ "$(plist_get CFBundleExecutable)" != "$EXE_NAME" ]; then
    warn "CFBundleExecutable=$(plist_get CFBundleExecutable)，改写为 $EXE_NAME"
    plist_set CFBundleExecutable "$EXE_NAME"
fi
case "$(plist_get CFBundleIdentifier)" in
    ''|*'$('*|*'${'*) plist_set CFBundleIdentifier "$BUNDLE_ID" ;;
esac
case "$(plist_get LSMinimumSystemVersion)" in
    ''|*'$('*|*'${'*) plist_set LSMinimumSystemVersion "$MIN_MACOS" ;;
esac
[ "$(plist_get CFBundleName)" = "$APP_NAME" ] || plist_set CFBundleName "$APP_NAME"
[ "$(plist_get CFBundleDisplayName)" = "$APP_NAME" ] || plist_set CFBundleDisplayName "$APP_NAME"
if [ -n "$VERSION" ]; then
    plist_set CFBundleShortVersionString "$VERSION"
    plist_set CFBundleVersion "$VERSION"
fi
plutil -lint "$PLIST" >/dev/null || die "改写后的 Info.plist 不合法"

BIN="$APP/Contents/MacOS/$EXE_NAME"
[ -f "$BIN" ] || die "App 内缺少可执行文件：$BIN"

# 资源路径检查：SDL3.framework 必须在 App 内
FW_BUNDLE="$APP/Contents/Frameworks/SDL3.framework"
[ -d "$FW_BUNDLE" ] || die "App 内没有 SDL3.framework（Copy Frameworks 阶段未生效）。"
FW_BIN="$FW_BUNDLE/Versions/A/SDL3"
[ -f "$FW_BIN" ] || FW_BIN="$FW_BUNDLE/SDL3"
[ -f "$FW_BIN" ] || die "SDL3.framework 内找不到 SDL3 可执行文件。"
for f in "$RES/sdlpal.icns" "$RES/install_bg.jpg"; do
    [ -f "$f" ] || warn "缺少资源：${f}（不影响启动，但界面可能有缺图）"
done

# rpath / SDL3 依赖修正（Xcode 正常情况下已配好，这里只做安全检查）
OTOOL_L="$(otool -l "$BIN" 2>/dev/null || true)"
case "$OTOOL_L" in
    *@executable_path/../Frameworks*) ;;
    *)
        if install_name_tool -add_rpath '@executable_path/../Frameworks' "$BIN" 2>/dev/null; then
            log "已补 @rpath：@executable_path/../Frameworks"
        else
            warn "未能确认 @rpath，运行时若提示找不到 SDL3.framework 请检查 Xcode 工程的 LD_RUNPATH_SEARCH_PATHS。"
        fi
        ;;
esac
DEP_SDL="$(otool -L "$BIN" 2>/dev/null | awk 'NR>1 && /SDL3/ {print $1; exit}' || true)"
if [ -n "$DEP_SDL" ]; then
    case "$DEP_SDL" in
        @rpath/*|@executable_path/*|@loader_path/*) : ;;
        *)
            warn "SDL3 依赖路径是绝对路径（${DEP_SDL}），改为 @rpath/SDL3.framework/Versions/A/SDL3"
            install_name_tool -change "$DEP_SDL" '@rpath/SDL3.framework/Versions/A/SDL3' "$BIN" || warn "修改 SDL3 依赖路径失败"
            ;;
    esac
else
    warn "otool 未看到 SDL3 依赖（静态链接时可忽略）。"
fi

# 架构检查：主程序与 SDL3 必须包含 arm64
EXE_ARCHS="$(lipo -archs "$BIN" 2>/dev/null || true)"
FW_ARCHS="$(lipo -archs "$FW_BIN" 2>/dev/null || true)"
case " $EXE_ARCHS " in
    *" arm64 "*) ;;
    *) die "主程序架构为 [$EXE_ARCHS]，不是 arm64！请确认使用本脚本（ARCHS=arm64）重新构建。" ;;
esac
case " $FW_ARCHS " in
    *" arm64 "*) ;;
    *) die "SDL3.framework 架构为 [$FW_ARCHS]，不含 arm64！" ;;
esac
log "主程序架构：${EXE_ARCHS}；SDL3.framework 架构：$FW_ARCHS"
case " $EXE_ARCHS " in
    *" x86_64 "*) warn "主程序同时含 x86_64（Universal）；本包面向 Apple Silicon，仍可正常运行。" ;;
esac

# ---------------------------------------------------------------------------
# 4. 签名（+ 可选公证）
# ---------------------------------------------------------------------------
xattr -cr "$APP" 2>/dev/null || true
if [ "$SIGN_IDENTITY" = "-" ]; then
    log "使用 ad-hoc 临时签名..."
    /usr/bin/codesign --force --deep --sign - "$APP" || die "ad-hoc 签名失败"
else
    log "使用证书签名：$SIGN_IDENTITY"
    /usr/bin/codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$FW_BUNDLE" || die "签名 SDL3.framework 失败"
    /usr/bin/codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP" || die "签名 App 失败"
fi
/usr/bin/codesign --verify --deep --strict --verbose=1 "$APP" || die "签名校验失败"
log "签名校验通过"

if [ -n "$NOTARIZE_PROFILE" ]; then
    log "提交 Apple 公证（notarytool profile：${NOTARIZE_PROFILE}）..."
    NOTARIZE_ZIP="$BUILD_DIR/notarize-upload.zip"
    rm -f "$NOTARIZE_ZIP"
    ditto -c -k --keepParent "$APP" "$NOTARIZE_ZIP" || die "生成公证上传 zip 失败"
    xcrun notarytool submit "$NOTARIZE_ZIP" --keychain-profile "$NOTARIZE_PROFILE" --wait || die "公证失败"
    xcrun stapler staple "$APP" || die "公证装订（stapler）失败"
    xcrun stapler validate "$APP" || die "公证装订校验失败"
    rm -f "$NOTARIZE_ZIP"
    log "公证并装订完成"
fi

# ---------------------------------------------------------------------------
# 5. 打包：zip / dmg
# ---------------------------------------------------------------------------
ZIP_PATH="$OUT_DIR/$APP_NAME-macOS-arm64.zip"
DMG_PATH="$OUT_DIR/$APP_NAME-macOS-arm64.dmg"

if [ "$DO_ZIP" = "1" ]; then
    log "生成 zip：$ZIP_PATH"
    rm -f "$ZIP_PATH"
    ditto -c -k --keepParent "$APP" "$ZIP_PATH" || die "zip 打包失败"
fi

if [ "$DO_DMG" = "1" ]; then
    DMG_ROOT="$BUILD_DIR/dmg-root"
    rm -rf "$DMG_ROOT"
    mkdir -p "$DMG_ROOT"
    ditto "$APP" "$DMG_ROOT/$APP_NAME.app" || die "复制 App 到 dmg 暂存目录失败"
    ln -s /Applications "$DMG_ROOT/Applications"
    if [ -n "$PACK" ]; then
        log "资源包一并打包：$(basename "$PACK")（$(du -h "$PACK" | awk '{print $1}')）"
        cp "$PACK" "$DMG_ROOT/${APP_NAME}资源包.pal98pak" || die "复制资源包失败（磁盘空间是否足够？）"
    fi
    cat > "$DMG_ROOT/使用说明.txt" <<EOF
$APP_NAME · macOS Apple Silicon (arm64)

1. 把「$APP_NAME.app」拖进右侧的「Applications」（应用程序）文件夹。
2. 第一次打开（重要）：本包是 ad-hoc 临时签名，未做 Apple Developer ID 签名与公证。
   从浏览器下载的 dmg 会带 com.apple.quarantine 隔离标记，直接双击会被 Gatekeeper
   拦截并提示「无法验证开发者」。这与 sudo 权限无关，输入密码不会解除拦截。
   请在「终端」执行下面这一条命令（不需要 sudo、不需要密码）：

     xattr -dr com.apple.quarantine "/Applications/$APP_NAME.app"

   执行后双击 App 即可直接运行，之后都不用再处理。
   也可以走图形界面：系统设置 → 隐私与安全性 →「仍要打开」放行一次。
   （若下载的是 zip，用终端 unzip 解压出来的 App 不带隔离标记，可直接打开。）
3. 游戏首次启动会打开导入窗口：点「选择资源包」，选中
   「${APP_NAME}资源包.pal98pak」（或直接把资源包拖进窗口 / 拖到 App 图标上）。
4. 等待导入完成（约 1–3 分钟），完成后自动进入游戏。

游戏数据、高清美术、存档、设置都在：
  ~/Library/Application Support/Pal98HD/
  （game/ 原版游戏文件，hd2d/ 高清美术，save/ 存档与 sdlpal.cfg / sdlpal.log）

如果 dmg 里没有附带资源包：请先按仓库 README 把「美术资源包」和「游戏资源包」
合并成「${APP_NAME}资源包.pal98pak」，再用上面的方式导入。
EOF
    log "生成 dmg：$DMG_PATH"
    rm -f "$DMG_PATH"
    hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_ROOT" -ov -format UDZO "$DMG_PATH" >/dev/null \
        || die "hdiutil 创建 dmg 失败"
fi

CHECKSUM_FILE="$OUT_DIR/SHA256SUMS.txt"
if [ "$DO_ZIP" = "1" ] || [ "$DO_DMG" = "1" ]; then
    : > "$CHECKSUM_FILE.tmp"
    if [ "$DO_ZIP" = "1" ]; then
        ( cd "$OUT_DIR" && shasum -a 256 "$(basename "$ZIP_PATH")" >> "$CHECKSUM_FILE.tmp" )
    fi
    if [ "$DO_DMG" = "1" ]; then
        ( cd "$OUT_DIR" && shasum -a 256 "$(basename "$DMG_PATH")" >> "$CHECKSUM_FILE.tmp" )
    fi
    mv "$CHECKSUM_FILE.tmp" "$CHECKSUM_FILE"
fi

# ---------------------------------------------------------------------------
# 6. 结果汇总
# ---------------------------------------------------------------------------
echo
log "构建完成 ✔"
echo "  App 架构   : ${EXE_ARCHS}（最低 macOS ${MIN_MACOS}）"
echo "  App 暂存   : $APP"
if [ "$DO_ZIP" = "1" ] && [ -f "$ZIP_PATH" ]; then
    printf '  产物       : %s（%s）\n' "$ZIP_PATH" "$(du -h "$ZIP_PATH" | awk '{print $1}')"
fi
if [ "$DO_DMG" = "1" ] && [ -f "$DMG_PATH" ]; then
    printf '  产物       : %s（%s）\n' "$DMG_PATH" "$(du -h "$DMG_PATH" | awk '{print $1}')"
fi
if [ -f "$CHECKSUM_FILE" ]; then
    echo "  校验和     : $CHECKSUM_FILE"
fi
echo
echo "在 Apple Silicon Mac 上首次运行（未经公证时）如被 Gatekeeper 拦截："
echo "  xattr -dr com.apple.quarantine \"/Applications/${APP_NAME}.app\""
echo "  （不需要 sudo；提示输入密码与 Gatekeeper 限制无关。也可在 系统设置 → 隐私与安全性 点「仍要打开」）"
echo "首次启动会要求导入「${APP_NAME}资源包.pal98pak」，导入后即可开始游戏。"
