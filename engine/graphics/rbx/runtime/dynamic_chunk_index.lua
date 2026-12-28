-- flat copies of what the per-frame walks read from the dynamic chunks
--
-- only a few chunks move per frame, but the transform sync, the merge plan and the
-- visible lists each visit all of them. a chunk is a large table that has left the
-- cache by then, so most of every walk was spent waiting for memory
--
-- an index belongs to one chunk list. the transform sync builds it, follows the chunks
-- it moves or builds again and is the only writer of a listed chunk. whoever changes the
-- list itself drops the index, and without one every reader walks the chunks as before

local DynamicChunkIndex = {}

local HIDDEN, DRAWN, CULLABLE = 0, 1, 2

-- everything a move can change. false when the frustum test would need its fallbacks
local function store_pose(index, slot, chunk)
    local bounds = chunk.bounds
    if type(bounds) ~= "table" then return false end
    local boxes, base = index.boxes, slot * 12 - 12
    boxes[base + 1], boxes[base + 2], boxes[base + 3] = bounds.min_x, bounds.min_y, bounds.min_z
    boxes[base + 4], boxes[base + 5], boxes[base + 6] = bounds.max_x, bounds.max_y, bounds.max_z
    boxes[base + 7], boxes[base + 8], boxes[base + 9] =
        bounds.center_x, bounds.center_y, bounds.center_z
    boxes[base + 10], boxes[base + 11], boxes[base + 12] =
        bounds.extent_x, bounds.extent_y, bounds.extent_z
    for lane = base + 1, base + 12 do
        local value = boxes[lane]
        if type(value) ~= "number" or value - value ~= 0 then return false end
    end
    if boxes[base + 1] > boxes[base + 4] or boxes[base + 2] > boxes[base + 5]
        or boxes[base + 3] > boxes[base + 6] then
        return false
    end
    local state = DRAWN
    if chunk._animation_visibility_hidden == true then
        state = HIDDEN
    elseif (chunk._fast_bake ~= nil or chunk._fast_decal ~= nil)
        and #(chunk.cube_instances or {}) == 0 then
        state = CULLABLE
    end
    index.states[slot] = state
    return true
end

local function store_owner(index, slot, chunk)
    local id = chunk.dynamic_part_id
    index.slots[chunk] = slot
    index.ids[slot] = id == nil and false or id
    index.merge_parts[slot] = id ~= nil and #(chunk.textured_batches or {}) > 0
        and #(chunk.cube_instances or {}) == 0 and chunk.dynamic_part or false
end

-- equal for two chunks whose items fill the same places
local function shape_of(chunk)
    return ("%d %d %d %d %d %s %s"):format(
        #(chunk.cube_instances or {}), #(chunk.opaque_static_draw_items or {}),
        #(chunk.textured_batches or {}), #(chunk.overlay_textured_batches or {}),
        #(chunk.transparent_draw_items or {}),
        chunk.has_opaque_geometry and "opaque" or "-",
        chunk.has_transparent_geometry and "transparent" or "-")
end

local function add_item(kind, item, owner)
    kind.count = kind.count + 1
    kind.items[kind.count], kind.owners[kind.count] = item, owner
end

local function add_items(index, kind, items, slot)
    for position = 1, #(items or {}) do
        local item, owner = items[position], slot
        if item.source_kind == "SurfaceGui" then
            -- a gui faces the camera or not on its own, so it gets a slot behind the chunks
            add_item(index.guis, item, slot)
            owner = index.count + index.guis.count
        end
        add_item(kind, item, owner)
    end
end

-- nil when a chunk does not fit the flat form
function DynamicChunkIndex.build(list)
    local function kind() return { items = {}, owners = {}, count = 0 } end
    local index = {
        list = list, count = #list, slots = {}, boxes = {}, states = {}, shown = {},
        ids = {}, merge_parts = {}, covered = {}, shapes = {},
        cube_count = 0, opaque_count = 0, textured_count = 0, transparent_count = 0,
        chunks = kind(), static_draw = kind(), textured = kind(),
        overlay = kind(), transparent = kind(), guis = kind(),
    }
    for slot = 1, index.count do
        local chunk = list[slot]
        if type(chunk) ~= "table" or chunk.dynamic_chunk ~= true
            or index.slots[chunk] or not store_pose(index, slot, chunk) then
            return nil
        end
        store_owner(index, slot, chunk)
        index.shapes[slot] = shape_of(chunk)
        index.cube_count = index.cube_count + #(chunk.cube_instances or {})
        index.opaque_count = index.opaque_count + #(chunk.opaque_static_draw_items or {})
        index.textured_count = index.textured_count + #(chunk.textured_batches or {})
            + #(chunk.overlay_textured_batches or {})
        index.transparent_count = index.transparent_count + #(chunk.transparent_draw_items or {})
        if chunk.has_opaque_geometry then
            add_item(index.chunks, chunk, slot)
            for _, item in ipairs(chunk.opaque_static_draw_items or {}) do
                add_item(index.static_draw, item, slot)
            end
            add_items(index, index.textured, chunk.textured_batches, slot)
            add_items(index, index.overlay, chunk.overlay_textured_batches, slot)
        end
        if chunk.has_transparent_geometry then
            add_items(index, index.transparent, chunk.transparent_draw_items, slot)
        end
    end
    return index
