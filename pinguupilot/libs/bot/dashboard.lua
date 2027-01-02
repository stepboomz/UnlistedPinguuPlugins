-- Local, append-only telemetry. Never block gameplay on disk or on a reader.
local Dashboard = {}
local next_at, warned, sequence = 0, false, 0
local KEY = "pilot_dashboard_reset"
local generation = core.storage.get and core.storage.get(KEY) or ""
local pending
local function consume_reset(bot, now)
    local id = core.storage.read_export("pilot-reset.txt")
    if not id or #id ~= 32 or not id:match("^%x+$") or id == generation then return end
    assert(bot.stats.reset())
    assert(bot.hud_totals.reset(bot.session, now))
    bot.stats.mark_reset(bot.map, now)
    if bot.abyss_trip then bot.abyss_trip.save(bot.map, now, true) end
    if bot.loot_watch then bot.loot_watch.reset() end
    bot.pickups, bot.events, pending = {}, {}, nil
    assert(core.storage.set(KEY, id))
    generation = id
end

local function emit(m, kind, ...)
    local fields = {kind, tostring(os.time()), tostring(m and m.entered_at or 0)}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        fields[#fields + 1] = tostring(v or ""):gsub("[\r\n\t]", " "):sub(1,512)
    end
    sequence += 1
    fields[#fields+1] = tostring(core.get_update_time()) .. "-" .. sequence .. (generation ~= "" and ":" .. generation or "")
    local ok, why = core.storage.append_export("pilot-dashboard.tsv", table.concat(fields,"\t").."\n", {max_bytes=4194304, keep=2})
    if not ok and not warned then
        warned = true
        core.log("Pilot dashboard export unavailable: " .. tostring(why))
    end
end

function Dashboard.write(m, kind, ...)
    if m and m.story then return end
    pcall(emit, m, kind, ...)
end

local function sync_breaks(bot, now)
    local store = require("bot.store")
    local profile = store.profile_name()
    local cfg = store.cfg()
    local b = cfg.breaks
    local request = core.storage.read_export("pilot-breaks.txt")
    if request then
        local id, enabled, play, rest, jitter, target = request:match("^(%x+)\t([01])\t(%d+)\t(%d+)\t(%d+)\t([^\r\n\t]+)$")
        play, rest, jitter = tonumber(play), tonumber(rest), tonumber(jitter)
        if id and #id == 32 and id ~= b.web_id and target == profile and
            play >= 10 and play <= 600 and rest >= 1 and rest <= 240 and jitter <= 50 then
            local previous = table.clone(b)
            b.enabled, b.play_minutes, b.break_minutes, b.jitter = enabled == "1", play, rest, jitter
            if bot.running then bot.stats.update_breaks(cfg, now, previous) end
            b.web_id = id
            store.touch()
            store.flush()
        end
    end
    local phase, remaining = "stopped", 0
    if bot.running then
        phase = "disabled"
        if b.enabled then
            if bot.phase == "break" then
                phase, remaining = "rest", bot.stats.break_left(now)
            else
                remaining = bot.stats.next_break_in(now) or 0
                phase = remaining > 0 and "play" or "due"
            end
        end
    end
    Dashboard.write(nil, "breaks", profile, b.enabled and "1" or "0", b.play_minutes, b.break_minutes,
        b.jitter, b.web_id, phase, math.max(0,math.ceil(remaining/1000)), bot.last_stop_time, bot.last_break_time)
end

-- The local dashboard writes one short-lived, allowlisted request at a time.
local ack, result = "", ""
local function remote_action(bot, me, action)
    if action == "start" then
        if not me:is_alive() or bot.running then return "unavailable" end
        bot.start()
        return bot.running and "started" or "unavailable"
    elseif action == "stop" or (action == "hideout" and bot.running) then
        if not bot.running then return "unavailable" end
        bot.stop_home("scheduled stop")
        return bot.running and "finishing" or "stopped"
    elseif action == "hideout" then
        return core.chat.command("hideout", nil, {direct=true}) and "sent" or "unavailable"
    elseif action == "revive" then
        if me:is_alive() then return "unavailable" end
        return core.combat.respawn("checkpoint") and "sent" or "unavailable"
    elseif action == "logout" then
        if bot.running then return "stop_first" end
        return core.logout() and "sent" or "unavailable"
    end
    return "unavailable"
end

local function remote_tick(bot)
    local me = core.object_manager.get_local_player()
    if not me then return end
    local req = core.storage.read_export("pilot-control.txt")
    if req then
        local id, stamp, action = req:match("^(%x+)\t(%d+)\t(%a+)$")
        local age = stamp and os.time() - tonumber(stamp)
        if id and #id == 32 and id ~= ack and age >= 0 and age <= 7 and core.storage.get("dashboard_command") ~= id then
            if core.storage.set("dashboard_command", id) then
                ack = id
                local ok, reply = pcall(remote_action, bot, me, action)
                result = ok and reply or "unavailable"
            end
        end
    end
    local v = me:get_vitals() or {}
    local hp, es, pos = v.life or {}, v.energy_shield or {}, me:get_position() or {}
    emit(nil, "remote", hp.current, (hp.max or 0) - (hp.reserved or 0), es.current,
        (es.max or 0) - (es.reserved or 0), pos.x, pos.y, me:is_alive() and 1 or 0,
        bot.stop_reason and 1 or 0, ack, result, bot.running and 1 or 0)
end


function Dashboard.tick(bot, now)
    if now < next_at then return end
    next_at = now + 2000
    if core.storage.read_export then
        if core.object_manager then pcall(remote_tick, bot) end
        local ok, err = pcall(consume_reset, bot, now)
        if not ok and not warned then warned = true core.log("Dashboard reset failed: " .. tostring(err)) end
        if bot.stats and bot.stats.update_breaks then
            local synced, why = pcall(sync_breaks, bot, now)
            if not synced and not warned then warned = true core.log("Dashboard breaks failed: " .. tostring(why)) end
        end
    end
    local m = bot.running and bot.map or nil
    if m and m.stats_base then m = bot.stats.view(m) end
    if m and m.finished then m = nil end
    local a = m and m.abyss or {}
    Dashboard.write(m, "live", bot.running and "on" or "off", bot.status, m and m.name,
        m and m.kills, m and m.loot, m and m.value_ex, m and m.deaths, a.closed, a.total, m and m.sub)
end

-- Snapshot only the equipment actually in the map device. Prices are estimates,
-- not a charge: a tablet may still have uses remaining.
function Dashboard.device(name, stone, tablets, items)
    pending = nil
    if not stone then return end
    local list = {}
    local function record(row, kind)
        local label = row.unique_name or items.base_name(row) or row.name
        if label then
            list[#list+1] = { name = tostring(label), kind = kind, ex = items.value_ex(row) }
        end
    end
    record(stone, "waystone")
    for _, t in ipairs(tablets or {}) do record(t, "tablet") end
    pending = { name = name, at = os.time(), list = list }
end

function Dashboard.enter(map)
    local last = pending
    pending = nil
    if last and map.name == last.name and os.time() - last.at < 120 then
        for _, item in ipairs(last.list) do
            Dashboard.write(map, "device", item.name, item.kind, item.ex)
        end
    end
end

return Dashboard
