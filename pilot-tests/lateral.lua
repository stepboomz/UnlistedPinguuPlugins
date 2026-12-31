-- Inject libs/bot/circle.lua at MODULE. No game inputs.
local pos={x=20,y=0}
local target={x=0,y=0,id=1}
local blocked,unsafe,fenced=false,false,false
local now=100
local nav={
    grid_to_world=function(x,y)return {x=x,y=y}end,
    raycast=function()return {blocked=blocked}end,
    find_walkable_cell=function(x,y)return {x=x,y=y}end,
    get_danger=function(p)return {in_danger=unsafe and p.y>0}end,
}
local core={nav=nav,object_manager={get_local_player=function()return {get_position=function()return pos end}end},
    get_update_time=function()return now end,log=function()end}
local issued
local move={dist=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end,
    fenced=function()return fenced end,issue=function(cell)issued=cell return true end}
local function require(name)
    if name=="snapshot" then return {threats=function()return {}end} end
    return move
end
local circle=(function()
-- MODULE
end)()
local ctx={cfg={clearing={back_forth=true}},pilot={target_id=function()return 1 end,casting=function()return false end}}
for i=1,8 do
    ctx.now,ctx.pos=now,pos
    assert(circle.step(ctx,target,25))
    assert(issued.x==19 and issued.y==(i%2==1 and 10 or -10),"walking drift")
    pos=issued
    now+=400
end
for i=1,10 do
    local cell=circle.roll_target(target)
    assert(cell.x==19 and cell.y==-pos.y,"roll must reverse on same line")
    pos=cell
    now+=450
end
unsafe=true
assert(circle.roll_target(target)==nil,"do not keep rolling outward when return is unsafe")
pos={x=20,y=0}
assert(circle.roll_target(target).y<0)
unsafe=false
blocked=true
assert(circle.roll_target(target)==nil)
blocked=false
fenced=true
assert(circle.roll_target(target)==nil)
fenced=false
local a=circle.cross(pos,target,2,now,10,false,true)
local b=circle.cross(a,target,2,now+200,10,false,true)
assert(a.x==b.x and a.y==-b.y)
circle.reset()
ctx.cfg.clearing.back_forth=false
ctx.now,ctx.pos=now,pos
assert(circle.step(ctx,target,25) and move.status=="circling the target")
return "walk, roll, remnant, danger, wall, fence and legacy mode OK"
