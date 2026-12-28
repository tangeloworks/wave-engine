-- Plain data only. conf.lua runs before graphics and the settings store exist.
local Window = {}

local function dimensions(value)
    local width, height = value:match("^(%d+)x(%d+)$")
    width, height = tonumber(width), tonumber(height)
    assert(width and height and width > 0 and height > 0 and width <= 16384 and height <= 16384,
        "expected a window size from 1x1 to 16384x16384")
    return width, height
end

function Window.resolve(project)
    local settings = project.settings or {}
    local window = {}
    for key, value in pairs(project.window or {}) do window[key] = value end
    -- Legacy dimensions can specify a design resolution distinct from the
    -- player's window. Preserve those when explicitly provided.
    if settings.resolution and settings.resolution ~= "native" then
        local width, height = dimensions(settings.resolution)
        window.width = window.width or width
        window.height = window.height or height
    end
    if settings.vsync ~= nil then window.vsync = settings.vsync and 1 or 0 end
    if project.minimum_size then
        window.minwidth, window.minheight = dimensions(project.minimum_size)
    end
    if not project.window then window.highdpi = true end
    -- Console runtimes own a fixed framebuffer; match it so base_resolution
    -- and aspect-ratio canvases align with the console screen instead of legacy desktop sizes
    if love and love._console ~= nil and love.graphics and love.graphics.getDimensions then
        local cw, ch = love.graphics.getDimensions()
        if cw and ch and cw > 0 and ch > 0 then
            window.width, window.height = cw, ch
        end
    end
    return window
end

function Window.configure(target, project)
    local window = Window.resolve(project)
    target.width, target.height = window.width or 960, window.height or 600
    target.minwidth, target.minheight = window.minwidth or 1, window.minheight or 1
    target.resizable = window.resizable ~= false
    target.depth, target.stencil = window.depth or 24, window.stencil or 8
    target.msaa = window.msaa or 0
    target.highdpi = window.highdpi == true
    target.usedpiscale = window.usedpiscale ~= false
    target.vsync = window.vsync == nil and 1 or window.vsync
end

return Window
