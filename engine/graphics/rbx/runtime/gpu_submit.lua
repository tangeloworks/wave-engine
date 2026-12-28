-- hand finished draws to the gpu before the swap. desktop drivers hold most of a
-- frame until present, so the gpu starts late and present waits for it
-- LÖVE has no call for this, flushBatch only empties its own cpu-side batch
-- never call it between blended draws in an msaa canvas: nvidia then blends some
-- pixels differently. between opaque passes and after a canvas the output is exact
local LIBRARIES = {
    Windows = "opengl32",
    Linux = "libGL.so.1",
    ["OS X"] = "/System/Library/Frameworks/OpenGL.framework/OpenGL",
}

local function load_gl()
    local library = LIBRARIES[love.system.getOS()]
    if not library or love.graphics.getRendererInfo() ~= "OpenGL" then return false end
    local ffi = require("ffi")
    -- arm gpus render in tiles, a flush inside a pass makes them store and reload it
    if ffi.arch:find("^arm") then return false end
    pcall(ffi.cdef, ffi.os == "Windows" and "void __stdcall glFlush(void);" or "void glFlush(void);")
    local gl = ffi.load(library)
    -- a missing symbol raises here instead of inside a draw
    return gl.glFlush and gl
end

-- resolved on the first draw, when a graphics context is certain to exist
local gl
return function()
    if gl == nil then
        local ok, loaded = pcall(load_gl)
        gl = ok and loaded or false
    end
    if gl then gl.glFlush() end
end
