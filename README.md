# wave-engine

[live docs and api reference](https://tangeloworks.github.io/wave-engine/) · [local docs](docs/index.html) · [nintendo switch guide](docs/lovepotion.md) · [playable showcases](https://github.com/tangeloworks/wave-showcases)

i built wave-engine on top of LÖVE 11.5 because every time i started a new game or small desktop tool in LÖVE i ended up rewriting the exact same stuff. things like a consistent update and draw loop, saved settings, UI layout, rich text with font fallbacks, audio channels and keyboard/gamepad rebinding. eventually i got tired of copying those files between folders and pulled everything into one shared engine that my projects can pin as a submodule.

out of the box it is made for 2D games and desktop apps. if a project needs 3D there is also an optional RBX renderer and rigid-body physics stack built in, and it only loads when you actually require it so 2D projects dont pay any startup cost for it.

it is still pre-1.0 so things can shift around while i keep building games with it. Windows on LÖVE 11.5 is the main setup i test on.

## screenshots

the playable 2D and 3D example projects live in [tangeloworks/wave-showcases](https://github.com/tangeloworks/wave-showcases) instead of here. keeping them separate means updating the engine submodule in a real game wont pull megabytes of demo assets into your repo. these screenshots stay in `media/` so you can still see what it looks like.

| 2D showcase | UI editor |
| --- | --- |
| ![Top-down shooter built with wave-engine](media/showcase2d.webp) | ![Built-in UI editor with hierarchy, properties and preview](media/ui-editor.webp) |
| room shooter with animated sprites, generated audio and input prompts | drag and drop layout editor with guides, preview sizes and Lua export |

| font rendering | rich text and markup |
| --- | --- |
| ![Scrambled Eggs Bold font with Latin accents and Arabic fallback](media/font-rendering.webp) | ![Rich text with colors, outlines and animated glyph effects](media/text-markup.webp) |
| custom fonts, Latin accents and built-in Arabic and CJK fallbacks | inline colors, outlines, images, shaders and per-glyph text animations |

## what is in it

- **project runtime**: plain `config.lua` window/settings table, `start`/`update`/`draw`/`resize`/`quit` callbacks and named pipeline stages
- **UI and editor**: `Element`, `Text` and `Image` trees with scale+offset layout, anchors, clipping, scrolling, pointer/touch events, a pause/settings menu and an optional visual UI editor that exports Lua
- **fonts, markup and localization**: cached fonts with Arabic and Noto Sans CJK JP fallbacks, angle-bracket rich text tags (`<color>`, `<wave>`, `<rainbow>`, `<shader>`, `<img>`), typewriter reveals and a 16-language catalog helper
- **input and audio**: keyboard, mouse, gamepad and touch actions with an in-game F6 rebind screen, mouse look capture, rumble, music/sfx channels and a tiny built-in sound synthesizer
- **optional 3D RBX stack**: parts, materials, shadows, rigid-body physics, raycasts, touch helpers, character/follow-camera controllers and `.rbxl`/`.rbxlx` place loading
- **optional networking**: ENet client/server wrapper under `engine/networking`
- **packaging and ports**: standalone `.love` builds for desktop and Love2D Studio on iOS, plus Nintendo Switch support via LÖVE Potion 3.0.2

## getting started

grab [LÖVE 11.5](https://love2d.org/) first, then clone the repo and run it.

```sh
git clone --depth 1 https://github.com/tangeloworks/wave-engine.git
cd wave-engine
love .
```

on Windows you can run `lovec.exe` from PowerShell if you want to see console prints and errors:

```powershell
& 'C:\Program Files\LOVE\lovec.exe' .
```

an empty checkout opens a quick setup screen until you add a folder under `projects/`.

## trying the showcases

clone [wave-showcases](https://github.com/tangeloworks/wave-showcases), init its shallow engine submodule and launch either the 2D or 3D project:

```sh
git clone --recurse-submodules --shallow-submodules https://github.com/tangeloworks/wave-showcases.git
cd wave-showcases
love .                            # 2D showcase
WAVE_PROJECT=showcase3d love .    # 3D showcase on Linux / macOS
```

on Windows PowerShell for the 3D sandbox:

```powershell
$env:WAVE_PROJECT = "showcase3d"
lovec .
Remove-Item Env:WAVE_PROJECT
```

in `projects/showcase2d/config.lua` you can switch `demo` between `"game"`, `"fonts"`, `"markup"` and `"editor"` to try the font gallery, text effects or built-in UI editor.

## making a project

a project is just a folder under `projects/<id>/` with `config.lua` and `main.lua`. `conf.lua` reads `config.lua` before LÖVE starts its modules, so keep it a plain Lua table.

`projects/mygame/config.lua`:

```lua
return {
    id = "mygame",
    title = "My Game",
    identity = "my-game",
    minimum_size = "480x320",
    settings = { resolution = "1280x720", vsync = true },
    background_color = { 0.06, 0.08, 0.12, 1 },
    assets = {
        image_roots = { "projects/mygame/assets/images" },
        font_roots = { "projects/mygame/assets/fonts" },
        audio = "projects/mygame/assets/audio",
    },
}
```

`projects/mygame/main.lua`:

```lua
local project = require("projects/mygame/config")

function project.start(program)
    project.button = Text {
        text = "Click me", font = "Poppins-Regular", fontSize = 28,
        position = { scale = vec2(0.5, 0.5) },
        anchor = { scale = vec2(0.5, 0.5) },
        size = { offset = vec2(240, 72) },
        show_fill = true, fill_color = { 0.12, 0.40, 0.58, 1 },
        mousecheck = true,
        on_mouse_clicked = function(self, button)
            if button == 1 then self:setText("Hello!") end
        end,
    }
end

function project.draw(program)
    project.button:draw()
end

return project
```

set `selected_project = "mygame"` in `conf.lua` and run `love .`. the engine sets up `G`, `Element`, `Text`, `Image`, `vec2`, `input_mgr`, `audio`, `timers` and `CFG` before calling `project.start(program)`.

for bigger games you can split updates and draws into named pipeline stages instead of stuffing everything into one function:

```lua
G.pipeline:register("update", "sim", function(dt)
    -- simulation code
end, { priority = 2, after = "INIT" })

G.pipeline:register("draw", "hud", function()
    project.button:draw()
end, { phase = "interface", priority = 30 })
```

## using wave-engine as a submodule

most of my own games live in their own repos and pin wave-engine under `vendor/wave-engine`:

```sh
git submodule add --depth 1 https://github.com/tangeloworks/wave-engine.git vendor/wave-engine
git config -f .gitmodules submodule.vendor/wave-engine.shallow true
git add .gitmodules vendor/wave-engine
```

then point your repo's `conf.lua` at `vendor/wave-engine/engine/runtime/window` and start the engine from `main.lua`:

```lua
local wave = require("vendor/wave-engine/bootstrap")
return wave.run({
    id = "my-game",
    start = function(program) end,
    draw = function(program) end,
})
```

if you already use the `projects/<name>/` folder layout, call `wave.start("<name>")` in `main.lua` instead.

## shared icons

the repo includes Doodle and dooicons SVGs under `engine/assets/icons/`. to generate the 96x96 PNGs LÖVE can load, run this once on desktop:

```sh
python -m pip install resvg-py==0.5.0
python tools/build_icons.py
```

then load them with `Image { source = "icons/doodle/home.png" }` or `Image { source = "icons/dooicons-stroke/heart.png" }`.

## 3D RBX quick example

if you want 3D, require `engine/graphics/rbx` inside `project.start`:

```lua
local rbx = require("engine/graphics/rbx")
local world = assert(rbx.new({
    quality = "balanced",
    simulate_physics = true,
    physics_rate = 60,
}))
local V = rbx.Vector3

world.Instance.new("Part", {
    Parent = world.Workspace, Anchored = true,
    Size = V.new(40, 2, 40), Position = V.new(0, -1, 0),
    Material = "Concrete", Color = rbx.Color3.new(0.4, 0.6, 0.7),
})
world.Instance.new("Part", {
    Parent = world.Workspace, Shape = "Ball", Anchored = false,
    Size = V.new(2, 2, 2), Position = V.new(0, 8, 0),
})

local cam = world.Workspace.CurrentCamera
cam.CameraType = rbx.Enum.CameraType.Scriptable
cam.CFrame = rbx.CFrame.lookAt(V.new(0, 10, 24), V.new(0, 2, 0))

G.pipeline:register("update", "world", function(dt) world:update(dt) end, { priority = 2, after = "INIT" })
G.pipeline:register("draw", "world", function() world:draw() end, { phase = "content", priority = 50 })
project.world = world -- call project.world:Destroy() in project.quit
```

parts are anchored by default. connect deterministic character movement to `world.RunService.FixedHeartbeat` and read `world:get_physics_alpha()` for smooth visual interpolation. check the [creator docs](https://tangeloworks.github.io/wave-engine/#rbx) for `.rbxl` loading, materials, raycasts and character controllers.

## iOS (Love2D Studio) and Nintendo Switch

**iOS**: Love2D Studio cant update git submodules on boot, so you have two easy options. you can pack a self-contained `.love` file on desktop and import it via Files:

```sh
python tools/package_love.py ../wave-projects/mygame
```

or if you clone projects on iOS with Working Copy, check out the project's `wave-packed` branch where `vendor/wave-engine` is committed as regular files with no submodule required.

**Nintendo Switch**: wave-engine ships a built-in LÖVE Potion 3.0.2 compatibility layer (`engine/compat_lovepotion.lua`), so both copying a project straight into `sdmc:/switch/lovepotion/game/` and building a dedicated fused `.nro` work without desktop API crashes:

```powershell
python tools/package_lovepotion.py ../wave-projects/cardgame --runtime "$HOME/Downloads/Nintendo.Switch-8c7140b.zip"
```

2D projects run natively on Switch. 3D RBX scenes need desktop shaders and depth buffers, so they show a clean on-screen error message instead of crashing silently. launch homebrew using **Title Takeover** mode (hold R while opening a game), because LÖVE Potion 3.0.2 rejects Applet Mode. full details are in [docs/lovepotion.md](docs/lovepotion.md).

## docs, contributing and license

browse the full guide and API index at [tangeloworks.github.io/wave-engine](https://tangeloworks.github.io/wave-engine/) or open [docs/index.html](docs/index.html) locally.

bug reports and small focused PRs are always welcome, see [CONTRIBUTING.md](CONTRIBUTING.md). wave-engine's own code is [MIT licensed](LICENSE), and bundled fonts, icons and third-party libraries keep their original licenses in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
