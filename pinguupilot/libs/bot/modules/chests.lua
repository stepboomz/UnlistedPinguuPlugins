local Pickup = require("bot.pickup")

local RANK = { normal = 1, magic = 2, rare = 3, unique = 4 }
local RARITIES = { "normal", "magic", "rare", "unique" }
local LEAGUE = { "Breach", "Vaal", "Supply", "Conqueror", "Expedition" }

local function opened(e)
    if e:is_opened() == true then return true end
    local c = e:get_chest()
    return c ~= nil and c.opened == true
end

local function animated_strongbox(e)
    local ok, ap = pcall(e.get_animated_path, e)
    return ok and type(ap) == "string" and ap:find("Strongbox", 1, true) ~= nil
end

local function interaction(e)
    local ok, ip = pcall(e.get_interaction_point, e, { radius = 12 })
    return ok and type(ip) == "table" and ip or {}
end

local noted = {}

-- Behind a wall or a gate that is still closed. The game reports the range through the
-- wall, so clicking never works. Asked again on every scan: the way may open later.
local function walled(e, row, ip)
    if ip.status ~= "unreachable" then return false end
    local ok, way = pcall(core.nav.is_reachable, { x = math.floor(row.x), y = math.floor(row.y) }, 12, { links = true })
    if not ok or way ~= false then return false end
    if not noted[row.id] then
        noted[row.id] = true
        core.log(string.format("Bot: %s at %.0f,%.0f is behind a wall, leaving it until there is a way", tostring(e:get_path()), row.x, row.y))
    end
    return true
end

local function eligible(e, c)
    if c.opened or c.open_on_damage or c.strongbox or c.locked == true then return false end
    if e:is_targetable() == false then return false end
    local path = tostring(c.path or e:get_path() or "")
    if path:find("Abyss", 1, true) or path:find("PlayerHideoutRewardChest", 1, true) then return false end
    if path:find("Strongbox", 1, true) or path:find("StrongBox", 1, true) or animated_strongbox(e) then return false end
    return true, path
end

return Pickup.module({
    id = "chests",
    name = "Chests",
    icon = "package",
    text = "Opens unopened, unlocked chests of at least the chosen rarity (strongboxes and Abyssal Troves are left to their own modules).",
    priority = "chests", priority_label = "Chest", priority_default = 1.0,
    defaults = { enabled = true, min_rarity = "magic", league_any = true, radius = 70 },
    on_area = function() noted = {} end,
    scan = function(ctx, mc)
        local out = {}
        local min = RANK[mc.min_rarity] or 2
        for _, e in ipairs(core.object_manager.get_entities({ kind = "chest", max_distance = mc.radius }) or {}) do
            local okC, c = pcall(e.get_chest, e)
            if okC and type(c) == "table" then
                local ok, path = eligible(e, c)
                if ok then
                    local league = false
                    for _, k in ipairs(LEAGUE) do
                        if path:find(k, 1, true) then league = true break end
                    end
                    if (RANK[c.rarity or "normal"] or 1) >= min or (league and mc.league_any) then
                        local row = Pickup.entity_row(e, "Open " .. tostring(c.name or "chest"), 100)
                        if row then
                            row.league = league
                            local ip = interaction(e)
                            row.closed = walled(e, row, ip)
                            if ip.in_range == true and not row.closed then
                                row.interrupt = true
                                row.force = true
                                row.base = 600
                            end
                            out[#out + 1] = row
                        end
                    end
                end
            end
        end
        return out
    end,
    finished = function(e)
        if opened(e) then return true end
        local ok, c = pcall(e.get_chest, e)
        return ok and type(c) == "table" and c.locked == true
    end,
    finish_after_send = true,
    max_sends = 4,
    settings = function(mc, W)
        require("bot.choices").named(mc, "min_rarity", "Open chests from", RARITIES, W.RARITIES)
        W.toggle(mc, "league_any", "Always open league chests", "Breach, Vaal, supply and Expedition")
        W.number(mc, "radius", "Search within", { min = 20, max = 200, unit = "cells" })
    end,
})
