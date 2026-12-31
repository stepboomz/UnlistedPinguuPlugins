-- Reconcile ground confirmations and main-inventory changes in either order.
-- A gain may merge several pickups or split across multiple inventory cells.
local Items = require("bot.items")
local Watch = {}
local baseline, owner, credits, next_read
local function clear()
    baseline, owner, credits, next_read = nil, nil, {}, 0
end
clear()
Watch.reset = clear

local function unmatched(name, qty, inventory, now)
    local queue = credits[name] or {}
    local keep = {}
    for _, c in ipairs(queue) do
        if c.until_at >= now then
            if c.inventory ~= inventory and qty > 0 then
                local used = math.min(c.qty, qty)
                qty -= used
                c.qty -= used
            end
            if c.qty > 0 then keep[#keep + 1] = c end
        end
    end
    if qty > 0 then
        keep[#keep + 1] = {qty = qty, inventory = inventory, until_at = now + (inventory and 5500 or 2000)}
    end
    credits[name] = keep
    return qty
end

function Watch.confirm(map, item, now)
    if not baseline or owner ~= map or not item.name then return item end
    local qty = item.stack or 1
    local left = unmatched(item.name, qty, false, now)
    if left == 0 then return nil end
    if left == qty then return item end
    local rest = table.clone(item)
    rest.stack, rest.value, rest.value_ex = left, item.value * left / qty, item.value_ex * left / qty
    return rest
end

function Watch.scan(bot, now, changed)
    local map = bot.map
    if not bot.running or bot.phase ~= "map" or bot.map_new or not map or map.finished or map.story then return end
    if owner ~= map then clear() end
    if not changed and now < next_read then return end
    next_read = now + 1000
    if core.game_ui.is_open("stash") == true then clear() return end
    local cursor = core.inventory.get_items("cursor")
    if cursor and next(cursor) then return end
    local rows = core.inventory.get_items("main")
    if type(rows) ~= "table" then return end
    local counts, sample = {}, {}
    for _, row in ipairs(rows) do
        local name = row.unique_name or row.name or Items.base_name(row)
        if name and name ~= "Gold" and (row.class == "StackableCurrency" or (tonumber(row.max_stack) or 1) > 1) then
            counts[name] = (counts[name] or 0) + (tonumber(row.stack) or 1)
            sample[name] = row
        end
    end
    local before = baseline
    baseline, owner = counts, map
    if not before then return end
    for name, count in pairs(counts) do
        local gain = count - (before[name] or 0)
        if gain > 0 then
            local qty = unmatched(name, gain, true, now)
            if qty > 0 then
                local row = table.clone(sample[name])
                row.stack = qty
                core.log("Bot: inventory gain " .. qty .. "x " .. name)
                bot.record_loot({name = name, stack = qty, visual_id = row.visual_id,
                    value = Items.value(row) or 0, value_ex = Items.value_ex(row) or 0})
                core.log("Bot: picked up " .. (qty > 1 and (qty .. "x ") or "") .. name)
            end
        end
    end
end
return Watch
