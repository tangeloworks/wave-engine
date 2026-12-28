-- conf.lua picks the project before LÖVE loads this entry point
local project_name = rawget(_G, "WAVE_PROJECT_NAME")
if not project_name then
    function love.draw()
        love.graphics.clear(0.06, 0.08, 0.12)
        love.graphics.printf("Wave Engine\n\nCreate projects/mygame/config.lua and main.lua to begin.\n"
            .. "Open docs/index.html for a starter project.", 24, 108,
            love.graphics.getWidth() - 48, "center")
    end
    return
end

return require("engine").start(project_name)
