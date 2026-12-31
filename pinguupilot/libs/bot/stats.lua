local Stats = {}

local KEY = "bot_stats"
local KEEP = 200

local data = core.storage.get(KEY)
if type(data) ~= "table" or type(data.maps) ~= "table" then
    data = { maps = {}, total = { maps = 0, seconds = 0, kills = 0, loot = 0, value = 0, deaths = 0 } }
end

local brk = { next_at = nil, until_at = nil }

local function save()
    return core.storage.set(KEY, data)
end

function Stats.data()
    return data
end

function Stats.reset()
    data = { maps = {}, total = { maps = 0, seconds = 0, kills = 0, loot = 0, value = 0, deaths = 0 } }
    return save()
end

-- Keep combat, route progress and map timeout independent of the statistics clock.
local counters = {"kills", "rare_kills", "loot", "value", "value_ex", "deaths"}
function Stats.mark_reset(m, now)
    if not m or m.finished then return end
    local base = {started = now}
    for _, k in ipairs(counters) do base[k] = m[k] or 0 end
    m.stats_base = base
end

function Stats.view(m)
    if not m or not m.stats_base then return m end
    local row = table.clone(m)
    row.started = m.stats_base.started
    for _, k in ipairs(counters) do row[k] = math.max(0, (m[k] or 0) - m.stats_base[k]) end
    return row
end

function Stats.add_map(m)
    m = Stats.view(m)
    local seconds = math.floor((core.get_update_time() - m.started) / 1000)
    if seconds >= 30 or m.exit_reason then
        data.last_left = { name = tostring(m.name), at = os.time() }
        save()
    end
    if seconds < 30 then return end
    local row = {
        name = tostring(m.name), seconds = seconds, kills = m.kills, rares = m.rare_kills, loot = m.loot,
        value = math.floor((m.value or 0) * 100) / 100, deaths = m.deaths, reason = m.exit_reason, at = os.time(),
    }
    row.entered_at, row.value_ex = m.entered_at, m.value_ex
    if m.abyss then row.pits, row.closed = m.abyss.total, m.abyss.closed end
    table.insert(data.maps, 1, row)
    while #data.maps > KEEP do table.remove(data.maps) end
    local t = data.total
    t.maps = t.maps + 1
    t.seconds = t.seconds + seconds
    t.kills = t.kills + (m.kills or 0)
    t.loot = t.loot + (m.loot or 0)
    t.value = t.value + (m.value or 0)
    save()
end

function Stats.add_death()
    data.total.deaths = data.total.deaths + 1
    save()
end

local function next_break(cfg, now)
    local b = cfg.breaks
    local jitter = 1 + ((math.random() * 2 - 1) * (b.jitter or 0) / 100)
    return now + b.play_minutes * 60000 * jitter
end

function Stats.session_start(cfg, now)
    brk.started = now
    brk.next_at = next_break(cfg, now)
    brk.until_at = nil
end

function Stats.break_due(cfg, now)
    if not cfg.breaks.enabled or not brk.next_at or now < brk.next_at then return false end
    local b = cfg.breaks
    local jitter = 1 + ((math.random() * 2 - 1) * (b.jitter or 0) / 100)
    brk.until_at = now + b.break_minutes * 60000 * jitter
    return true
end

function Stats.break_left(now)
    if not brk.until_at then return 0 end
    return brk.until_at - now
end

function Stats.break_done(cfg, now)
    Stats.session_start(cfg, now)
end

function Stats.update_breaks(cfg, now, previous)
    local b = cfg.breaks
    if not b.enabled then
        brk.until_at, brk.next_at = nil, nil
    elseif not previous.enabled then
        Stats.session_start(cfg, now)
    elseif not brk.until_at and (previous.play_minutes ~= b.play_minutes or previous.jitter ~= b.jitter) then
        brk.next_at = next_break(cfg, brk.started or now)
    end
end

function Stats.next_break_in(now)
    if not brk.next_at then return nil end
    return brk.next_at - now
end

function Stats.per_hour()
    local maps, seconds, value = 0, 0, 0
    for _, r in ipairs(data.maps) do
        if (r.seconds or 0) >= 30 then
            maps, seconds, value = maps + 1, seconds + r.seconds, value + (r.value or 0)
        end
    end
    if seconds <= 0 then return 0, 0 end
    local h = seconds / 3600
    return maps / h, value / h
end

return Stats
