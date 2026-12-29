# Wine on Apple Silicon: old DirectX 8 games in fullscreen

Notes from getting **Syberia 2** (GOG, Windows version, Direct3D 8, 800x600)
to run fullscreen on an Apple Silicon Mac with this branch of Wine. Other old
low-resolution Direct3D games should behave the same way.

Tested on macOS 27.3, Apple M5, Wine 12.0-rc3 (x86_64 under Rosetta, wow64).

## What this branch changes

| Commit | Needed for the game? | Purpose |
|---|---|---|
| `winemac: Preserve the GL viewport and scissor box when re-selecting a view.` | **yes** | Without it, the intro videos are zoomed by about 1.6x and cropped in fullscreen |
| `win32u: Enable host Vulkan portability enumeration.` | no | Needed for MoltenVK (DXVK / Vulkan) |
| `ci: Add macOS build workflow.` | no | GitHub Actions build |

### The fix

With `EmulateModeset`, Wine fakes the 800x600 mode. It resizes the window view
to the scaled monitor size (1275x956 on a 1470x956 display) while the game
renders into an 800x600 framebuffer. When the GL context is selected for the
resized view again, macOS resets the context viewport and scissor box to the
view size, even though the context is current. wined3d still has the old
viewport cached, so it never sets it again, and every frame is drawn
zoomed and cropped. The menu isn't affected because it changes the viewport
every frame.

The patch saves `GL_VIEWPORT` and `GL_SCISSOR_BOX` before the view is selected
and restores them afterwards (in `macdrv_context_activate()`). Upstream bug:
https://bugs.winehq.org/show_bug.cgi?id=60736. The analysis is posted there.
WineHQ doesn't accept LLM-generated code, so the patch itself was not
submitted upstream.

## Building

Requirements: Xcode command line tools, Homebrew (`bison flex freetype gnutls`),
[llvm-mingw](https://github.com/mstorsjo/llvm-mingw), and the x86_64 dylibs
(FreeType, GnuTLS, MoltenVK). The easiest source of those dylibs is the
`Contents/Resources/wine/lib` folder of a Gcenx Wine build ("Wine Devel.app").

```sh
X86LIBS=".../Wine Devel.app/Contents/Resources/wine/lib" LLVM_MINGW=.../llvm-mingw \
  macos/build-wine.sh . ../build ../install
```

Build notes:
- `ac_cv_func_pipe2=no`: with Xcode 27, configure detects `pipe2`, which makes
  Wine crash (same workaround as Gcenx's macports-wine).
- llvm-mingw is used for the PE side. A mingw-gcc build of wined3d crashed in
  `check_fbo_compat`.
- On macOS 27, configure misreads `otool` output when detecting library
  sonames, so the script fixes up `include/config.h`.
- Wine needs the x86_64 dylibs at runtime through `DYLD_FALLBACK_LIBRARY_PATH`.
  To stop depending on Wine Devel.app, copy only what is needed into a folder
  of your own (22 libraries, about 22 MB) and point `X86LIBS` at it:
  ```sh
  macos/bundle-dylibs.sh ".../Wine Devel.app/Contents/Resources/wine/lib" ../x86libs
  ```
  The script copies `libfreetype.6`, `libgnutls.30`, `libvulkan.1` and
  `libMoltenVK` plus everything they reference through `@loader_path`, and
  adds the unversioned symlinks needed for building.

## Running the game

1. Extract the GOG installer without running it:
   `innoextract -s -g -e setup_*.exe`. The game ends up in `app/`.
2. Create a prefix and enable the emulated mode switch:
   `wine reg add 'HKCU\Software\Wine\X11 Driver' /v EmulateModeset /t REG_SZ /d y /f`.
   The key is named "X11 Driver", but win32u reads it for every display
   driver, including macOS. Without it, the real mode switch failed in our
   tests (black screen with a white corner).
3. Don't use a virtual desktop. It works too, but only in a window.
4. The game renders through wined3d (OpenGL). It doesn't need DXVK.
5. Start the game with `macos/launch-game.sh` (see the example inside it).
   About half of the launches crash during wined3d GL initialisation (page
   fault at `wow64cpu.dll+0x1245`, reading 0x2db5). The 32-bit code
   far-jumps into the 64-bit `unix_call_32to64` thunk, but the CPU stays in
   32-bit mode, so the first RIP-relative instruction
   (`movl cs32_sel(%rip),%edx`) is decoded as an absolute read. The same jump
   succeeds thousands of times before this, so it looks like an intermittent
   Rosetta problem rather than a Wine logic bug. Disabling CSMT makes no
   difference, and official Gcenx builds crash the same way. The script
   retries at once when Wine exits, and after 12 s when it hangs.

---
Written with the help of an AI assistant.
