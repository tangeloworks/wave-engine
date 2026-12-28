-- All coordinates are in the shared parent's space. Keep the targets fixed
-- for a drag, even when a layout pass reuses the siblings' rectangle tables.
local Guides = {}

local function targets(axis, first, last)
    axis[#axis + 1] = first
    axis[#axis + 1] = (first + last) * 0.5
    axis[#axis + 1] = last
end

function Guides.collect(items, selected, bounds)
    local first = items[1]
    local parent = first and first.elem.linked
    if not parent or (parent.rotation or 0) ~= 0 then return end
    local x = { first = first.tlx, last = first.brx }
    local y = { first = first.tly, last = first.bry }
    for _, item in ipairs(items) do
        if item.elem.linked ~= parent or (item.elem.rotation or 0) ~= 0 then return end
        x.first, x.last = math.min(x.first, item.tlx), math.max(x.last, item.brx)
        y.first, y.last = math.min(y.first, item.tly), math.max(y.last, item.bry)
    end
    targets(x, 0, first.parent_w)
    targets(y, 0, first.parent_h)
    for _, sibling in ipairs(parent.children) do
        if not selected[sibling] and sibling.visible ~= false and (sibling.rotation or 0) == 0 then
            local rect = bounds(sibling)
            if rect then
                targets(x, rect.tlx, rect.brx)
                targets(y, rect.tly, rect.bry)
            end
        end
    end
    return { x = x, y = y }
end

-- A single translation per axis preserves the spacing between selected layers.
function Guides.delta(axis, delta, zoom, snap, free)
    if free or delta == 0 then return delta end
    local best, shift, line = 6 / zoom
    for _, target in ipairs(axis) do
        for i = 0, 2 do
            local offset = target - (axis.first + delta + i * (axis.last - axis.first) * 0.5)
            if math.abs(offset) < best then
                best, shift, line = math.abs(offset), offset, target
            end
        end
    end
    if line then return delta + shift, line end
    return snap(axis.first + delta) - axis.first
end

return Guides
