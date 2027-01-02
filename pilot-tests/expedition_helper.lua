-- Inject modules/expedition.lua without return M. No live inputs.
local sent,released,fired,exits,moves=0,0,0,0,0
local reason,walked,blocked
local rate=300
local plugin={id="expedition-helper",enabled=true,loaded=true}
local input={game_focused=true}
local placing,refuse=true,false
local function require(name)
    if name=="bot.move" then return {stop_moving=function()end,to=function(_,cell)moves+=1 walked=cell return blocked and "fail" or "moving" end} end
    if name=="bot.items" then return {value_ex=function()return rate end} end
    return {}
end
local core={log=function()end,host={get_plugins=function()return {plugin}end},
    storage={set=function()end},league={expedition={get_state=function()return {placing=placing}end}},
    input={get_state=function()return input end,is_key_down=function()return false end,
    hold_key=function(k)assert(k==116) if refuse then return false,"busy" end sent+=1 return true end,
    release_key=function(k)assert(k==116) released+=1 return true end}}
-- MODULE
local pos={x=12,y=1}
local used=false
local det={get_id=function()return 42 end,get_position=function()return pos end,
    is_targetable=function()return not used end,get_state_machine=function()return {}end}
local exc={index=1,max=2,left=2,current=true,deployed={},entity=det,det=pos}
local snap={exc={exc},markers={},remnants={}}
local ctx={now=0,pos={x=50,y=50},mcfg=function()return {helper_f5=true,helper_scout_div=plugin.minimum}end,
    area={get_id=function()return "Map"end,get_instance_id=function()return 123 end},
    bot={stop=function()error('stops in the middle of a map')end,
    next_map=function(why)exits+=1 reason=why end},act={interact=function(_,e)assert(e==det) fired+=1 return "running" end}}
local task={key="exped_placement:1",data={index=1}}
local function tick(t)
    ctx.now=t
    st.snap,st.snap_at=snap,t
    st.scan,st.scan_at={actors={},encased={}},t
    M.release_helper_key(t)
    if st.helper then return M.helper_tick(ctx) end
    local waiting=M.wait_for_f5(ctx)
    if waiting then return waiting end
    return run_expedition(task,ctx)
