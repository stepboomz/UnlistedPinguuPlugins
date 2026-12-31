-- Only plain data crosses plugin reloads. Entity handles, tasks and navigation
-- belong to the previous world and must never be restored.
local C = {}
local KEY = "pilot_abyss_trip"
local next_save = 0
local fields = {"id","name","instance","sub","sub_instance","entered_at","kills","rare_kills",
    "loot","value","value_ex","deaths","abyss_gates","abyss","stats_base"}
function C.instance(area)
    local ok, id = pcall(area.get_instance_id, area)
    if ok and id and id ~= 0 then return tostring(id) end
end

function C.clear()
    next_save = 0
    pcall(core.storage.set, KEY, nil)
end

function C.save(m, now, force)
    if not m or m.story or m.finished or not m.instance or not m.abyss_gates then return end
    if not force and now < next_save then return end
    next_save = now + 5000
    local row = { at = os.time(), elapsed = math.max(0, now - m.started), pits = {} }
    for _, k in ipairs(fields) do row[k] = m[k] end
    if m.stats_base then
        row.stats_base = table.clone(m.stats_base)
        row.stats_base.started = math.max(0, now - m.stats_base.started)
    end
    for id, pit in pairs(m.abyss_pits or {}) do
        table.insert(row.pits, { id = id, x = pit.x, y = pit.y, state = pit.state, entered = pit.entered, dest = pit.dest })
    end
    local ok, saved = pcall(core.storage.set, KEY, row)
    if not ok or saved == false then core.log("Bot: could not save Abyss trip") end
end

function C.restore(area, now)
    local ok, r = pcall(core.storage.get, KEY)
    if not ok or type(r) ~= "table" or not r.instance or not r.entered_at or not r.elapsed then return end
    local age = os.time() - (r.at or 0)
    if age < 0 or age > 3600 then return end
    local id, instance = area:get_id(), C.instance(area)
    if not instance then return end
    local parent = id == r.id and instance == r.instance
    if not parent and not (id == r.sub and instance == r.sub_instance) then return end
    local m = { started = now - r.elapsed, abyss_pits = {}, story = false }
    for _, k in ipairs(fields) do m[k] = r[k] end
    if m.stats_base then
        m.stats_base = table.clone(m.stats_base)
        m.stats_base.started = now - r.stats_base.started
    end
    for _, pit in ipairs(r.pits or {}) do m.abyss_pits[pit.id] = pit end
    if parent then m.sub, m.sub_instance = nil, nil end
    next_save = 0
    return m, parent and r.sub ~= nil
end

return C
