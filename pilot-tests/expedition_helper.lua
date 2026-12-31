-- Inject modules/expedition.lua without return M. No live inputs.
local sent,released,fired,stops,moves=0,0,0,0,0
local reason
local plugin={id="expedition-helper",enabled=true,loaded=true}
local input={game_focused=true}
local placing,refuse=true,false
local function require(name)
    if name=="bot.move" then return {stop_moving=function()end,to=function()moves+=1 return "moving" end} end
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
local ctx={now=0,pos={x=50,y=50},mcfg=function()return {helper_f5=true}end,
    area={get_id=function()return "Map"end,get_instance_id=function()return 123 end},
    bot={stop=function()error('stops in the middle of a map')end,
    stop_home=function(why)stops+=1 reason=why end,cancel_stop=function(why)assert(why==reason) reason=nil end},act={interact=function(_,e)assert(e==det) fired+=1 return "running" end}}
local task={key="exped_placement:1",data={index=1}}
local function tick(t)
    ctx.now=t
    st.snap,st.snap_at=snap,t
    st.scan,st.scan_at={actors={},encased={}},t
    M.release_helper_key(t)
    if st.helper then return M.helper_tick(ctx) end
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
tick(600)
assert(not M.helper_waiting() and sent==0,"temporary actor lease must not swallow F5")
plugin.actor_lease=false
tick(620)
refuse=true
tick(980)
assert(not M.helper_waiting() and sent==0,"failed F5 must not be marked sent")
refuse=false
tick(1000)
assert(sent==1 and M.helper_waiting())
tick(1250)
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
assert(stops==0 and fired==2 and sent==1,"half a chain is fired, not abandoned")
M.on_area()
plugin.enabled=false
tick(77000)
assert(stops==1 and sent==1 and st.skipped[1])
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
assert(stops==2 and sent==2 and st.skipped[1] and not M.helper_waiting(),"bounded wait without taking over Helper")
-- Helper ends its plan with explosives left over (the 18/20 Grazed Prairie run)
local function chain(n,max)
    exc.max,exc.left,exc.deployed=max,max-n,{}
    for i=1,n do exc.deployed[i]=pos end
end
local function begin(n,max)
    M.on_area()
    used,plugin.actor_lease,input.game_focused=false,false,true
    chain(n,max)
    sent,fired,stops=0,0,0
end
local function span(from,to,stop)
    for t=from,to,200 do tick(t) if stop and stop() then return t end end
end
begin(18,20)
local at=span(200000,300000,function()return fired>0 end)
assert(at and at-200000<35000 and sent==1 and stops==0,"detonates the finished plan: "..tostring(at))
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
assert(fired>0 and sent==2 and stops==0)
-- F5 makes Helper take everything back and place it again
begin(18,20)
span(400000,411000)
assert(sent==1)
chain(0,20) span(411200,418000)
chain(18,20) span(418200,437000)
assert(fired==0,"counts from the last change")
span(437200,442000)
assert(fired>0 and sent==1 and stops==0)
-- Helper is walking, the game is in the background, or the chain broke early
begin(18,20) plugin.actor_lease=true
span(500000,561000)
assert(sent==0 and fired==0 and stops==1 and st.skipped[1] and not M.helper_waiting(),"Helper still owns movement: leave the site")
begin(18,20) input.game_focused=false
span(600000,661000)
assert(sent==0 and fired>0 and stops==0,"fires the chain although the game is in the background")
begin(3,15)
span(700000,759000)
assert(sent==0 and fired==0 and stops==0,"a broken chain is not a finished plan")
span(759200,761000)
assert(fired>0 and stops==1,"fires what is placed, then stops at home")
span(761200,791000)
assert(stops==2 and st.skipped[1] and not M.helper_waiting(),"a switch that does not answer is left")
-- No explosives: leave the site, come back when the game is focused, at most twice
begin(0,20) input.game_focused=false reason=nil
local function gone(t)
    span(t,t+61000,function()return st.skipped[1]end)
    assert(st.skipped[1] and reason=="Expedition Helper F5 not sent: focus the game and close menus")
    return ctx.now
end
local t=gone(800000)
assert(stops==1)
ctx.now=t+60000 Helper.retry(ctx)
assert(st.skipped[1] and reason,"still in the background")
input.game_focused=true
ctx.now=t+61000 Helper.retry(ctx)
assert(not st.skipped[1] and reason==nil,"focused: site is open and the stop is cancelled")
span(t+61200,t+62000)
assert(sent==1 and M.helper_waiting())
begin(0,20)
for i=1,3 do
    input.game_focused=false
    t=gone(900000+i*100000)
    input.game_focused=true
    ctx.now=t+6000 Helper.retry(ctx)
    assert((st.skipped[1]==nil)==(i<3),"try "..i)
end
assert(reason and stops==3)
return "Helper handoff OK, 18/20 fired after "..(at-200000)/1000 .." s"
