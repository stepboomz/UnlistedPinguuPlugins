-- The Shackled Horror. Keep only IDs and cells between frames.
local Move = require("bot.move")
local B = {}
local button = "PrisonerBossArenaBallistaButton"
local patterns = { "PrisonerMonsterBoss", "PrisonerBoss/PrisonerBoss" }
local s = {}

function B.reset()
    s = {}
end

local function kneeling(e)
    local ok, sm = pcall(e.get_state_machine, e)
    return ok and type(sm) == "table" and sm.kneeling == 1
end

local function rotate(ctx, reason)
    s.avoid, s.untilAt = s.id, ctx.now + 15000
    s.id, s.misses, s.progress = nil, 0, ctx.now
    s.side = -(s.side or 1)
    s.pause = nil
    core.log("Bot: ballista changing position: " .. reason)
end

local function observe(ctx, boss)
    if s.boss ~= boss:get_id() then
        s = { boss = boss:get_id(), progress = ctx.now, misses = 0, cycle = 0 }
    end
    local down = kneeling(boss)
    local ok, hp = pcall(boss.get_health, boss)
    if ok and type(hp) == "number" then
        if not s.hp or hp < s.hp then s.progress = ctx.now end
        s.hp = hp
    end
    -- A disabled button while still kneeling is evidence of interaction.
    -- Standing up alone also happens on timeout and proves nothing.
    if down and s.sent and not s.ack then
        local e = core.object_manager.get_entity(s.id)
        if e and e:is_targetable() == false then
            s.ack = true
            core.log("Bot: ballista button disabled after interaction")
        end
    end
    if s.down and not down and s.attempt then
        s.misses = s.ack and 0 or s.misses + 1
        if s.misses >= 3 then rotate(ctx, "3 unconfirmed kneels") end
    end
    if not down and ctx.now - s.progress >= 20000 then
        rotate(ctx, "no health progress for 20s")
    end
    if down and not s.down then
        s.cycle += 1
        s.sent, s.ack, s.attempt, s.failed = nil, nil, nil, nil
    end
    s.down = down
    if down and (s.ack or s.failed) then return end
    local best, score
    for _, e in ipairs(core.object_manager.get_entities({path_contains = button, max_distance = 200}) or {}) do
        local id, p = e:get_id(), e:get_position()
        if id and p and (not down or e:is_targetable() == true) then
            local d = Move.dist(ctx.pos, p)
            if id == s.avoid and ctx.now < s.untilAt then d += 60 end
            if id == s.id then d -= 10 end
            if not score or d < score then
                best, score = {id = id, x = p.x, y = p.y}, d
            end
        end
    end
    s.point = best
    if not best then return end
    if s.id ~= best.id then s.sent, s.pause = nil, nil end
    s.id = best.id
    if down then
        s.attempt = true
        return {key = "special:ballista:" .. s.id .. ":" .. s.cycle, kind = "interact",
            label = "Fire the ballista (boss is kneeling)", entity_id = s.id, cell = best,
            data = {ballista = true, id = s.id, cycle = s.cycle, boss = s.boss},
            score = 1000000, interrupt = true, repeatable = true}
    end
end

function B.propose(ctx, out)
    if ctx.cfg.strategy == "Story" then return end
    if not s.at or ctx.now - s.at >= (s.boss and 100 or 500) then
        local boss
        for _, pattern in ipairs(patterns) do
            for _, e in ipairs(core.object_manager.get_entities({kind = "monster", path_contains = pattern, max_distance = 200}) or {}) do
                if e:is_alive() then boss = e break end
            end
            if boss then break end
        end
        if not boss then B.reset() end
        local task = boss and observe(ctx, boss) or nil
        s.task = task
        s.at = ctx.now
    end
    if s.task then out[#out + 1] = table.clone(s.task) end
end

function B.run(task, ctx)
    local t = task.data
    local boss = core.object_manager.get_entity(t.boss)
    local e = core.object_manager.get_entity(t.id)
    if not s.down or s.failed or s.ack or t.boss ~= s.boss or t.cycle ~= s.cycle or t.id ~= s.id
        or not boss or not boss:is_alive() or not kneeling(boss) or not e or e:is_targetable() ~= true then
        s.at = nil
        return "done", "ballista window closed"
    end
    ctx.bot.hold_combat_until = math.max(ctx.bot.hold_combat_until or 0, ctx.now + 200)
    local res, why = ctx.act.interact(ctx, e, task.key, {force = true, retry_ms = 900})
    if res == "fail" then
        s.failed, s.task = true, nil
        return "fail", why
    end
    if res == "sent" then s.sent = true end
    return "running", res
end

-- Bias ordinary combat movement only. Never pull a melee build out of range.
function B.position(ctx, id, p, reach, key)
    if id ~= s.boss or s.down or not s.point or not s.at or ctx.now - s.at > 600
        or (s.pause and ctx.now < s.pause) then return false end
    local a = s.point
    local d = Move.dist(p, a)
    if d < 1 or reach < 8 then return false end
    local r = math.min(d, reach * 0.65)
    local dx, dy = (a.x-p.x)/d, (a.y-p.y)/d
    local side = (s.side or 0) * math.min(4, r * 0.25)
    local dest = {x=p.x+dx*r-dy*side, y=p.y+dy*r+dx*side}
    if Move.dist(ctx.pos, dest) <= 5 then return true end
    local cell = core.nav.find_walkable_cell(dest.x, dest.y, 5, {reachable = true})
    if not cell or Move.dist(cell, p) > reach * 0.8 then return false end
    local res = Move.to(ctx, cell, key .. ":ballista:" .. id .. ":" .. a.id, {near = 4})
    if res == "fail" then s.pause = ctx.now + 3000 return false end
    return true
end

return B
