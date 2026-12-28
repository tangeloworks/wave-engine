-- LÖVE Potion 3.0.2 drives a separate render pass per screen and dispatches
-- controllers already attached at launch. Keep its loop and Wave's callbacks.
local run = love.run
local name = require("wave_project")
local project = require("projects/" .. name .. "/config")
local graphics = love.graphics
local dual_screen = love._console == "3DS"
if dual_screen then graphics.set3D(false) end

-- A console only exposes its current framebuffer size.
local width, height = graphics.getDimensions()
project.settings = project.settings or {}
project.settings.resolution = ("%dx%d"):format(width, height)
project.settings.vsync = true
project.settings.rate = -1
project.use_ui_editor = false

local function density() return 1 end
local function no_cursor() end
local function reset_only(mode)
    assert(mode == nil, "LÖVE Potion does not support runtime shaders or stencil tests")
end
graphics.getDPIScale = graphics.getDPIScale or density
love.window.getDPIScale = love.window.getDPIScale or density
graphics.getSystemLimits = graphics.getSystemLimits or function()
    return { texturesize = dual_screen and 1024 or 4096 }
end
graphics.newText = graphics.newText or graphics.newTextBatch
graphics.getShader = graphics.getShader or function() return nil end
graphics.setShader = graphics.setShader or reset_only
graphics.setStencilTest = graphics.setStencilTest or reset_only
graphics.setDepthMode = graphics.setDepthMode or function(mode, write)
    assert((mode == nil or mode == "always") and not write, "LÖVE Potion requires a 2D project")
end
if not graphics.getStackDepth then
    local push, pop, depth = graphics.push, graphics.pop, 0
    function graphics.push(...)
        push(...)
        depth = depth + 1
    end
    function graphics.pop()
        pop()
        depth = depth - 1
    end
    function graphics.getStackDepth() return depth end
end

-- The desktop pointer stays outside the viewport. Gamepad and touch events
-- still flow through the engine's ordinary input handlers.
love.mouse = love.mouse or {
    getSystemCursor = no_cursor,
    getPosition = function() return -1, -1 end,
}
love.keyboard.setKeyRepeat = love.keyboard.setKeyRepeat or no_cursor

-- Console joysticks report native names without SDL mapping strings.
local guesser = require("engine/services/oss/gamepadguesser")
function guesser.getJoystickName(joystick) return joystick:getName() end

local program = require("engine").start(name)
love.run = run
input_mgr.state.keyboard_available = false
if dual_screen then
    local draw = love.draw
    function love.draw(screen)
        if screen ~= "bottom" then draw() end
    end
end
return program
