local Move = require("bot.move")

local Blasts = require("bot.evade.blasts")

local Circle = {}

local MIN_NEAR = 12
local STEP_CELLS = 14
local MIN_STEP = 6
local RADIUS_STEP = 10
local OUTER_PART = 0.9
local REACHED = 4
local SPOT_MS = 1500
local MIN_SPOT_MS = 300
local TARGET_SHIFT = 10
local RETRY_MS = 400
local REISSUE_MS = 350
local GAP_MS = 500
local MOVED_CELLS = 3
local STILL_MS = 1500
local SLOT_MS = 450
local SLOT_MAX_MS = 1500
local CROWD_CELLS = 12
local CROWD_COST = 10
local TURN_COST = 5
local MAX_CHECKS = 3
local CURSE_MS = 4000

local s = { dir = 1, last = -math.huge, sent = -math.huge, retry = -math.huge }
local curses = {}

function Circle.reset()
    s = { dir = s.dir, last = -math.huge, sent = -math.huge, retry = -math.huge }
    curses = {}
end

local function acting(me)
    if not me then return false end
    local ok, a = pcall(me.get_action_state, me)
    return ok and type(a) == "table" and a.busy == true and a.moving ~= true and not tostring(a.action):lower():find("move", 1, true)
end

local function open(from, to, layer)
    local ok, ray = pcall(core.nav.raycast, { x = from.x, y = from.y }, { x = to.x, y = to.y }, { layer = layer })
    return ok and type(ray) == "table" and ray.blocked == false
end

local function crowd(cell, rows)
    local n = 0
    for _, r in ipairs(rows) do
        if r.x and (r.health_percent == nil or r.health_percent > 0) and Move.dist(r, cell) < CROWD_CELLS then n += 1 end
    end
    return n
end

-- Only use lateral movement for an unattended Expedition remnant.
function Circle.remnant_step(pos, target, id, now)
    local line = s.remnant
    local dx, dy = pos.x-target.x, pos.y-target.y
    local d = math.sqrt(dx*dx+dy*dy)
    if not line or line.id ~= id or now-line.at > 2500 or Move.dist(line.origin,target)>18 then
        local x,y = 1,0
        if d > 0.5 then x,y=dx/d,dy/d end
        line = {id=id, origin={x=target.x,y=target.y}, x=-y,y=x}
        s.remnant = line
    end
    line.at = now
    local along = dx*line.x+dy*line.y
    if along >= 6 then line.side = -1 elseif along <= -6 then line.side = 1 end
    local sign = line.side or 1
    for _, side in ipairs({sign,-sign}) do
        local x = target.x + line.x*side*10
        local y = target.y + line.y*side*10
        local cell = core.nav.find_walkable_cell(math.round(x),math.round(y),2,{reachable=true})
        if cell and Move.dist(pos,cell)>=MIN_STEP and not Move.fenced(cell) and open(pos,cell,"walk") then
            local danger = core.nav.get_danger(cell)
            if not danger or not danger.in_danger then return {x=cell.x,y=cell.y,dir=side} end
        end
    end
end

-- A roll may not end in a blast that is waiting to go off, nor pass one that is
-- about to. Whoever stands in one already may roll anywhere that is not worse.
local PASS_S = 0.8

local function roll_safe(pos, cell, inside)
    local danger = core.nav.get_danger(cell)
    if danger and danger.in_danger then return false end
    if Blasts.over(cell) and not inside then return false end
    if inside then return true end
    for _, part in ipairs({ 0.35, 0.7 }) do
        local at = { x = math.round(pos.x + (cell.x - pos.x) * part), y = math.round(pos.y + (cell.y - pos.y) * part) }
        if Blasts.over(at, PASS_S) then return false end
        local there = core.nav.get_danger(at)
        if there and there.high then return false end
    end
    return true
end

