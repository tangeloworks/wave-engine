-- pick a project by folder name here
-- if it is missing, the launcher picks the first available project in alphabetical order
local selected_project = nil

local function project_config_path(name)
    return "projects/" .. name .. "/config.lua"
end

local function project_exists(name)
    if type(name) ~= "string" or not name:match("^[%w_-]+$") then
        return false
    end

    local path = project_config_path(name)
    if not love.filesystem.getInfo(path, "file") then
        return false
    end
    return love.filesystem.getRealDirectory(path) ~= love.filesystem.getSaveDirectory()
end

local function first_project()
    local names = love.filesystem.getDirectoryItems("projects") or {}
    table.sort(names)
    for _, name in ipairs(names) do
        if project_exists(name) then
            return name
        end
    end
end

if not project_exists(selected_project) then
    selected_project = first_project()
end

if not selected_project then
    function love.conf(t)
        t.version = "11.5"
        t.identity = "wave-engine"
        t.window.title = "Wave Engine"
        t.window.width, t.window.height = 640, 300
        t.window.highdpi = true
        t.modules.audio = false
        t.audio.mic = false
    end
    return
end

_G.WAVE_PROJECT_NAME = selected_project

local project = require("projects/" .. selected_project .. "/config")
assert(type(project) == "table", "project configuration must return a table")

function love.conf(t)
    local assets = project.assets or {}
    local engine_icon = "engine/assets/img/iconimg.png"

    t.version = "11.5"
    t.console = false
    t.identity = project.identity or selected_project
    t.externalstorage = false
    t.gammacorrect = project.gammacorrect ~= false
    t.audio.mic = false

    t.window.title = project.title or selected_project
    -- every project can provide its own icon, while the engine asset pack
    -- supplies a real default instead of leaving platform packaging iconless
    t.window.icon = assets.icon
        or (love.filesystem.getInfo(engine_icon, "file") and engine_icon or nil)
    require("engine/runtime/window").configure(t.window, project)
end
