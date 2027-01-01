# 仙剑奇侠传 98 柔情版 · 高清重制

《仙剑奇侠传》98 柔情版的爱好者高清重制。地图、人物、界面、过场全部换成高清，能在 iPhone、iPad、安卓、鸿蒙、Mac 和 Windows 上玩，有触屏和手柄操作。引擎基于开源项目 [SDLPAL](https://github.com/sdlpal/sdlpal)。

*A fan-made HD remaster of The Legend of Sword and Fairy (PAL98), built on SDLPAL. SDLPAL's own README follows below.*

> 非商业的爱好者作品，与大宇资讯（SoftStar）无关，未获其授权。仓库里没有原版的数据、图片和音乐。喜欢这个游戏，请在 [Steam](https://store.steampowered.com/app/1546570/Sword_and_Fairy/) 购买正版。

## 下载资源包

仓库里只有代码。要玩起来，还需要两个资源包，**两个都要**：

<!-- 网盘地址：把下面表格里的「待填」换成 [下载](链接) 提取码 xxxx -->
| 文件 | 大小 | 百度网盘 | 夸克网盘 |
|---|---|---|---|
| `仙剑98-美术资源包.zip` | 1.49 GB | https://pan.baidu.com/s/1k1xnBAhuf5G9txGG1BmvIA?pwd=q7ub | https://pan.quark.cn/s/eae53a8e7c5e |
| `仙剑98-游戏资源包.zip` | 416 MB | https://pan.baidu.com/s/1k1xnBAhuf5G9txGG1BmvIA?pwd=q7ub | https://pan.quark.cn/s/eae53a8e7c5e |

- **美术资源包**：我们重画的高清地图、人物、头像和界面。
- **游戏资源包**：原版的数据、台词、音乐和过场动画（含处理过的高清过场），版权归大宇资讯。

## 怎么用

**1. 装好游戏。** 以前装过 App 的直接用；没装过的，按下面「编译」自己编一个。

**2. 在电脑上把两个包合成一个 `.pal98pak`**（需要 Python 3，不用装别的）。下载[合并脚本](https://github.com/jhaizhou-ops/pal98-hd/blob/main/pal98hd/merge_packs.py)，和两个包放在同一个文件夹，运行：

```bash
python3 merge_packs.py 仙剑98-美术资源包.zip 仙剑98-游戏资源包.zip 仙剑98高清资源包.pal98pak
```

**3. 导入。**

| 设备 | 做法 |
|---|---|
| iPhone、iPad、安卓、鸿蒙 | 把 `.pal98pak` 传到设备上，打开游戏，点「选择资源包」选中它 |
| Mac | 打开游戏后选中它，或者把它拖到窗口上 |
| Windows | 把它拖到 `sdlpal.exe` 上，或者打开游戏后选中它 |

导入要几十秒到几分钟，完成后自动进游戏，存档不受影响。手机上请先留出 5 GB 以上空间。以前导入过完整资源包的，不用再下。

## 编译

先拉子模块：`git submodule update --init --recursive`。

| 平台 | 做法 |
|---|---|
| Mac | Apple Silicon（arm64）打包：`bash macos/build_macos_arm.sh`，产物在 `dist/`（见 [macos/README.md](https://github.com/jhaizhou-ops/pal98-hd/blob/main/macos/README.md)）；也可以 Xcode 打开 `macos/Pal.xcodeproj` 手动构建，系统要 macOS 13 以上 |
| iPhone、iPad | 在 `ios/SDLPal` 里 `pod install`，再打开 `SDLPal.xcworkspace` |
| 安卓 | 在 `android` 里 `./gradlew assembleRelease` |
| 鸿蒙 | 见 [harmonyos/README.md](https://github.com/jhaizhou-ops/pal98-hd/blob/main/harmonyos/README.md) |
| Windows（64 位） | 先运行 `win32\build_deps.ps1`，再用 Visual Studio 打开 `win32\sdlpal.sln` |

高清部分的做法和踩过的坑记在 [pal98hd/HANDOFF.md](https://github.com/jhaizhou-ops/pal98-hd/blob/main/pal98hd/HANDOFF.md)。

## 许可

代码按 GPLv3 发布，见 [LICENSE](https://github.com/jhaizhou-ops/pal98-hd/blob/main/LICENSE)。资源包不在许可范围内，只供个人非商业使用。

---

以下是上游 SDLPAL 的说明。

# SDLPAL

[![GitHub CI](https://github.com/sdlpal/sdlpal/actions/workflows/linux.yml/badge.svg)](https://github.com/sdlpal/sdlpal/actions)
[![Download](https://api-prd.cloudsmith.io/badges/version/sdlpal/sdlpal/raw/MinGW32/latest/x/?render=true) ](https://cloudsmith.io/~sdlpal/repos/sdlpal/groups)

**SDLPAL** is an SDL-based cross-platform reimplementation of the classic Chinese RPG *Legend of Sword and Fairy* (also known as *PAL*).

[Try the online demo\!](https://sdlpal.github.io/demo/sdlpal.html)

Check the link above for a web-based demo of SDLPAL. It should work on most modern browsers (e.g., Google Chrome, Mozilla Firefox, Safari), though compatibility issues may exist on some platforms. To play, please prepare a ZIP file containing the original game resource data.

## Gitee Mirror (Gitee 镜像)

If you experience difficulties downloading code from GitHub in mainland China, please use our [Gitee mirror](https://gitee.com/sdlpal/sdlpal) (updated hourly).

-----

## License

SDLPAL was originally created by [Wei Mingzhi](https://github.com/weimzh/). It is now maintained by the SDLPAL development team. Please see [AUTHORS](AUTHORS.md) for the full list of contributors.

```text
Copyright (c) 2009-2011, Wei Mingzhi <whistler_wmz@users.sf.net>.
Copyright (c) 2011-2026, SDLPAL development team.
All rights reserved.
```

SDLPAL is distributed under the terms of the **GNU General Public License, version 3**, as published by the [Free Software Foundation](http://www.fsf.org/). See [LICENSE](LICENSE) for details.

Many concepts in this program are based on documents from the [PAL Research Project](https://github.com/palxex/palresearch), and portions of the code are based on work by Baldur and [louyihua](https://github.com/louyihua).

This program makes extensive use of the following libraries:

  * **SDL** / **SDL\_mixer**
  * **libmad**, **libogg** & **libvorbis**, **libopus** & **opusfile**
  * **FLTK**, **TinySoundFont**
  * OPL player from **Adplug**
  * OPL emulation cores from **DOSBOX**, **MAME**, and **Chocolate Doom** projects
  * Audio resampler from **foo\_input\_adplug**
  * AVI player from **FFmpeg**
  * Image decoder from **stb**

This program does **NOT** include any code or data files from the original game, which are proprietary and copyrighted by **SoftStar Inc.**

We recommend purchasing the original game from [Steam](https://store.steampowered.com/app/1546570/Sword_and_Fairy/) to obtain the required data files.

-----

## FAQ

Please refer to the [Wiki](https://github.com/sdlpal/sdlpal/wiki).

-----

## Building the Game

SDLPAL currently supports the following platforms:

  * **Desktop:** Windows (Desktop & UWP), GNU/Linux, and macOS.
  * **Mobile:** Android, iOS, and Windows Phone/Mobile.
  * **Consoles:** 3DS, Wii, PSP, and others (some may not be actively maintained).

For build environment inspiration, you can review our [CI scripts](https://www.google.com/search?q=.travis.yml).

### General Build Steps

1.  **Clone the repository:**
    ```shell
    $ git clone https://github.com/sdlpal/sdlpal.git
    $ cd sdlpal
    ```
2.  **Update submodules:**
    ```shell
    $ git submodule update --init --recursive
    ```
3.  **Follow platform-specific instructions:**

### Windows

  * **Visual Studio:** - For **Desktop**, open `win32/sdlpal.sln` in Visual Studio 2017 or later.
      - For **UWP**, open `winrt/SDLPal.UWP.sln`.
      - For the **HD resource pack** (x64 only), first run `powershell -File win32\build_deps.ps1` (Visual Studio 2022 or later; needs `nasm`, and `meson` / `ninja` from pip). Without it the build has no HD support.
  * **MinGW:**
      - **Windows CMD:** `cd win32 && make -f Makefile.mingw`
      - **MSYS:** `cd win32 && make`
      - **Linux Cross-compile:** `cd win32 && make HOST=i686-w64-mingw32-` (or `x86_64` for 64-bit).

### GNU/Linux or Unix

Run `cd unix && make`. Ensure SDL 2.0 development files are installed. The executable `sdlpal` will be generated in the current directory. By default, it uses FLTK for the launch GUI; to disable this, define `PAL_NO_LAUNCH_UI` in the `Makefile`.

### Linux handhelds (PortMaster)

See [PortMaster installation, data layout and build instructions](../unix/portmaster/README.md) for the optional SDL3 / OpenGL ES 3.0 build.

### macOS

Open `macos/Pal.xcodeproj` with Xcode and build (SDL is built from the `3rd/SDL` submodule). Requires macOS 13 or later; both Apple silicon and Intel are supported.

For a self-contained Apple Silicon (arm64) package (`.app` + `.dmg` / `.zip`), run `bash macos/build_macos_arm.sh` on macOS. It forces `ARCHS=arm64`, assembles `仙剑98高清.app` with the bundled `SDL3.framework` and installer background, verifies the architecture and signature, and writes the artifacts to `dist/`. Pass `--pack <file>.pal98pak` to include the resource pack in the dmg; see `macos/README.md` for signing/notarization and troubleshooting.

On first launch the app asks for the HD resource pack (`.pal98pak`): pick it, drop it on the window, or double-click it in Finder. Game files, HD art and saves live in `~/Library/Application Support/Pal98HD` (`game/`, `hd2d/`, `save/`).

### iOS

Install dependencies via CocoaPods, then open `ios/SDLPal/SDLPal.xcworkspace` in Xcode.

```shell
$ cd iOS/SDLPAL
$ pod install
```

### Android

Open the `android` directory in **Android Studio** and select `Make Project`.

  * **Note:** `android/app/src/main/java/org/libsdl/app` is a symlink. Ensure your Git client handles symbolic links correctly.
  * **Tip:** On Windows, keep the repository path short (e.g., at the drive root) to avoid path length issues.

-----

## Running the Game

Resource files are not included. You must copy the original game data files into a directory, place the built SDLPAL executable in that same directory, and then run it.

**Important:** On case-sensitive filesystems (like Linux/macOS), ensure all game data filenames are in **lower-case**.

### MIDI Support

MIDI support varies by platform. It is officially supported on **Windows, Android, iOS, and macOS**. GNU/Linux support is preliminary and requires the `timidity` package. Other platforms do not currently support MIDI.

-----

## Configuration

SDLPAL supports various versions of the original game through configuration.

1.  **GUI:** On the first launch, a configuration window will appear. You can access it later via the in-game menu or after a crash. (Currently unavailable on macOS).
2.  **Manual:** Create a `sdlpal.cfg` file in the game directory. Refer to [sdlpal.cfg.example](sdlpal.cfg.example) for the format.

-----

## Contributing & Issues

  * **Issues:** Report bugs via GitHub Issues in English or Chinese.
  * **Contributions:** PRs are welcome\! Code must be licensed under the GPL. To maintain code quality, please include **unit tests** for new features. See the [testing guide](https://github.com/sdlpal/sdlpal/tree/master/tests) for details.
