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

function Dashboard.tick(bot, now)
    if now < next_at then return end
    next_at = now + 2000
    if core.storage.read_export then
        local ok, err = pcall(consume_reset, bot, now)
        if not ok and not warned then warned = true core.log("Dashboard reset failed: " .. tostring(err)) end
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
