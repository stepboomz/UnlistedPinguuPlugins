-- Inject modules/expedition.lua without return M. No live inputs. Cells are those of
-- the Flotsam run that waited 178 s at explosion 1/5.
local logs={}
local mover={}
local me={life=1}
local function require(name)
    if name=="bot.move" then return mover end
    if name=="bot.act" then return {pool_share=function(m)return m.life end} end
    return {}
end
local core={log=function(t)logs[#logs+1]=t end,storage={set=function()end,get=function()end},
    object_manager={get_entities=function()return {}end},league={expedition={get_state=function()return {}end}},
    nav={is_reachable=function()return true end,find_walkable_cell=function(x,y)return {x=x,y=y}end}}
-- MODULE
explosion_range=function()return 30 end
local cells={{x=1713,y=1648},{x=1793,y=1610}}
local pos={x=1716,y=1643}
local function walk(to,near)
    local n=dist(pos,to) if n<=near then return true end
    local k=math.min(1,4/n) pos.x+=(to.x-pos.x)*k pos.y+=(to.y-pos.y)*k
end
mover.to=function(_,cell,_,o)return walk(cell,o.near or 6) and "arrived" or "moving" end
local works=true
local r={id=1092,state=6,targetable=true,pos={x=1684,y=1645},entity={}}
local ctx={now=0,pos=pos,me=me,mcfg=function()return {chain_wait=3}end,get=nil,
    area={get_id=function()return "Flotsam"end,get_instance_id=function()return 1 end},
    act={interact=function(_,e)assert(e==r.entity) if walk(r.pos,6) and works then r.state,r.targetable=7,false end return "running" end}}
local task={key="exped_cleanup:0",data={index=0}}
local s={explosives={},remnants={r}}
local c
local function start(done2)
    st=fresh() logs={} pos.x,pos.y=1716,1643 r.state,r.targetable=6,true
    st.fired[0]=true
    c=chain_start(ctx,0,cells,1) c.done[2]=done2
end
local function run(limit)
    local t0=ctx.now
    while ctx.now-t0<limit do
        ctx.now+=200 r.distance=dist(pos,r.pos)
        Sweep.observe(ctx,s,c,explosion_range(ctx),{})
        if not chain_pending(0) then return (ctx.now-t0)/1000 end
        follow_chain(ctx,task,s,c)
        if not chain_pending(0) then return (ctx.now-t0)/1000 end
    end
end
assert(dist(pos,r.pos)>30 and dist(cells[1],r.pos)<=30,"the gap between both ranges")
start(true)
local fast=run(180000)
assert(fast and fast<12,"takes the reward and goes on: "..tostring(fast))
assert(r.state==7)
-- reward that can never be taken
start(true) works=false
local slow=run(180000)
assert(slow and slow<40,"bounded: "..tostring(slow))
local n=0 for _,l in ipairs(logs)do if l:find("cannot be taken")then n+=1 end end
assert(n==1)
works=true
-- low life: recover first, take it afterwards
start(true) me.life=0.2
assert(run(5000)==nil and r.state==6)
me.life=1
assert(run(20000) and r.state==7)
-- a rune of another explosion is left to that explosion
start(false) r.pos={x=1793,y=1630}
local x=pos.x follow_chain(ctx,task,s,c)
assert(pos.x==x and c.hold,"holds here first")
-- live charge: keep away
start(true) r.pos={x=1684,y=1645}
s.explosives={{pos=cells[1],entity={get_state_machine=function()return {activated=0}end}}}
ctx.now+=200 r.distance=dist(pos,r.pos) follow_chain(ctx,task,s,c)
assert(r.state==6 and not st.claims,"not next to a live charge")
-- the next charge still burns beside the rune: wait for it, then take the reward
start(true)
local burning={activated=0}
s.explosives={{pos={x=1670,y=1640},entity={get_state_machine=function()return burning end}}}
assert(run(4000)==nil and r.state==6 and not st.claims,"not beside the next live charge")
burning.activated=1
assert(run(20000) and r.state==7,"takes it after the blast")
return string.format("claim OK: %.1f s, impossible reward given up after %.1f s",fast,slow)
