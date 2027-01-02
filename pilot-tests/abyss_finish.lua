-- Inject route.lua, tasks.lua and modules/abyss.lua at the markers. No game actions.
local now,state,visible,chest,gate=0,1,true,false,false
local paths={}
local pit={get_id=function()return 1021 end,get_position=function()return {x=1391,y=517} end,
    get_transitionable=function()return {state=state} end}
local reward={get_id=function()return 222 end,get_position=pit.get_position,
    get_path=function()return "Metadata/Chests/Abyss/AbyssChestGeneric" end,
    is_opened=function()return false end,is_targetable=function()return true end,get_rarity=function()return "magic" end}
local door={get_id=function()return 333 end,get_position=pit.get_position,get_target_area=function()return "Abyss_Depths3" end}
local core={data={},log=function()end,get_update_time=function()return now end,
    nav={is_reachable=function()return false end,find_walkable_cell=function(x,y,r)
        table.insert(paths,r) return {x=x+r,y=y} end},
    object_manager={get_entity=function()return pit end,get_entities=function(q)
        if q.kind=="chest" then return chest and {reward} or {} end
        if q.path_prefix:find("Transition") then return gate and {door} or {} end
        return visible and {pit} or {}
    end}}
local Trip=(function()
-- TRIP
end)()
local route=(function()
-- ROUTE
end)()
local function require(name)
    if name=="snapshot" then return {threats=function()return {} end} end
    if name=="bot.route" then return route end
    if name=="bot.move" then return {stop_moving=function()end,dist=function(a,b)return math.abs(a.x-b.x) end,to=function()return "fail","no path" end} end
    if name=="bot.act" then return {position=pit.get_position} end
    if name=="bot.store" then return {module=function()return {} end} end
    return {log=function()end}
end
local tasks=(function()
-- TASKS
end)()
local abyss=(function()
-- MODULE
end)()
local map={id="MapCaldera"}
local mc={troves=true,enter_depths=true}
local ctx={area={get_id=function()return map.id end},map=map,bot={map=map,by_id={abyss=abyss}},
    allows=function()return true end,mcfg=function()return mc end,priority=function()return 1 end,
    pos={x=1656,y=402},cfg={clearing={}},score=tasks.score,tasks=tasks,log_once=function(_,err)error(err)end}
local n=0
local function check(v) n+=1 assert(v,"check "..n) end
local function tick(ms,done)
    now,ctx.now=ms,ms
    return tasks.collect({abyss},ctx,done)[1]
end
tasks.reset()
check(not tick(0,false))
visible=false
local t=tick(10,true)
check(t and t.entity_id==1021 and t.collect and abyss.hold_exit(ctx))
abyss.on_area(ctx.area)
tasks.reset()
for i=1,3 do
    local a=tick(i*500,true)
    check(a and a.entity_id==1021)
    check(tasks.run(tasks.choose({a}),ctx)=="fail")
