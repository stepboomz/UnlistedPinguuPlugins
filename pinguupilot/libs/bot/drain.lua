-- Mana takes damage before life for some builds. Once it is gone the next hits go
-- straight to life, so the bot leaves the pack until some of it is back.
local Drain = {}

local LOW, BACK = 0.10, 0.35
local HIT_MS = 2000
local PACK_CELLS, PACK = 22, 4
local AWAY_CELLS = 45
local LIMIT_MS, PAUSE_MS = 12000, 8000
local WEIGHT = { rare = 2, unique = 4 }

local s = { again = -math.huge }

function Drain.reset()
    s = { again = -math.huge }
end

local function pressure(range)
    local n = 0
    for _, t in ipairs(require("snapshot").threats({ range = AWAY_CELLS, limit = 40 }) or {}) do
        if t.distance <= range and t.targetable ~= false and (t.health_percent == nil or t.health_percent > 0) then n += WEIGHT[t.rarity] or 1 end
    end
    return n
end

local function stop(now, why, share)
    s.since, s.cell, s.sent = nil, nil, nil
    s.again = why == "time" and now + PAUSE_MS or -math.huge
    core.log(string.format("Bot: mana at %d%%, %s", math.floor(share * 100), why == "time" and "it does not come back quickly enough, going on" or "going on"))
    return false
end

-- env: hit_at, retreat(ctx) -> cell, issue(cell), push(ctx, cell), dist(a, b)
function Drain.step(ctx, v, env)
    local now = ctx.now
    if ctx.cfg.evade.mana_retreat ~= true or v.part <= 0 or v.mana_max <= 0 then
        s.since = nil
        return false
    end
    if s.seen and now - s.seen > 3000 then s.since = nil end
    s.seen = now
    local share = v.mana / v.mana_max
    if not s.since then
        if share >= LOW or now < s.again or now - env.hit_at > HIT_MS or pressure(PACK_CELLS) < PACK then return false end
        s.since, s.cell, s.sent = now, nil, nil
        core.log(string.format("Bot: mana at %d%% with a pack around, stepping back until it recovers", math.floor(share * 100)))
    end
    if share >= BACK then return stop(now, "back", share) end
    if now - s.since > LIMIT_MS then return stop(now, "time", share) end
    if pressure(AWAY_CELLS) == 0 then
        s.cell = nil
        return true, "out of reach, waiting for mana"
    end
    if not s.cell or env.dist(ctx.pos, s.cell) < 6 or now - s.cell_at > 2500 then
        s.cell, s.cell_at, s.sent = env.retreat(ctx), now, nil
    end
    if not s.cell then return false end
    if not s.sent or now - s.sent > 300 then
        env.issue(s.cell)
        s.sent = now
    end
    env.push(ctx, s.cell)
    return true, "mana is gone, leaving the pack"
end

return Drain