-- Aim along the current player-to-enemy line. Once a roll passes the
-- enemy the next observation naturally reverses the direction.
local function toward(pos, target, rolling)
    local d = Move.dist(pos,target)
    if d < 0.5 then return nil end
    local step = rolling and Move.ROLL_LENGTH or d - Move.ROLL_LENGTH / 2
    if not rolling and step <= REACHED then return nil end
    local x = pos.x + (target.x-pos.x)*step/d
    local y = pos.y + (target.y-pos.y)*step/d
    local cell = core.nav.find_walkable_cell(math.round(x),math.round(y),0,{reachable=true})
    if not cell or Move.fenced(cell) or not open(pos,cell,"walk") then return nil end
    if rolling then
        if not roll_safe(pos, cell, Blasts.over(pos)) then return nil end
    else
        local danger = core.nav.get_danger(cell)
        if danger and danger.in_danger then return nil end
    end
    return {x=cell.x,y=cell.y,dir=s.dir}
end

-- Rolls that go around the target. A roll always covers its full length, so the
-- landing spots of 16 directions are compared: near the ring, few monsters on the
-- way and at the end, same turning direction as before.
local RING, WAYS, BODY = 18, 16, 5
local WAY_COST, LAND_COST, TURN_BACK_COST = 9, 3, 8
local BLAST_COST = 1000