end
tick(0)
assert(moves==1 and sent==0)
ctx.pos=pos
input.game_focused=false
tick(500)
assert(sent==0 and not M.helper_waiting(),"game placement mode alone is not a Helper start")
input.game_focused=true
plugin.actor_lease=true
tick(1000)
assert(not M.helper_waiting() and sent==0,"temporary actor lease must not swallow F5")
plugin.actor_lease=false
tick(1020)
refuse=true
tick(1380)
assert(not M.helper_waiting() and sent==0,"failed F5 must not be marked sent")
refuse=false
tick(1900)
assert(sent==1 and M.helper_waiting())
tick(2100)
assert(released==1)
exc.deployed={pos}
exc.left=1
tick(2200)
tick(8500)
assert(fired==0 and sent==1)
exc.left=0
exc.deployed[2]=pos
tick(9000)
plugin.actor_lease=true
tick(12500)
assert(fired==0)
plugin.actor_lease=false
tick(13000)
assert(fired==1 and st.records[1] and #st.records[1].locs==2)
used=true
tick(14000)
assert(not M.helper_waiting() and sent==1 and fired==1)
M.on_area()
used=false
exc.deployed={pos}
exc.left=1
tick(15000)
tick(76000)
assert(exits==0 and fired==2 and sent==1,"half a chain is fired, not abandoned")
M.on_area()
plugin.enabled=false
tick(77000)
assert(exits==1 and sent==1 and st.skipped[1])
M.on_area()
exc.deployed,exc.left={},2
plugin.enabled,placing=true,false
tick(78000)
tick(78500)
assert(sent==2 and M.helper_waiting(),"start even when placement UI is closed")
tick(79000)
assert(sent==2 and released==2)
M.on_area()
plugin.actor_lease=true
tick(80000)
tick(141000)
assert(exits==2 and sent==2 and st.skipped[1] and not M.helper_waiting(),"bounded wait without taking over Helper")
-- Helper ends its plan with explosives left over (the 18/20 Grazed Prairie run)
local function chain(n,max)
    exc.max,exc.left,exc.deployed=max,max-n,{}
    for i=1,n do exc.deployed[i]=pos end
end
local function begin(n,max)
    M.on_area()
    used,plugin.actor_lease,input.game_focused=false,false,true
    chain(n,max)
    sent,fired,exits=0,0,0
end
local function span(from,to,stop)
    for t=from,to,200 do tick(t) if stop and stop() then return t end end
end
begin(18,20)
local at=span(200000,300000,function()return fired>0 end)
assert(at and at-200000<35000 and sent==1 and exits==0,"detonates the finished plan: "..tostring(at))
assert(#st.records[1].locs==18)
-- F5 adds more: keep going, ask again only for the new count
begin(12,20)
span(300000,315000)
assert(sent==1 and fired==0)
chain(18,20)
span(315200,330000)
assert(sent==2 and fired==0)
chain(20,20)
span(330200,334000)
assert(fired>0 and sent==2 and exits==0)
-- F5 makes Helper take everything back and place it again
begin(18,20)
span(400000,411000)
assert(sent==1)
chain(0,20) span(411200,418000)
chain(18,20) span(418200,437000)
assert(fired==0,"counts from the last change")
span(437200,442000)
assert(fired>0 and sent==1 and exits==0)
-- Helper is walking, the game is in the background, or the chain broke early
begin(18,20) plugin.actor_lease=true
span(500000,561000)
assert(sent==0 and fired==0 and exits==1 and st.skipped[1] and not M.helper_waiting(),"Helper still owns movement: leave the site")
begin(18,20) input.game_focused=false
span(600000,661000)
assert(sent==0 and fired>0 and exits==0,"fires the chain although the game is in the background")
begin(3,15)
span(700000,759000)
assert(sent==0 and fired==0 and exits==0,"a broken chain is not a finished plan")
span(759200,761000)
assert(fired==0 and exits==1 and not M.helper_waiting(),"abandon the broken chain and request a new map")
begin(0,20)
input.game_focused=false
span(800000,880000)
assert(exits==0 and sent==0 and not st.skipped[1] and st.f5_wait)
input.game_focused=true
input.ui_open=true
assert(tick(1800000):find("close the open menu") and exits==0 and sent==0)
input.ui_open=false
input.ui_waits=true
assert(tick(1800200):find("waiting for game UI"))
input.ui_waits=false
refuse=true
span(1800400,1870000)
assert(exits==0 and sent==0 and not st.skipped[1])
refuse=false
span(1870200,1872000)
assert(sent==1 and exits==0 and M.helper_waiting() and not st.f5_wait)
begin(0,20)
input.game_focused=false
tick(1880000)
assert(st.f5_wait)
begin(0,20)
assert(not st.f5_wait,"a new area must clear the wait")
span(1900000,1902000,function()return M.helper_waiting()end)
M.helper_failed(ctx,"test error")
assert(exits==1 and not M.helper_waiting() and reason=="Expedition Helper: test error")
-- Grand Expedition: inspect real selection and movement before the first F5.
ctx.area.get_id=function()return "ExpeditionLogBook_Prairie" end
ctx.pos=pos
snap.positions={pos}
local function rune(id,x,recipe)
    return {id=id,state=1,pos={x=x,y=1},distance=math.abs(x-pos.x),
        takeable={{recipe=recipe,discovered=true,unlocked=true}}}
end
local cheap=rune(675,20,"4SlotDivineOrb1")
local two=rune(677,100,"6SlotDivineOrb2")
local three=rune(679,210,"6SlotDivineOrb3")
local owned=rune(680,75,"6SlotDivineOrb6")
owned.owner=42
local locked=rune(681,80,"6SlotDivineOrb7")
locked.takeable[1].unlocked=false
snap.remnants={cheap,two,three,owned,locked}
begin(0,19)
tick(2000000)
assert(walked==three.pos and sent==0,"highest eligible reward first")
ctx.pos=three.pos
exc.current=false
tick(2000200)
assert(sent==0)
three.owner=42
tick(2000400)
assert(walked==two.pos and sent==0,"2 Divine is inclusive")
ctx.pos=two.pos
tick(2000600)
tick(2002000)
tick(2002200)
assert(walked==pos and sent==0,"unconfirmed claim must not loop")
ctx.pos,exc.current=pos,true
tick(2002400)
tick(2002800)
assert(sent==1 and M.helper_waiting(),"return to detonator before F5")
begin(0,19)
st.recipe_values={item={at=0,v=600},low={at=0,v=599}}
snap.remnants={rune(41,33,"low"),rune(42,70,"item")}
blocked=true
tick(2100000)
assert(walked==snap.remnants[2].pos,"market value also qualifies")
blocked=false
tick(2100200)
tick(2100600)
assert(sent==1,"no path does not block F5")
begin(0,19)
rate=0
snap.remnants={cheap,two}
walked=nil
tick(2200000)
assert(walked==two.pos,"Divine stacks work without prices")
tick(2213000)
tick(2213200)
tick(2213600)
assert(sent==1,"timeout returns control")
begin(1,19)
walked=nil
tick(2300000)
assert(not walked and sent==0 and M.helper_waiting(),"do not scout a partially placed chain")
begin(0,19)
walked=nil
snap.positions={pos,{x=220,y=1}}
three.owner=nil
snap.remnants={cheap,three,locked,owned}
tick(2400000)
tick(2400400)
assert(sent==1 and not walked,"ignore other sites and skip cheap, locked or claimed rewards")
snap.positions={pos}
snap.remnants={two}
function plugin.check_thresholds()
    for i,limit in ipairs({2.1,2,1.5,0}) do
        begin(0,19)
        plugin.minimum,walked=limit,nil
        local t=2500000+i*10000
        tick(t)
        tick(t+500)
        if limit==0 or limit>2 then
            assert(not walked and sent==1,"disabled or below configured minimum")
        else
            assert(walked==two.pos and sent==0,"inclusive configurable threshold")
        end
    end
end
plugin.check_thresholds()
return "Helper recovery and configurable valuable remnant scouting OK"
