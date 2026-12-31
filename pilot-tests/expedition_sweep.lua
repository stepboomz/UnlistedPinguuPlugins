-- Insert expedition.lua at MODULE without its final return, like detonator.lua.
local saved,moves=nil,0
local function require(name)
    if name=="bot.move" then return {to=function()moves+=1 return "moving"end} end
    return {}
end
local core={log=function()end,storage={set=function(_,row)saved=row end,get=function()return saved end}}
-- MODULE
local n=0
local function check(v,msg)n+=1 assert(v,msg)end
local function cell(x)return {x=x,y=0}end
local ctx={now=0,area={get_id=function()return "Port" end,get_instance_id=function()return 123 end},pos=cell(220),mcfg=function()return {chain_wait=3}end}
local cells={cell(0),cell(100),cell(200),cell(300),cell(400)}
local s={explosives={},remnants={}}
local c=chain_start(ctx,0,cells,1)
st.fired[0]=true
local function tick(t,monsters)
    ctx.now=t
    Sweep.observe(ctx,s,c,30,monsters or {})
end
local r={pos=cell(215),id=1110,state=5,targetable=true}
s.remnants={r}
for t=0,3000,1000 do tick(t)end
check(c.i==3 and not c.done[3],"nearest unfinished rune still running")
r.state=6
tick(4000)
check(not c.done[3],"unclaimed reward")
r.state=7
local mob={pos=cell(214),entity={is_alive=function()return true end,is_targetable=function()return true end}}
tick(5000,{mob})
check(not c.done[3],"monster still present")
tick(5500)
check(c.done[3] and c.i==4 and not c.done[1],"paid during other work, go to nearest remaining")
check(saved.mask=="00100","sparse progress")
st=fresh()
c=chain_of(ctx,s,{index=0,deployed=cells})
check(st.fired[0] and c.i==4 and c.done[3] and not c.done[2],"resume without assuming prefix")
local live={pos=cells[1],entity={get_state_machine=function()return {activated=0}end}}
s.explosives={live}
ctx.pos=cell(400)
for t=6000,10000,1000 do tick(t)end
check(c.i==1 and not c.done[5],"respect live fuse")
s.explosives={}
tick(11000)
tick(12000)
ctx.pos=cell(100)
tick(13000)
check(not c.done[5],"brief pass does not count")
ctx.pos=cell(400)
tick(14000)
tick(15000)
check(not c.done[5],"time away does not count")
tick(16000)
check(c.done[5],"time watched adds up")
tick(17000)
check( c.i==4,"no trip to point three")
ctx.pos=cell(300)
s.remnants={{pos=cell(300),state=3}}
for t=18000,26000,1000 do tick(t)end
check(not c.done[4],"extended spawn wait")
tick(27000)
check(c.done[4] and c.i==2,"skip checked cells")
ctx.pos=cell(100)
for t=28000,31000,1000 do tick(t)end
check(c.i==1,"last remaining")
ctx.pos=cell(0)
for t=32000,35000,1000 do tick(t)end
check(not chain_pending(0) and moves==0,"no extra travel")
check(not chain_frontier({{entity={get_state_machine=function()return {activated=1}end}}}),"spent object is not a frontier")
check(chain_frontier({live})==live,"keep live explosive")
st=fresh()
c=chain_of(ctx,s,{index=0,deployed=cells})
check(c and not chain_pending(0),"completed chain stays finished after reload")
-- Grazed Prairie 2027-01-01: everything died from one spot, then every charge was visited again
local spread={cell(5),cell(50),cell(95),cell(140)}
c=chain_start(ctx,7,spread,1)
s.remnants={}
ctx.pos=cell(50)
mob.pos=cell(90)
for t=40000,46000,400 do tick(t,{mob})end
check(c.done[1] and c.done[2] and not c.done[3],"a monster keeps only its own charge open")
tick(46400)
check(c.done[3] and not c.done[4] and c.i==4 and moves==0,"no second round, only the far one is left")
ctx.area.get_instance_id=function()return 124 end
st=fresh()
check(not chain_of(ctx,s,{index=0,deployed=cells}),"do not reuse completed cells in another Port instance")
return n
