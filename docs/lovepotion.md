# Wave Engine on Nintendo Switch

Build experimental native 2D games for homebrew with
[LÖVE Potion 3.0.2](https://github.com/lovebrew/lovepotion/releases/tag/3.0.2).

## Build

Install Python 3.9+ and Git. Download `Nintendo.Switch-8c7140b.zip` from the
release above and keep it zipped. Run these commands from the engine checkout
in PowerShell.

```powershell
$runtime = "$HOME/Downloads/Nintendo.Switch-8c7140b.zip"
python tools/package_lovepotion.py ../wave-projects/cardgame --runtime $runtime
```

Replace the path with your game checkout. Its directory name must match the
project ID in `projects/<name>/config.lua`. Include
`projects/<name>/main.lua`. If you have a sibling `wave-showcases` checkout,
pass `showcase2d` instead of a path to package that example.

The packager reads the working copies of Git-tracked files. Add the assets
you want to include and run `python tools/build_icons.py` if the project
uses shared icons. The packager takes engine files from the current engine
checkout, so the game's engine submodule can be uninitialized.

Builds go to `../dist/lovepotion/<name>.nro` for a direct engine checkout.
Set `--output-dir` to use a different folder. The packager checks the
runtime and appends the game with
[LÖVEBrew's fusion format](https://lovebrew.org/getting-started/get-lovepotion).
The resulting file retains the runtime's title and icon. Anyone with the
build can read the game files.

## Run on hardware

Copy the `.nro` into its own folder under `sdmc:/switch/` and launch it
from the Homebrew Menu. Check movement, input, audio, pause, resume, and
save/load in handheld and docked modes. A successful build does not verify
console rendering, audio or memory use.

## Porting constraints

- Use Lua 5.1. Avoid LuaJIT FFI, native desktop extensions and `goto`.
- Use `platform.is_lovepotion` for alternatives to desktop-only features.
  Provide gamepad or touch input for every action. The console supplies the
  display size.
- The [graphics bindings](https://github.com/lovebrew/lovepotion/blob/3.0.2/source/modules/graphics/wrap_graphics.cpp)
  lack runtime GLSL, stencil tests and the RBX renderer's depth and instancing
  APIs. Use native 2D drawing. Shader post-processing stays off.
- The [audio API](https://github.com/lovebrew/lovepotion/blob/3.0.2/source/objects/source/wrap_source.cpp)
  lacks pitch and OpenAL positioning. Sounds play at normal pitch and Wave
  adjusts volume for distance. Give each game a distinct project identity.
