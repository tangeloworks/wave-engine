local name = require("wave_project")
local project = require("projects/" .. name .. "/config")

function love.conf(t)
    t.identity = project.identity or name
    t.window.title = project.title or name
    t.window.width, t.window.height = 1280, 720
    if love._console == "3DS" then t.window.width, t.window.height = 400, 240 end
    t.window.vsync = 1
end
