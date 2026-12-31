-- Inject modules/expedition.lua without return M. No live inputs.
local sent,released,fired,stops,moves=0,0,0,0,0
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
    bot={stop=function()stops+=1 end},act={interact=function(_,e)assert(e==det) fired+=1 return "running" end}}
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
assert(stops==1 and fired==1 and sent==1)
M.on_area()
plugin.enabled=false
tick(77000)
assert(stops==2 and sent==1)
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
assert(stops==3 and sent==2 and not M.helper_waiting(),"bounded wait without taking over Helper")
return "Helper handoff OK"
