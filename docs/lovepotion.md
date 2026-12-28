# wave-engine on Nintendo Switch

you can run native 2D wave-engine projects on Nintendo Switch homebrew using [LÖVE Potion 3.0.2](https://github.com/lovebrew/lovepotion/releases/tag/3.0.2).

wave-engine includes a built-in compatibility layer (`engine/compat_lovepotion.lua`) that loads automatically whenever `love._console` is present. that means both ways of running a game on Switch work out of the box:

1. **dedicated fused `.nro` build** built with `tools/package_lovepotion.py`
2. **direct game folder import** placed into `sdmc:/switch/lovepotion/game/` alongside the official LÖVE Potion NRO

## building a dedicated .nro

you need Python 3.9+, Git and the official `Nintendo.Switch-8c7140b.zip` archive from the [LÖVE Potion 3.0.2 release](https://github.com/lovebrew/lovepotion/releases/tag/3.0.2). keep that file zipped.

run this from the `wave-engine` folder in PowerShell:

```powershell
$runtime = "$HOME/Downloads/Nintendo.Switch-8c7140b.zip"
python tools/package_lovepotion.py ../wave-projects/cardgame --runtime $runtime
```

you can pass multiple projects in one command, or pass `showcase2d` / `showcase3d` if you have `../wave-showcases` next to `wave-engine`:

```powershell
python tools/package_lovepotion.py showcase2d ../wave-projects/cardgame ../wave-projects/drbk --runtime $runtime
```

the packager reads tracked files from each project plus your current `wave-engine` checkout (so a project's submodule doesnt even need to be initialized). if a project uses shared icons, run `python tools/build_icons.py` once first.

output `.nro` files land in `../dist/lovepotion/<name>.nro`, or wherever you point `--output-dir`.

## running on your Switch

1. copy `<name>.nro` into its own folder on your SD card, like `sdmc:/switch/cardgame/cardgame.nro`
2. open the Homebrew Menu using **Title Takeover** (hold **R** while launching any installed Switch game). do **not** launch from the Album (Applet Mode) because LÖVE Potion 3.0.2 rejects Applet Mode on startup
3. launch your `.nro` from the Homebrew Menu

after the compatibility layer loads, Lua failures are saved in `errors/` under the game's save directory. scroll the error screen with the D-pad and press **+** or **B** to exit.

if Horizon closes the software before the error screen or a log appears, try the untouched LÖVE Potion release first in Title Takeover mode. with an empty `game/` folder it should show LÖVE Potion's no-game screen. a failure there happens before wave-engine's Lua code can report it.

## what works and what doesnt

- **Lua 5.1**: LÖVE Potion runs PUC Lua 5.1, not LuaJIT. avoid `ffi`, `bit` and `goto` in gameplay code. wave-engine's serializer already handles Lua 5.1 safely.
- **2D projects**: native 2D rendering, `Element`/`Text`/`Image` UI, cached fonts, localization, audio channels and gamepad/touch input all work through the compat layer.
- **3D RBX projects**: LÖVE Potion 3.0.2 does not expose runtime GLSL shaders, depth modes, stencil tests or custom 3D mesh instancing. if you package and launch a 3D RBX project on Switch, it will display a clear message explaining that 3D RBX needs desktop LÖVE instead of crashing silently.
- **audio and display**: Switch owns the screen size (1280x720 handheld / 1920x1080 docked), so wave-engine matches the console framebuffer automatically. LÖVE Potion does not support pitch shifting or OpenAL 3D positioning, so sounds play at normal pitch with distance-based volume attenuation.
- **input**: make sure every gameplay and menu action has a gamepad or touch binding since there is no desktop keyboard or mouse cursor.
