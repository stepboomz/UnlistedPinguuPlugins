-- Inject bot/stall.lua. These samples do not send any game actions.
local logs,boss,holding,portal,ritual,explored=0,false,false,false,false,0
local core={log=function()logs+=1 end,game_ui={get_boss_bar=function()return {visible=boss}end}}
local W=(function()
-- MODULE
end)()
local m={id="Port",kills=0,loot=0,abyss={closed=0}}
local ctx={map=m,area={get_id=function()return m.sub or m.id end},pos={x=0,y=10},tasks={},
    bot={phase="map",by_id={clear={explored=function()return explored end},
        expedition={holding=function()return holding end},
        abyss={exiting=function()return portal end,in_depths=function()return m.sub=="Abyss_Depths3" end}}}}
local function tick(i,x)
    ctx.now=i*1000
    ctx.pos.x=x or 0
    return W.poll(ctx,function()return ritual end,function()return 0 end)
end
local function quiet(a,b,position)
    for i=a,b do assert(not tick(i,position and position(i)),tostring(i)) end
end
quiet(0,179)
assert(logs==3 and tick(180)=="stationary for 180s")
local function loop(i)return (i%20)*5 end
quiet(0,179,loop)
assert(tick(180,loop(180))=="looping for 180s")
quiet(0,400,function(i)return i*5 end)
W.reset()
quiet(0,170)
m.kills+=1
quiet(171,330)
m.loot+=1
quiet(331,490)
m.abyss.closed+=1
quiet(491,650)
explored=.45
quiet(651,820)
boss=true
quiet(821,1020)
boss,holding=false,true
quiet(1021,1220)
holding,portal=false,true
quiet(1221,1420)
portal,ritual=false,true
quiet(1421,1620)
ritual=false
ctx.tasks.current={kind="bossloot"}
quiet(1621,1820)
ctx.tasks.current=nil
quiet(1821,2000)
assert(tick(2001)=="stationary for 180s")
quiet(0,170)
quiet(201,375)
W.reset()
quiet(376,540)
m.sub="Abyss_Depths3"
quiet(541,720)
assert(tick(721)=="stationary for 180s")
m.sub="Abyss_Boss1"
quiet(0,300)
m.sub=nil
m.story=true
quiet(0,300)
return true