end
check(paths[1]==18 and paths[2]==38)
check(not tick(2000,true) and abyss.hold_exit(ctx))
check(not tick(5600,true) and not abyss.hold_exit(ctx))
visible,state,chest=true,4,true
check(tick(6000,true).kind=="abyss_chest" and abyss.hold_exit(ctx))
chest,gate=false,true
check(tick(6500,true).kind=="abyss_enter" and abyss.hold_exit(ctx))
mc.enter_depths=false
check(not tick(7000,true))
check(not tick(11000,true) and not abyss.hold_exit(ctx))
map={id="MapCaldera"}
ctx.map,ctx.bot.map=map,map
abyss.on_area(ctx.area)
tasks.reset()
visible,gate=false,false
check(not tick(12000,true) and not abyss.hold_exit(ctx))
visible,state=true,1
check(tick(13000,true).entity_id==1021 and abyss.hold_exit(ctx))
state=4
check(not tick(13500,true) and abyss.hold_exit(ctx))
chest=true
check(tick(16000,true).kind=="abyss_chest")
chest=false
check(not tick(16500,true) and abyss.hold_exit(ctx))
check(not tick(20100,true) and not abyss.hold_exit(ctx))
map={id="MapCaldera"}
ctx.map,ctx.bot.map=map,map
abyss.on_area(ctx.area)
tasks.reset()
visible,state,gate,mc.enter_depths=true,2,true,true
ctx.pos=pit.get_position()
ctx.act={interact=function()return "sent" end}
local enter=tick(21000,true)
check(enter and enter.kind=="abyss_enter")
check(tasks.run(tasks.choose({enter}),ctx)=="running")
check(not map.abyss_pits[1021].entered)
abyss.on_area({get_id=function()return "Abyss_Depths3" end})
abyss.on_area(ctx.area)
tasks.reset()
visible=false
door.get_id=function()return 334 end
check(not tick(22000,true) and map.abyss.closed==1 and map.abyss.total==1)
visible,state,gate=true,1,false
pit.get_id=function()return 1022 end
check(tick(23000,true).entity_id==1022 and map.abyss.closed==1 and map.abyss.total==2)
-- A non-Abyss atlas strategy still waits for pits, even with a cached boss route.
core.league={get_objectives=function()return {} end}
mc.explore=true
ctx.abyss_first=abyss.boss_order(ctx)
check(ctx.abyss_first)
local dead=false
local clear={id="clear",boss_state=function()return "unknown" end,map_boss_done=function()return dead end}
ctx.bot.by_id.clear=clear
local hint={module=clear,key="boss_hint:1",kind="goto",cell={x=1400,y=517},score=900}
local boss={module=clear,key="fight:3",boss=true,kind="fight",cell=hint.cell,score=990}
local live={module=clear,key="fight:4",boss=true,engaged_boss=true,kind="fight",cell=hint.cell}
local loot={module={id="loot"},kind="loot",key="loot:1",cell=hint.cell}
local far={module=loot.module,kind="loot",key="loot:2",cell={x=1650,y=517}}
local order=abyss.order_tasks(ctx,{hint,boss,live,loot})
check(#order==2 and order[1]==live and order[2]==loot)
local pending=tasks.proposals[1]
local spot={module=clear,key="boss_spot",kind="boss",cell=hint.cell}
check(abyss.near_pit(spot.cell) and not abyss.near_pit(far.cell))
check(abyss.order_tasks(ctx,{pending,boss})[1]==boss)
check(abyss.order_tasks(ctx,{pending,spot})[1]==spot)
check(abyss.order_tasks(ctx,{pending,hint})[1]==pending)
boss.unreachable=true
check(abyss.order_tasks(ctx,{pending,boss})[1]==pending)
boss.unreachable=nil
boss.cell=far.cell
check(abyss.order_tasks(ctx,{pending,boss})[1]==pending)
boss.cell=hint.cell
map.abyss_pits[1022].state=2
check(abyss.order_tasks(ctx,{pending,boss})[1]==pending)
map.abyss_pits[1022].state=1
-- Port: the arena marker exists before a boss fight is proposed.
local spots={far.cell,spot.cell}
check(abyss.pit_boss_spot(spots,{})==2)
check(not abyss.pit_boss_spot(spots,{[2]=true}))
local savedPos,savedTime=ctx.pos,ctx.now
ctx.pos=pending.cell
pending.state={}
check(abyss.run(pending,ctx)=="running")
ctx.now+=4999
check(abyss.run(pending,ctx)=="running" and not abyss.probing_boss())
ctx.now+=1
check(abyss.run(pending,ctx)=="running" and abyss.probing_boss())
check(abyss.order_tasks(ctx,{pending,hint})[1]==hint)
check(abyss.pit_boss_spot({{x=1581,y=517}},{})==1)
check(not abyss.pit_boss_spot({far.cell},{}))
ctx.pos,ctx.now=savedPos,savedTime
dead=true
check(abyss.order_tasks(ctx,{boss,pending})[1]==pending)
check(not abyss.boss_cleanup(ctx,{hint,loot}))
state=4
tick(25000,false)
check(abyss.before_boss(ctx))
tick(30000,false)
check(not abyss.before_boss(ctx))
dead=false
check(not abyss.boss_cleanup(ctx,{hint}))
check(#abyss.order_tasks(ctx,{boss,hint})==2)
dead=true
ctx.bot.by_id.device={hold_exit=function()return true end}
check(not abyss.boss_cleanup(ctx,{hint}))
ctx.bot.by_id.device=nil
local near,ready=abyss.boss_cleanup(ctx,{hint,far,loot})
check(#near==1 and near[1]==loot and not ready)
ctx.now=32100
near,ready=abyss.boss_cleanup(ctx,{hint,far})
check(#near==0 and ready)
ctx.now=32200
abyss.boss_cleanup(ctx,{loot})
ctx.now=32400
near,ready=abyss.boss_cleanup(ctx,{})
check(not ready)
map.sub="Abyss_Depths3"
check(not abyss.boss_order(ctx))
map.sub=nil
mc.explore=false
check(not abyss.boss_order(ctx))
-- A reloaded module has no in-memory transition cache. Reuse the verified
-- entrance records only for the original map or its exact Depths instance.
if Trip then
    local saved
    core.storage={set=function(_,v)saved=v return true end,get=function()return saved end}
    local parent={get_id=function()return map.id end,get_instance_id=function()return 91 end}
    local depths={get_id=function()return "Abyss_Depths3" end,get_instance_id=function()return 92 end}
    map.instance,map.sub,map.sub_instance="91","Abyss_Depths3","92"
    map.name,map.entered_at,map.started,map.loot,map.kills="Caldera",12345,1000,20,400
    map.stats_base={started=8000,loot=7}
    Trip.save(map,33000,true)
    check(saved and #saved.pits==2)
    local resumed=Trip.restore(depths,50000)
    check(resumed and resumed.entered_at==12345 and resumed.started==18000 and resumed.loot==20)
    check(resumed.stats_base.started==25000 and resumed.abyss_pits[1021].entered)
    local other={get_id=parent.get_id,get_instance_id=function()return 93 end}
    check(not Trip.restore(other,50000))
    local wrong={get_id=depths.get_id,get_instance_id=function()return 93 end}
    check(not Trip.restore(wrong,50000))
    local back,returned=Trip.restore(parent,60000)
    check(returned and back.sub==nil and back.kills==400)
    map=back
    ctx.map,ctx.bot.map,ctx.area=map,map,parent
    ctx.abyss_first,mc.explore,gate,visible=false,false,true,false
    abyss.on_area(parent)
    tasks.reset()
    door.get_id=function()return 665 end
    door.get_position=function()return {x=1394,y=517}end
    check(not tick(61000,true))
    door.get_position=function()return {x=1570,y=517}end
    check(tick(62000,true).kind=="abyss_enter")
    Trip.clear()
    check(not Trip.restore(parent,63000))
end
-- Caldera: pit and seal are 34 cells apart. A distant seal must not preempt it.
tasks.reset()
local hole={kind="abyss_pit",key="abyss_pit:2305",cell={x=2231,y=1368},score=100}
local seal={kind="essence",key="essence:2230",data={x=2252,y=1395},score=5}
local far={kind="essence",key="essence:9",data={x=2340,y=1368},score=10}
check(tasks.choose({hole,far})==hole)
check(tasks.choose({hole,far,seal})==seal)
check(tasks.choose({hole,seal})==seal)
check(tasks.choose({hole})==hole)
tasks.reset()
check(tasks.choose({hole,seal})==seal)
return n