local function around(pos, target)
    local rows = {}
    for _, r in ipairs(require("snapshot").threats({ range = 60, limit = 40 }) or {}) do
        if r.x and r.targetable ~= false and (r.health_percent == nil or r.health_percent > 0) then rows[#rows + 1] = r end
    end
    local len = Move.ROLL_LENGTH
    local found = {}
    for i = 1, WAYS do
        local a = i * 2 * math.pi / WAYS
        local ux, uy = math.cos(a), math.sin(a)
        local x, y = pos.x + ux * len, pos.y + uy * len
        local cost = math.abs(Move.dist({ x = x, y = y }, target) - RING)
        for _, r in ipairs(rows) do
            local dx, dy = r.x - pos.x, r.y - pos.y
            local along, side = dx * ux + dy * uy, math.abs(dx * uy - dy * ux)
            -- What already touches us counts only when it stands in the way.
            if along > 1 and along < len and side < BODY then cost += WAY_COST * (1 - side / (BODY * 2)) end
            if Move.dist(r, { x = x, y = y }) < CROWD_CELLS then cost += LAND_COST end
        end
        local turn = (pos.x - target.x) * (y - target.y) - (pos.y - target.y) * (x - target.x)
        local dir = turn < 0 and -1 or 1
        if dir ~= s.dir then cost += TURN_BACK_COST end
        if Blasts.over({ x = x, y = y }) then cost += BLAST_COST end
        found[i] = { x = x, y = y, dir = dir, cost = cost }
    end
    table.sort(found, function(p, q) return p.cost < q.cost end)
    local inside = Blasts.over(pos)
    for _, f in ipairs(found) do
        local cell = core.nav.find_walkable_cell(math.round(f.x), math.round(f.y), 2, { reachable = true })
        if cell and not Move.fenced(cell) and open(pos, cell, "walk") then
            if roll_safe(pos, cell, inside) then
                s.dir = f.dir
                return { x = cell.x, y = cell.y, dir = f.dir }
            end
        end
    end
end

function Circle.roll_target(target, circle)
    local me = core.object_manager.get_local_player()
    local pos = me and me:get_position()
    if not pos or not target or not target.x or not target.y then return nil end
    if circle then
        local c = around(pos, target)
        return c and core.nav.grid_to_world(c.x, c.y) or nil
    end
    local c = toward(pos,target,true)
    if c then return core.nav.grid_to_world(c.x,c.y) end
end

local function pick(ctx, target, near)
    local pos = ctx.pos
    local d = Move.dist(pos, target)
    local angle = d > 0.5 and math.atan2(pos.y - target.y, pos.x - target.x) or 0
    local out = math.clamp(near * OUTER_PART, d - RADIUS_STEP, d + RADIUS_STEP)
    local rows = require("snapshot").threats({ range = 60, limit = 40 }) or {}
    local found = {}
    for turn, dir in ipairs({ s.dir, -s.dir }) do
        for k, r in ipairs({ out, out * 0.75 }) do
            local a = angle + dir * math.min(1.2, STEP_CELLS / math.max(r, 8))
            local x, y = math.floor(target.x + math.cos(a) * r), math.floor(target.y + math.sin(a) * r)
            local c = core.nav.find_walkable_cell(x, y, 3, { reachable = true })
            if c and Move.dist(pos, c) >= MIN_STEP and not Move.fenced(c) and open(pos, c, "walk") then
                found[#found + 1] = { x = c.x, y = c.y, dir = dir, cost = crowd(c, rows) * CROWD_COST + (turn - 1) * TURN_COST + k }
            end
        end
    end
    table.sort(found, function(a, b) return a.cost < b.cost end)
    local sees = open(pos, target, "sight")
    for i = 1, math.min(MAX_CHECKS, #found) do
        local c = found[i]
        if not sees or open(c, target, "sight") then
            local danger = core.nav.get_danger(c)
            if not danger or not danger.in_danger then return c end
        end
    end
    return nil
end

function Circle.step(ctx, target, near)
    local now = ctx.now
    if near < MIN_NEAR or ctx.pilot.target_id() == nil then return false end
    if now - s.last > GAP_MS then
        s.spot, s.slot, s.moved, s.moved_at = nil, nil, nil, now
    end
    s.last = now
    if not s.moved or Move.dist(s.moved, ctx.pos) >= MOVED_CELLS then
        s.moved, s.moved_at = { x = ctx.pos.x, y = ctx.pos.y }, now
    end
    local through = ctx.cfg.clearing.back_forth == true and ctx.cfg.clearing.roll_circle ~= true
    local id = ctx.pilot.target_id()
    if s.through ~= through or (through and s.target_id ~= id) then
        s.spot, s.through, s.target_id, s.told = nil, through, id, false
    end
    if through and Move.dist(ctx.pos,target) <= Move.ROLL_LENGTH / 2 + REACHED then
        s.spot, s.slot = nil, nil
        return false
    end
    local spot = s.spot
    local age = spot and now - spot.at or math.huge
    if not spot or (through and Move.dist(spot.target,target)>2) or Move.dist(ctx.pos, spot) <= REACHED or age > SPOT_MS or (age > MIN_SPOT_MS and Move.dist(spot.target, target) > TARGET_SHIFT) then
        if now < s.retry then return false end
        if through then spot = toward(ctx.pos,target,false)
        else spot = pick(ctx, target, near) end
        s.spot = spot
        if not spot then
            s.retry, s.slot = now + RETRY_MS, nil
            return false
        end
        spot.at, spot.target = now, { x = target.x, y = target.y }
        s.dir, s.sent = spot.dir, -math.huge
    end
    local slot = s.slot
    if slot and (now >= slot.cap or (slot.walked and now >= slot.walked + SLOT_MS)) then
        s.slot, s.moved_at = nil, now
    elseif not slot and now - s.moved_at > STILL_MS then
        s.slot = { cap = now + SLOT_MAX_MS }
    end
    if ctx.pilot.casting() or acting(ctx.me) then return true end
    if now - s.sent > REISSUE_MS then
        if not Move.issue(spot) then
            s.spot, s.slot, s.retry = nil, nil, now + RETRY_MS
            return false
        end
        s.sent = now
        if not s.told then
            s.told = true
            core.log(string.format("Bot: %s, %.0f cells away, range %.0f", through and "closing in for a roll" or "circling the target", Move.dist(ctx.pos, target), near))
        end
    end
    if s.slot and not s.slot.walked then s.slot.walked = now end
    Move.status = through and "closing in for a roll" or "circling the target"
    return true
end

function Circle.active()
    return core.get_update_time() - s.last < GAP_MS and s.spot ~= nil
end

function Circle.walking()
    return s.slot ~= nil and core.get_update_time() < s.slot.cap and Circle.active()
end

function Circle.cursed(target, skill)
    if not target then return false end
    local at = curses[skill .. ":" .. tostring(target:getActorId())]
    if at and core.get_update_time() - at < CURSE_MS then return true end
    local ok, buffs = pcall(target.getBuffs, target)
    for _, b in ipairs(ok and type(buffs) == "table" and buffs or {}) do
        if tostring(b:getKey()):lower():find(skill:lower(), 1, true) then return true end
    end
    return false
end

function Circle.note_curse(target, skill)
    if target then curses[skill .. ":" .. tostring(target:getActorId())] = core.get_update_time() end
end

return Circle
