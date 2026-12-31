-- Inject libs/bot/hud_totals.lua at the marker.
local store
local core={storage={get=function()return store end,set=function(k,v)store=v end}}
local S=(function()
-- MODULE
end)()
local s=S.load()
s.started,s.maps,s.value,s.deaths,s.loot,s.value_ex=1000,4,2.4,3,8,123
S.stop(s,61000)
assert(S.elapsed(s,120000)==60000 and s.maps==4)
s.started=121000
assert(S.elapsed(s,150000)==89000 and s.deaths==3)
S.save(s,151000,true)
local r=S.load()
assert(not r.started and r.elapsed==90000 and r.loot==8 and r.value==2.4 and r.value_ex==123)
S.reset(s,155000)
assert(s.started==121000 and S.elapsed(s,156000)==1000 and s.value==0 and s.maps==0)
S.stop(s,157000)
assert(S.load().elapsed==2000)
S.reset(s,158000)
assert(S.load().elapsed==0 and not s.started and S.elapsed(s,200000)==0)
return true
