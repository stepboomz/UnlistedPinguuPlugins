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
local move={ROLL_LENGTH=20,dist=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end,
    fenced=function()return fenced end,issue=function(cell)issued=cell return true end}
local function require(name)
    if name=="bot.evade.blasts" then return {over=function()return false end,safe_path=function()return true end} end
    if name=="snapshot" then return {threats=function()return {}end} end
    return move
end
local circle=(function()
-- MODULE
end)()
local ctx={cfg={clearing={back_forth=true}},pilot={target_id=function()return 1 end,casting=function()return false end}}
ctx.pos,ctx.now=pos,now
assert(circle.step(ctx,target,25))
assert(issued.x==10 and issued.y==0,"approach on axis")
pos=issued
for i=1,10 do
    local cell=circle.roll_target(target)
    assert(cell and cell.x==-pos.x and cell.y==0,"roll through and reverse")
    pos=cell
    now+=450
end
ctx.pos,ctx.now=pos,now
issued=nil
circle.step(ctx,target,25)
assert(not issued,"must not strafe while close")
pos={x=45,y=0}
assert(circle.roll_target(target).x==25,"close gap on distant target")
pos={x=0,y=0}
assert(not circle.roll_target(target),"no arbitrary direction on overlap")
pos={x=0,y=-10}
unsafe=true
assert(circle.roll_target(target)==nil,"unsafe landing")
unsafe=false
assert(circle.roll_target(target).y==10)
pos={x=6,y=8}
local diag=circle.roll_target(target)
assert(diag.x==-6 and diag.y==-8)
target.x,target.y,target.id=6,18,2
local switched=circle.roll_target(target)
assert(switched.x==6 and switched.y==28,"use new target position")
target.x,target.y,target.id=0,0,1
pos={x=20,y=0}
blocked=true
assert(circle.roll_target(target)==nil)
blocked=false
fenced=true
assert(circle.roll_target(target)==nil)
fenced=false
local a=circle.remnant_step(pos,target,2,now)
local b=circle.remnant_step(a,target,2,now+200)
assert(a.x==b.x and a.y==-b.y)
circle.reset()
ctx.cfg.clearing.back_forth=false
ctx.now,ctx.pos=now,pos
assert(circle.step(ctx,target,25) and move.status=="circling the target")
return "walk, roll, remnant, danger, wall, fence and legacy mode OK"
