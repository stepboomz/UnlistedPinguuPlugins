-- Inject libs/bot/drain.lua at MODULE. No game inputs.
local rows,logs={}, {}
local core={log=function(t)logs[#logs+1]=t end}
local function require()return {threats=function()return rows end}end
local Drain=(function()
-- MODULE
end)()
local ctx={now=0,pos={x=0,y=0},cfg={evade={mana_retreat=true}}}
local v={mana=900,mana_max=978,part=0.4}
local issued,pushed,retreats=0,0,0
local env={hit_at=0,dist=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end,
    retreat=function()retreats+=1 return {x=ctx.pos.x+28,y=0}end,issue=function()issued+=1 end,push=function()pushed+=1 end}
local function pack(n,d,rarity)rows={} for i=1,n do rows[i]={distance=d,health_percent=100,targetable=true,rarity=rarity}end end
local function tick(ms,hit)ctx.now+=ms if hit then env.hit_at=ctx.now end return Drain.step(ctx,v,env)end
pack(20,10)
assert(not tick(100,true),"mana left: fight on")
v.mana=20
assert(tick(100,true) and issued==1 and pushed==1,"leaves the pack")
assert(tick(100) and issued==1,"no command spam")
assert(tick(300) and issued==2 and retreats==1)
ctx.pos.x=26
assert(tick(100) and retreats==2,"next hop")
v.mana=200
assert(tick(100),"keeps going until enough is back")
rows={} local n=issued
local on,note=tick(100)
assert(on and note:find("waiting") and issued==n,"waits out of reach")
v.mana=400
assert(not tick(100),"goes on")
-- never recovers: bounded, then a pause
v.mana=0 pack(6,10)
local t=0
while tick(100,true)do t+=100 assert(t<13000)end
assert(t>=11000)
for i=1,70 do assert(not tick(100,true),"fights during the pause")end
for i=1,20 do if tick(100,true)then t=-1 end end
assert(t==-1,"may retreat again later")
-- when it must stay out of it
Drain.reset() pack(3,10) assert(not tick(100,true),"three weak monsters")
pack(1,10,"unique") assert(tick(100,true),"a boss counts as a pack")
Drain.reset() pack(20,10) env.hit_at=ctx.now-5000 assert(not tick(100),"not being hit")
pack(20,40) assert(not tick(100,true),"far away")
pack(20,10) v.part=0 assert(not tick(100,true),"life build")
v.part=0.4 ctx.cfg.evade.mana_retreat=nil assert(not tick(100,true),"option off")
return "mana retreat OK"
