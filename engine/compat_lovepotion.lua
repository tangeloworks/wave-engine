-- LÖVE Potion (Switch / 3DS / Wii U) compatibility layer and startup error screen.
-- Loaded automatically when love._console is present so both fused .nro builds
-- and direct /switch/lovepotion/game/ folder launches work without crashing.

local compat = {}
local installed = false

local function noop() end
local function always_false() return false end
local function always_true() return true end
local function one() return 1 end

local function install_errorhandler()
    local function console_errorhandler(msg)
        msg = tostring(msg)
        local trace = debug.traceback("", 2) or ""
        local saved_path
        local function save_error()
            if saved_path or not love.filesystem then return end
            local ok, path = pcall(function()
                love.filesystem.createDirectory("errors")
                local stamp = os.date and os.date("%Y%m%d_%H%M%S") or "latest"
                local filename = "errors/wave_error_" .. stamp .. ".txt"
                if love.filesystem.write(filename, msg .. "\n" .. trace) then
                    return filename
                end
            end)
            if ok then saved_path = path end
        end
        -- Preserve Lua startup failures even if graphics or font setup fails.
        save_error()

        if love.audio then pcall(love.audio.stop) end
        if love.joystick then
            pcall(function()
                for _, j in ipairs(love.joystick.getJoysticks()) do
                    if j.setVibration then pcall(j.setVibration, j) end
                end
            end)
        end

        if not love.graphics or not love.event then return end
        if love.graphics.isCreated and not love.graphics.isCreated() then
            if love.window and love.window.setMode then
                local w, h = 1280, 720
                if love._console == "3DS" then w, h = 400, 240 end
                pcall(love.window.setMode, w, h)
            end
        end

        pcall(love.graphics.reset)
        local ok_font, font = pcall(love.graphics.newFont, 16)
        if not ok_font or not font then
            ok_font, font = pcall(love.graphics.newFont, 14)
        end
        if not ok_font or not font then return end

        local lines_raw = {
            "Wave Engine Error (" .. tostring(love._console or "Console") .. ")",
            "",
            msg,
            "",
        }
        for line in trace:gmatch("[^\r\n]+") do
            if not line:find("boot.lua", 1, true) then
                lines_raw[#lines_raw + 1] = line:gsub("\t", "  ")
            end
        end
        local full_text = table.concat(lines_raw, "\n")
        local sw = (love.graphics.getWidth and love.graphics.getWidth()) or 1280
        local sh = (love.graphics.getHeight and love.graphics.getHeight()) or 720
        local wrap_w = math.max(200, sw - 48)
        local wrapped = {}
        local ok_wrap, _, wrap_lines = pcall(font.getWrap, font, full_text, wrap_w)
        if ok_wrap and type(wrap_lines) == "table" and #wrap_lines > 0 then
            wrapped = wrap_lines
        else
            for line in full_text:gmatch("[^\r\n]+") do
                wrapped[#wrapped + 1] = line
            end
        end

        local line_h = math.max(16, (font.getHeight and font:getHeight() or 16) + 4)
        local visible_lines = math.max(4, math.floor((sh - 96) / line_h))
        local scroll = 0
        local max_scroll = math.max(0, #wrapped - visible_lines)

        local screens = (love.graphics.getScreens and love.graphics.getScreens()) or { "default" }

        local function draw_error()
            if love.graphics.isActive and not love.graphics.isActive() then return end
            for _, screen in ipairs(screens) do
                pcall(function()
                    if love.graphics.setActiveScreen then
                        love.graphics.setActiveScreen(screen)
                    end
                    love.graphics.origin()
                    love.graphics.clear(0.10, 0.16, 0.28, 1)
                    if screen ~= "bottom" then
                        love.graphics.setFont(font)
                        love.graphics.setColor(0.95, 0.97, 1.0, 1)
                        local y = 24
                        for i = 1, visible_lines do
                            local idx = scroll + i
                            if wrapped[idx] then
                                love.graphics.print(wrapped[idx], 24, y)
                            end
                            y = y + line_h
                        end
                        love.graphics.setColor(0.68, 0.84, 1.0, 1)
                        local footer = saved_path
                            and ("Saved to " .. saved_path .. "  |  Press + (Start) or B to exit")
                            or "D-pad Up/Down: Scroll  |  A: Save log  |  + (Start) / B: Exit"
                        love.graphics.print(footer, 24, sh - 36)
                    end
                end)
            end
            pcall(love.graphics.present)
        end

        return function()
            love.event.pump()
            for e, a, b in love.event.poll() do
                if e == "quit" then
                    return 1
                elseif e == "gamepadpressed" then
                    if b == "start" or b == "b" or b == "back" then
                        return 1
                    elseif b == "a" then
                        save_error()
                    elseif b == "dpdown" then
                        scroll = math.min(max_scroll, scroll + 3)
                    elseif b == "dpup" then
                        scroll = math.max(0, scroll - 3)
                    end
                elseif e == "keypressed" then
                    if a == "escape" or a == "return" then
                        return 1
                    elseif a == "down" then
                        scroll = math.min(max_scroll, scroll + 3)
                    elseif a == "up" then
                        scroll = math.max(0, scroll - 3)
                    end
                elseif e == "touchpressed" then
                    if love.window and love.window.showMessageBox then
                        local ok_box, pressed = pcall(love.window.showMessageBox, "Wave Engine Error",
                            "Exit application?", { "Exit", "Cancel" })
                        if ok_box and pressed == 1 then return 1 end
                    end
                end
            end
            draw_error()
            if love.timer and love.timer.sleep then love.timer.sleep(0.05) end
        end
    end

    love.errorhandler = console_errorhandler
    love.errhand = console_errorhandler
end

function compat.install()
    if installed or not (love and love._console ~= nil) then
        return false
    end
    installed = true

    install_errorhandler()

    local dual_screen = love._console == "3DS"
    local graphics = love.graphics
    if graphics then
        if dual_screen and graphics.set3D then
            pcall(graphics.set3D, false)
        end
        graphics.getDPIScale = graphics.getDPIScale or one
        graphics.getSystemLimits = graphics.getSystemLimits or function()
            return { texturesize = dual_screen and 1024 or 4096 }
        end
        graphics.newText = graphics.newText or graphics.newTextBatch
        graphics.getShader = graphics.getShader or function() return nil end
        graphics.getStencilTest = graphics.getStencilTest or function() return "always", 0 end
        graphics.setMeshCullMode = graphics.setMeshCullMode or noop
        graphics.setColorMask = graphics.setColorMask or noop
        if love._console == "Switch" then
            -- LÖVE Potion 3.0.2 crashes Horizon OS inside deko3d when creating
            -- offscreen Canvases (lovebrew/lovepotion#225). Raise a catchable
            -- Lua error instead so console_errorhandler can display it cleanly.
            graphics.newCanvas = function()
                error("Offscreen canvases are disabled on Switch (LÖVE Potion 3.0.2 canvas crash)", 2)
            end
        end
        graphics.setShader = graphics.setShader or function(shader)
            if shader ~= nil then
                error("LÖVE Potion does not support runtime GLSL shaders", 2)
            end
        end
        graphics.setStencilTest = graphics.setStencilTest or function(mode)
            if mode ~= nil then
                error("LÖVE Potion does not support stencil tests", 2)
            end
        end
        graphics.setDepthMode = graphics.setDepthMode or function(mode, write)
            if (mode ~= nil and mode ~= "always") or write == true then
                error("LÖVE Potion does not support 3D depth buffers", 2)
            end
        end
        if not graphics.getStackDepth and graphics.push and graphics.pop then
            local push, pop, reset = graphics.push, graphics.pop, graphics.reset
            local depth = 0
            function graphics.push(...)
                push(...)
                depth = depth + 1
            end
            function graphics.pop()
                pop()
                if depth > 0 then depth = depth - 1 end
            end
            if reset then
                function graphics.reset(...)
                    depth = 0
                    return reset(...)
                end
            end
            function graphics.getStackDepth() return depth end
        end
    end

    if love.window then
        love.window.getDPIScale = love.window.getDPIScale or one
        love.window.getDesktopDimensions = love.window.getDesktopDimensions or function()
            if love.graphics and love.graphics.getDimensions then
                return love.graphics.getDimensions()
            end
            return dual_screen and 400 or 1280, dual_screen and 240 or 720
        end
        love.window.getFullscreenModes = love.window.getFullscreenModes or function() return {} end
        love.window.getMode = love.window.getMode or function()
            local w, h = love.window.getDesktopDimensions()
            return w, h, { vsync = 1, fullscreen = true, fullscreentype = "desktop", resizable = false }
        end
        love.window.getVSync = love.window.getVSync or one
        love.window.setVSync = love.window.setVSync or noop
        love.window.setMode = love.window.setMode or always_true
        love.window.updateMode = love.window.updateMode or always_true
        love.window.hasFocus = love.window.hasFocus or always_true
        love.window.isVisible = love.window.isVisible or always_true
        love.window.getTitle = love.window.getTitle or function() return "" end
    end

    if love.keyboard then
        love.keyboard.setKeyRepeat = love.keyboard.setKeyRepeat or noop
        love.keyboard.isDown = love.keyboard.isDown or always_false
        love.keyboard.isScancodeDown = love.keyboard.isScancodeDown or always_false
    end

    -- Complete mouse stub so legacy desktop projects calling love.mouse.getPosition/isDown
    -- do not crash, AND LÖVE Potion's built-in error handler never crashes on setVisible/etc.
    if not love.mouse then
        love.mouse = {
            getPosition = function() return -1, -1 end,
            getX = function() return -1 end,
            getY = function() return -1 end,
            isDown = always_false,
            getSystemCursor = noop,
            setCursor = noop,
            setVisible = noop,
            setGrabbed = noop,
            setRelativeMode = noop,
            isCursorSupported = always_false,
            isVisible = always_false,
            isGrabbed = always_false,
            getRelativeMode = always_false,
        }
    end

    if love.system then
        love.system.getClipboardText = love.system.getClipboardText or function() return "" end
        love.system.setClipboardText = love.system.setClipboardText or noop
        love.system.vibrate = love.system.vibrate or noop
    end

    if love.joystick then
        love.joystick.loadGamepadMappings = love.joystick.loadGamepadMappings or noop
    end

    return true
end

compat.install()

return compat
