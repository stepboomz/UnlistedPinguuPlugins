-- Inject modules/clear.lua at MODULE. No game actions.
local function require() return {log=function()end} end
local completed,dead,remaining=false,false,false
local core={quests={is_flag_set=function(key)
    if key=="MapComplete" then return completed end
    return dead
end},league={get_objectives=function(q)
    if q.which=="required" then
        if remaining then return {{id="MapBoss",completed=false}} end
        return {}
    end
    return {{id="MapBoss",completed=dead and not remaining}}
end}}
local clear=(function()
-- MODULE
end)()
local ctx={now=0,cfg={clearing={require_completed=true,explore_pct=75}}}
assert(not clear.map_boss_done(ctx))
completed=true
ctx.now=1100
assert(not clear.map_boss_done(ctx))
dead,remaining=true,true
ctx.now=2200
assert(not clear.map_boss_done(ctx))
remaining=false
ctx.now=3300
assert(clear.map_boss_done(ctx))
return true