end

-- the index of this list, nil when it has none
function DynamicChunkIndex.of(renderer, list)
    local index = renderer._dynamic_chunk_index
    if index and index.list == list and index.count == #list then return index end
    return nil
end

-- takes over a chunk that was rewritten in place, nil when the index cannot follow
function DynamicChunkIndex.refresh(index, chunk)
    local slot = index.slots[chunk]
    if slot and store_pose(index, slot, chunk) then return index end
    return nil
end

local function owns_gui(index, slot, chunk)
    for position = 1, index.guis.count do
        if index.guis.owners[position] == slot then return true end
    end
    for _, items in ipairs({ chunk.textured_batches or {}, chunk.overlay_textured_batches or {},
        chunk.transparent_draw_items or {} }) do
        for position = 1, #items do
            if items[position].source_kind == "SurfaceGui" then return true end
        end
    end
    return false
end

local function replace_items(kind, items, slot)
    local position = 0
    for place = 1, kind.count do
        if kind.owners[place] == slot then
            position = position + 1
            kind.items[place] = items[position]
        end
    end
end

-- puts a chunk that was built again in the place of the old one, nil when the index
-- cannot follow. chunks with cubes or guis are left out, their rows are gathered elsewhere
function DynamicChunkIndex.replace(index, previous, chunk)
    local slot = index.slots[previous]
    if not slot or index.slots[chunk] or chunk.dynamic_chunk ~= true or chunk.key ~= previous.key
        or index.shapes[slot] ~= shape_of(chunk) or #(chunk.cube_instances or {}) > 0
        or owns_gui(index, slot, chunk) or not store_pose(index, slot, chunk) then
        return nil
    end
    index.slots[previous] = nil
    store_owner(index, slot, chunk)
    replace_items(index.chunks, { chunk }, slot)
    replace_items(index.static_draw, chunk.opaque_static_draw_items, slot)
    replace_items(index.textured, chunk.textured_batches, slot)
    replace_items(index.overlay, chunk.overlay_textured_batches, slot)
    replace_items(index.transparent, chunk.transparent_draw_items, slot)
    index.replaced = index.replaced or {}
    index.replaced[slot] = chunk
    return index
end

-- the list after a sync, a new one when it replaced a chunk
function DynamicChunkIndex.publish(index)
    local replaced = index.replaced
    if replaced then
        local list = {}
        for slot = 1, index.count do list[slot] = replaced[slot] or index.list[slot] end
        -- the draw list still holds the old chunk
        index.list, index.replaced, index.members = list, nil, nil
    end
    return index.list
end

function DynamicChunkIndex.expand_bounds(index, target)
    local boxes = index.boxes
    local min_x, min_y, min_z = target.min_x, target.min_y, target.min_z
    local max_x, max_y, max_z = target.max_x, target.max_y, target.max_z
    for base = 0, index.count * 12 - 12, 12 do
        min_x = math.min(min_x, boxes[base + 1])
        min_y = math.min(min_y, boxes[base + 2])
        min_z = math.min(min_z, boxes[base + 3])
        max_x = math.max(max_x, boxes[base + 4])
        max_y = math.max(max_y, boxes[base + 5])
        max_z = math.max(max_z, boxes[base + 6])
    end
    target.min_x, target.min_y, target.min_z = min_x, min_y, min_z
    target.max_x, target.max_y, target.max_z = max_x, max_y, max_z
end

-- fills draw with the chunks no merged chunk stands in for, then the merged ones
function DynamicChunkIndex.compose(index, members, merged_chunks, draw)
    if index.merged_list ~= merged_chunks then
        index.merged_list = merged_chunks
        index.merged = DynamicChunkIndex.build(merged_chunks)
    end
    local list, ids, covered, count = index.list, index.ids, index.covered, 0
    for slot = 1, index.count do
        local member = members[ids[slot]] and true or false
        covered[slot] = member
        if not member then
            count = count + 1
            draw[count] = list[slot]
        end
    end
    for position = 1, #merged_chunks do draw[count + position] = merged_chunks[position] end
    for position = #draw, count + #merged_chunks + 1, -1 do draw[position] = nil end
    index.members, index.member_count = members, 0
    for _ in pairs(members) do index.member_count = index.member_count + 1 end
