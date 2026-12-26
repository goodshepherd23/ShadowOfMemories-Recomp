# Shadow of Memories: PC port (static recompilation)

A native Windows build of the original Xbox game **Shadow of Memories**
(Konami / KCE Tokyo, 2001–2002; *Shadow of Destiny* in North America). It is
made with [xboxrecomp](https://github.com/sp00nznet/xboxrecomp), which
translates the game's x86 code to C and compiles it for x64. It is not an
emulator.

**This repository contains no game files and no game code.** You need a disc
image made from your own copy of the game. The setup script unpacks it,
generates the C code and builds the game, all on your PC.

## Supported disc

| | |
|---|---|
| Title | Shadow of Memories (Europe) (En,Fr,De,Es,It), Xbox |
| Title ID | 4B4E000E (XDK 4627) |
| Image | full disc ISO (Redump layout) |
| SHA-256 | `df3853ce7ee4b65ac21aa934985358d154fba122a916f2df1bdc882661220e50` |

The setup script refuses any other image unless you pass `-AnyDisc`. Other
regions and revisions are untested.

## Building

You need Git, Python 3.10 or later, and Visual Studio 2022 or later with the
**Desktop development with C++** workload (it includes CMake and Ninja).

```powershell
git clone https://github.com/goodshepherd23/ShadowOfMemories-Recomp.git
cd ShadowOfMemories-Recomp
powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 -Disc "D:\path\to\Shadow of Memories.iso"
```

The script:

1. checks the disc image's SHA-256
2. clones xboxrecomp v0.19.0 into `xboxrecomp\`, then applies the Direct3D 11
   renderer patch from the
   [Enter the Matrix recomp](https://github.com/jeremybris/enter-the-matrix-recomp)
   (downloaded from that project at a pinned commit; it is not included here)
   and this port's own patch, `patches\xboxrecomp-som.patch`
3. unpacks the disc into `game\`
4. translates `default.xbe` to C in `port\src\recomp\gen\`
5. builds `port\build\ShadowOfMemories.exe`
6. puts the exe and the game files in `out\`

Run `out\ShadowOfMemories.exe`. Keep the `game` folder beside it.

## Playing

F11 or Alt+Enter switches between a window and borderless full screen. Saves
go to a `saves` folder beside the exe. Logs are written beside the exe as
`som.log` and `xbox_kernel.log`.

An Xbox-style (XInput) controller works. It is ignored while another window is
in front; set the environment variable `RECOMP_PAD_BACKGROUND=1` to keep it
active in the background. The keyboard also works as a
controller:

| Controller | Keyboard |
|---|---|
| Left stick (move) | W A S D, or keypad 8 4 2 6 |
| Right stick (camera) | I J K L |
| A / B / X / Y | Z / X / C / V |
| Left / right trigger | 1 / 3 |
| White / Black | Q / E |
| D-pad | arrow keys |
| START / BACK | Enter / Backspace |
| Stick clicks | Left Shift / Left Ctrl |

## Status

Tested on Windows 11: the intro movie, title and option menus, the load
screen, and the prologue from Café Sonne into the town. The game runs at its
normal 30 fps, and busy wide shots drop to about 20–25 fps.

Not yet verified: saving and loading a save, and chapters after the
prologue.

Known issues:

- A thin coloured line can show at the edge of the letterboxed picture.

## What's in this repository

| Path | What it is |
|---|---|
| `seeds.json` | Function starts the disassembler misses, and `not_function` marks for false starts. The false starts are bytes of the animation tables inside `.text` that decode as calls. |
| `port/` | The game project: CMake file, entry point (`main.c`), and hand-written replacements for a few recompiled functions (`som_overrides.c`, `recomp_manual.c`). |
| `patches/xboxrecomp-som.patch` | Changes to xboxrecomp (applied after the Enter the Matrix patch): per-batch triangle setup for the GPU path, readback limited to the screen buffers, window handling, and ignoring the controller in the background. |
| `scripts/setup.ps1` | Builds everything from your disc image. |

## AI use

goodshepherd23 directed this port, and compiled and tested the builds. Claude
(Anthropic) was used for much of the code, including the rendering patch, the
port code and the setup scripts. The game code itself is translated from the
original by xboxrecomp, not written by AI.

## Credits and licences

- [xboxrecomp](https://github.com/sp00nznet/xboxrecomp) by sp00nz: MIT, with
  parts from xemu under LGPL-2.1 (see `licenses/`).
- The Direct3D 11 renderer patch from
  [enter-the-matrix-recomp](https://github.com/jeremybris/enter-the-matrix-recomp)
  by jeremybris. That project states no licence, so its patch is not copied
  here: the setup script downloads it from that project.
- This repository's own files: MIT (see `LICENSE`).
- Shadow of Memories © 2001–2002 Konami / KCE Tokyo. This project is not
  affiliated with or endorsed by Konami. No game data is distributed.
