-- Keep conf.lua error-free so LÖVE Potion always initializes graphics before
-- main.lua runs; any project config errors are reported on the console error screen.
local ok_name, name = pcall(require, "wave_project")
if not ok_name or type(name) ~= "string" then name = "wave" end

local ok_proj, project = pcall(require, "projects/" .. name .. "/config")
if not ok_proj or type(project) ~= "table" then project = {} end

function love.conf(t)
    local id = project.identity
    if not id or id == "" or id == "program" then
        id = "wave-" .. name
    end
    t.identity = id
    t.window.title = project.title or name
    t.window.width, t.window.height = 1280, 720
    if love._console == "3DS" then
        t.window.width, t.window.height = 400, 240
    end
    t.window.vsync = 1
end