end

local function outside(plane, cx, cy, cz, ex, ey, ez)
    local radius = math.abs(plane.a) * ex + math.abs(plane.b) * ey + math.abs(plane.c) * ez
    local distance = plane.a * cx + plane.b * cy + plane.c * cz + plane.d
    return distance + radius < 0
end

-- marks what the camera sees. hidden and culled chunks still count for the bounds
local function mark_shown(index, covered, test, planes, target)
    local boxes, states, shown = index.boxes, index.states, index.shown
    local min_x, min_y, min_z = target.min_x, target.min_y, target.min_z
    local max_x, max_y, max_z = target.max_x, target.max_y, target.max_z
    local tested, culled = 0, 0
    for slot = 1, index.count do
        local visible = false
        if not (covered and covered[slot]) then
            local base = slot * 12 - 12
            min_x = math.min(min_x, boxes[base + 1])
            min_y = math.min(min_y, boxes[base + 2])
            min_z = math.min(min_z, boxes[base + 3])
            max_x = math.max(max_x, boxes[base + 4])
            max_y = math.max(max_y, boxes[base + 5])
            max_z = math.max(max_z, boxes[base + 6])
            local state = states[slot]
            visible = state ~= HIDDEN
            if test and state == CULLABLE then
                tested = tested + 1
                if planes then
                    local cx, cy, cz = boxes[base + 7], boxes[base + 8], boxes[base + 9]
                    local ex, ey, ez = boxes[base + 10], boxes[base + 11], boxes[base + 12]
                    if outside(planes[1], cx, cy, cz, ex, ey, ez)
                        or outside(planes[2], cx, cy, cz, ex, ey, ez)
                        or outside(planes[3], cx, cy, cz, ex, ey, ez)
                        or outside(planes[4], cx, cy, cz, ex, ey, ez) then
                        visible = false
                        culled = culled + 1
                    end
                end
            end
        end
        shown[slot] = visible
    end
    target.min_x, target.min_y, target.min_z = min_x, min_y, min_z
    target.max_x, target.max_y, target.max_z = max_x, max_y, max_z
    return tested, culled
end

local function append_shown(kind, shown, target)
    local items, owners, count = kind.items, kind.owners, #target
    for position = 1, kind.count do
        if shown[owners[position]] then
            count = count + 1
            target[count] = items[position]
        end
    end
end

local function append_index(index, renderer)
    local shown, guis = index.shown, index.guis
    local visible_guis = renderer._visible_surface_gui_batches
    for position = 1, guis.count do
        local item = guis.items[position]
        local visible = shown[guis.owners[position]]
            and renderer:_surface_gui_batch_is_visible(item) or false
        shown[index.count + position] = visible
        if visible then visible_guis[#visible_guis + 1] = item end
    end
    append_shown(index.chunks, shown, renderer._visible_opaque_chunks)
    append_shown(index.static_draw, shown, renderer._visible_static_draw_items)
    append_shown(index.textured, shown, renderer._visible_textured_batches)
    append_shown(index.overlay, shown, renderer._visible_overlay_textured_batches)
    append_shown(index.transparent, shown, renderer._visible_transparent_draw_items)
end

-- appends the visible part of a composed draw list and expands the bounds by all of it
-- false without a change when the list has to be walked instead
function DynamicChunkIndex.append_visible(renderer, drawn, bounds)
    local index = renderer._dynamic_chunk_index
    if not index or not bounds or index.count ~= #index.list then return false end
    local covered, merged = nil, nil
    if drawn ~= index.list then
        merged = index.merged
        if not merged or not index.members or drawn ~= renderer._settled_merge_keep_scratch
            or renderer._settled_merge_keep_index ~= index then
            return false
        end
        covered = index.covered
    end
    local test = renderer.enable_frustum_culling ~= false
    local planes = test and renderer._frame_frustum_planes or nil
    if planes and not renderer._frustum_planes_are_valid(planes) then planes = nil end
    local tested, culled = mark_shown(index, covered, test, planes, bounds)
    append_index(index, renderer)
    if merged then
        local merged_tested, merged_culled = mark_shown(merged, nil, test, planes, bounds)
        tested, culled = tested + merged_tested, culled + merged_culled
        append_index(merged, renderer)
    end
    if tested > 0 then
        renderer._dynamic_frustum_test_count = (renderer._dynamic_frustum_test_count or 0) + tested
    end
    if culled > 0 then
        renderer._dynamic_frustum_culled_count =
            (renderer._dynamic_frustum_culled_count or 0) + culled
        renderer._dynamic_frustum_cull_present = true
    end
    return true
end

return DynamicChunkIndex
