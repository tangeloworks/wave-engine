-- The sky is centered on the camera. Work in units of sky distance, so
-- only the view rotation and the two perspective scales affect the sides.
local SkyClip = {}

local function plane(clip, index, view, row, scale, guard)
    local x = scale * view[row] - view[9]
    local y = scale * view[row + 1] - view[10]
    local z = scale * view[row + 2] - view[11]
    local length = math.sqrt(x*x + y*y + z*z)
    local p = clip[index]
    p[1], p[2], p[3] = x, y, z
    p[4] = length
    p[5] = guard * (1 + math.abs(scale))

    -- A face spans [-.5,.5] on two axes and is fixed at +/-.5 on the
    -- third. Reject only if even its most positive corner is outside.
    local ax, ay, az = math.abs(x), math.abs(y), math.abs(z)
    local margin = 2 * p[5]
    if ax > ay + az + margin then clip[x > 0 and "SkyboxLf" or "SkyboxRt"] = true end
    if ay > ax + az + margin then clip[y > 0 and "SkyboxDn" or "SkyboxUp"] = true end
    if az > ax + ay + margin then clip[z > 0 and "SkyboxFt" or "SkyboxBk"] = true end
end

function SkyClip.prepare(core)
    local revision, distance = core._common_uniform_revision, core.sky_distance
    local view, projection = core._view_matrix, core._sky_projection_matrix
    if not revision or not view or not projection or not distance or distance < 1 then return end
    if projection[3] ~= 0 or projection[7] ~= 0 or projection[15] ~= -1 then return end
    local clip = core._sky_clip
    if clip and clip.revision == revision and clip.distance == distance then return clip end
    if not clip then
        clip = {{}, {}, {}, {}, {}}
        core._sky_clip = clip
    end
    -- Cover single-precision cancellation when the shader adds and
    -- subtracts the camera translation. Keep straddling faces and quads.
    local c = core.camera.cframe
    local guard = 0.0001 * (1 + (math.abs(c.x) + math.abs(c.y) + math.abs(c.z)) / distance)
    clip.SkyboxFt, clip.SkyboxBk = false, false
    clip.SkyboxUp, clip.SkyboxDn = false, false
    clip.SkyboxRt, clip.SkyboxLf = false, false
    plane(clip, 1, view, 1, projection[1], guard)
    plane(clip, 2, view, 1, -projection[1], guard)
    plane(clip, 3, view, 5, projection[6], guard)
    plane(clip, 4, view, 5, -projection[6], guard)
    plane(clip, 5, view, 1, 0, guard) -- behind the eye
    clip.revision, clip.distance = revision, distance
    return clip
end

function SkyClip.visible(clip, direction, half_size)
    if not clip then return true end
    -- Both tangent vectors have length half_size. Enclose the entire
    -- quad even if the fallback basis is not orthogonal.
    local radius = 2 * half_size
    local x, y, z = direction[1], direction[2], direction[3]
    for i = 1, 5 do
        local p = clip[i]
        if x*p[1] + y*p[2] + z*p[3] + radius*p[4] < -p[5] then return false end
    end
    return true
end

return SkyClip
