-- LÖVE Potion 3.0.2 drives a separate render pass per screen and dispatches
-- controllers already attached at launch. Install the Switch/console compat
-- layer and error handler first so startup failures always render on screen.
require("engine/compat_lovepotion")

local run = love.run
local name = require("wave_project")
local project = require("projects/" .. name .. "/config")
local graphics = love.graphics

-- A console owns a fixed framebuffer size; align project defaults to it.
local width, height = graphics.getDimensions()
if width and height and width > 0 and height > 0 then
    project.settings = project.settings or {}
    project.settings.resolution = ("%dx%d"):format(width, height)
    project.settings.vsync = true
    project.settings.rate = -1
    if type(project.window) == "table" then
        project.window.width = width
        project.window.height = height
    end
end
project.use_ui_editor = false

local program = require("engine").start(name)
love.run = run
return program
