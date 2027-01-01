-- Explosions a monster leaves behind when it dies. The danger list of the host
-- did not name them in any log, so they are found by their own objects.
local B = { list = {} }

local RADIUS = 25 -- gd_GeometryAttack 1 to 3, the fire, cold and lightning blast
local FUSE_MS = 3750
local LATE_MS = 250
local SCAN_MS = 50
local RANGE = 85
local SAME_CELLS = 3
local PATH = "OnDeath%a+Explosion"

local seen = {}
local at = -math.huge

function B.clear()
    seen, B.list, at = {}, {}, -math.huge
end

local function scan(now)
    local here = {}
    for _, e in ipairs(core.object_manager.get_entities({ path_contains = "OnDeath", max_distance = RANGE }) or {}) do
        local id, path = e:get_id(), tostring(e:get_path())
        if id and path:find(PATH) and not path:find("/Player/", 1, true) and e:is_hostile() ~= false then
            local p = e:get_position()
            if p then
                local b = seen[id] or { id = id, name = path:match("([^/@]+)@?%d*$") or "OnDeath", first = now }
                b.x, b.y = p.x, p.y
                here[id] = b
            end
        end
    end
    seen = here
end

-- rows is the danger list of the host; what it knows about a blast wins.
function B.update(now, rows)
    if now - at >= SCAN_MS then
        at = now
        scan(now)
    end
    local list = {}
    for _, r in ipairs(rows or {}) do
        if r.kind == "delayed" and r.shape == "circle" and r.radius and r.hits_in then
            list[#list + 1] = { x = r.x, y = r.y, radius = r.radius, t = r.hits_in, host = true }
        end
    end
    local known = #list
    for _, b in pairs(seen) do
        local t = (b.first + FUSE_MS - now) / 1000
        if t > -LATE_MS / 1000 then
            local twice = false
            for i = 1, known do
                if (list[i].x - b.x) ^ 2 + (list[i].y - b.y) ^ 2 <= SAME_CELLS ^ 2 then twice = true break end
            end
            if not twice then list[#list + 1] = { x = b.x, y = b.y, radius = RADIUS, t = math.max(0, t), name = b.name } end
        end
    end
    B.list = list
end

-- The blasts found here, as rows of the danger list.
function B.rows(pos)
    local out = {}
    for _, b in ipairs(B.list) do
        if not b.host then
            local d = math.sqrt((b.x - pos.x) ^ 2 + (b.y - pos.y) ^ 2)
            out[#out + 1] = { kind = "delayed", skill = b.name, shape = "circle", x = b.x, y = b.y, radius = b.radius, hits_in = b.t,
                hits_player = d <= b.radius + 1, distance = math.max(0, d - b.radius), confidence = "derived" }
        end
    end
    return out
end

-- Is there a blast over this cell that goes off within this many seconds?
function B.over(cell, within)
    for _, b in ipairs(B.list) do
        if (not within or b.t <= within) and (b.x - cell.x) ^ 2 + (b.y - cell.y) ^ 2 <= (b.radius + 1) ^ 2 then return true end
    end
    return false
end

-- Test each circle independently. From inside, move outwards without
-- crossing the centre or entering a second blast. Check the whole segment
-- for imminent hits, including small circles between the old sample points.
function B.safe_path(pos, goal, length)
    if #B.list == 0 then return true end
    local dx, dy = goal.x - pos.x, goal.y - pos.y
    local span = math.sqrt(dx * dx + dy * dy)
    if span < 0.5 then return not B.over(pos) end
    dx, dy = dx / span, dy / span
    length = length or span
    for _, b in ipairs(B.list) do
        local x, y = b.x - pos.x, b.y - pos.y
        local radius = b.radius + 1
        local along = x * dx + y * dy
        if x*x + y*y <= radius*radius then
            if along > 0 then return false end
        else
            local step = b.t <= 0.8 and math.clamp(along, 0, length) or length
            if (x - dx*step)^2 + (y - dy*step)^2 <= radius*radius then return false end
        end
    end
    return true
end

-- For the death log: how old and how far away every blast is.
function B.note(pos, now)
    local parts = {}
    for _, b in pairs(seen) do
        local d = math.sqrt((b.x - pos.x) ^ 2 + (b.y - pos.y) ^ 2)
        if d < 45 then parts[#parts + 1] = string.format("%s %.1f s old %.0f cells", b.name, (now - b.first) / 1000, d) end
    end
    return parts
end

return B
