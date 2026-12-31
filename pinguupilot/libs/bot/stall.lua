-- Sample active play only. Keep the short diagnostic window separate from the
-- three-minute decision to abandon a map.
local W = {}
local LIMIT, REPORT = 180000, 45000
local rows, sampled, logged, owner, progress, since
local protected = { wait_loot=true, bossloot=true, abyss_exit=true, abyss_wait=true, abyss_chest_wait=true }

function W.reset()
    rows, sampled, logged, owner, progress, since = {}, nil, nil, nil, nil, nil
end
W.reset()

local function pattern(now, duration)
    if not rows[1] or now - rows[1].at < duration then return end
    local last = rows[#rows]
    local x1, x2, y1, y2 = last.x, last.x, last.y, last.y
    local walked = 0
    for i = #rows - 1, 1, -1 do
        local r = rows[i]
        local dx, dy = r.x - last.x, r.y - last.y
        walked += math.sqrt(dx*dx + dy*dy)
        x1, x2 = math.min(x1,r.x), math.max(x2,r.x)
        y1, y2 = math.min(y1,r.y), math.max(y2,r.y)
        last = r
        if now - r.at >= duration then break end
    end
    local size = math.max(x2-x1, y2-y1)
    if size < 25 then return "stationary", walked, size end
    if size < 300 and walked > size * 6 then return "looping", walked, size end
end

local function waiting(ctx, ritual_running, stat)
    local bot, t = ctx.bot, ctx.tasks.current
    local ex, abyss = bot.by_id.expedition, bot.by_id.abyss
    if t and (t.engaged_boss or protected[t.kind]) then return true end
    if ex and ex.holding() or abyss and abyss.exiting(ctx) then return true end
    if bot.status == "Map is done, waiting for manual exit" then return true end
    local device = bot.by_id.device
    if device and device.hold_exit and device.hold_exit("map done") then return true end
    if ritual_running() or stat(ctx.me, "in_active_boss_arena") == 1 then return true end
    local ok, bar = pcall(core.game_ui.get_boss_bar)
    return ok and bar and bar.visible == true
end

function W.poll(ctx, ritual_running, stat)
    local m, now, bot = ctx.map, ctx.now, ctx.bot
    if not m or bot.phase ~= "map" or bot.map_new or m.story or m.finished or m.resume
        or m.boss_departing or m.stall_exit or m.id == nil then
        if owner then W.reset() end
        return
    end
    if sampled and now - sampled < 1000 then return end
    local area = ctx.area:get_id()
    local abyss = bot.by_id.abyss
    if area ~= (m.sub or m.id) or (m.sub and not (abyss and abyss.in_depths(ctx))) then
        W.reset()
        return
    end
    if owner ~= m or (sampled and now - sampled > 2500) then W.reset() end
    sampled, owner = now, m
    local clear = bot.by_id.clear
    local stamp = table.concat({area,m.kills or 0,m.loot or 0,m.deaths or 0,
        m.abyss and m.abyss.closed or 0,m.abyss and m.abyss.troves or 0,
        m.runes and m.runes.taken or 0,clear and math.floor(clear.explored()*100) or 0}, "|")
    if stamp ~= progress then progress, since = stamp, now end
    if waiting(ctx, ritual_running, stat) then since = nil else since = since or now end
    local p = ctx.pos
    rows[#rows+1] = {at=now, x=p.x, y=p.y}
    while rows[2] and now - rows[2].at >= LIMIT do table.remove(rows,1) end
    if not logged or now - logged >= REPORT then
        local kind, walked, size = pattern(now, REPORT)
        if kind then
            logged = now
            core.log(string.format("Bot: wandering check: walked %.0f cells in 45 s inside %.0f cells at %.0f,%.0f, status %s", walked, size, p.x, p.y, tostring(bot.status)))
        end
    end
    if not since or now - since < LIMIT then return end
    local kind = pattern(now, LIMIT)
    if kind then
        W.reset()
        return kind .. " for 180s"
    end
end

return W
