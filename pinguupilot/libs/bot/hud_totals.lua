-- HUD totals are independent of map history and the exchange start timestamp.
local S = {}
local KEY = "pilot_hud_totals"
local next_save = 0
local function blank()
    return { elapsed = 0, maps = 0, deaths = 0, loot = 0, value = 0, value_ex = 0 }
end

function S.load()
    local s, saved = blank(), core.storage.get(KEY)
    if type(saved) == "table" then
        for k in pairs(s) do s[k] = tonumber(saved[k]) or 0 end
    end
    return s
end

function S.elapsed(s, now)
    return s.elapsed + (s.started and math.max(0, now - (s.since or s.started)) or 0)
end

function S.save(s, now, force)
    if not force and now < next_save then return end
    next_save = now + 5000
    local row = blank()
    for k in pairs(row) do row[k] = s[k] end
    row.elapsed = S.elapsed(s, now)
    local ok, err = pcall(core.storage.set, KEY, row)
    if not ok then core.log("HUD totals save failed: " .. tostring(err)) end
    return ok and err ~= false
end

function S.stop(s, now)
    s.elapsed = S.elapsed(s, now)
    s.started, s.since = nil, nil
    S.save(s, now, true)
end

function S.reset(s, now)
    for k, v in pairs(blank()) do s[k] = v end
    if s.started then s.since = now end
    return S.save(s, now, true)
end

return S
