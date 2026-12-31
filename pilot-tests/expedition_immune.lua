-- Insert expedition.lua at MODULE without its final return. All SDK calls are mocked.
-- Sloughed Gully 2027-01-01: The Brood Queen, targetable, burrowed, cannot be damaged.
local near=true
local function require(name)
    if name=="bot.move" then return {to=function()return near and "arrived" or "moving" end} end
    return {}
end
local list={}
local core={log=function()end,storage={set=function()end},nav={is_reachable=function()return true end,get_path_costs=function()end},
    object_manager={get_entities=function(q)return q.kind=="monster" and list or {} end,get_entity=function()return list[1]end}}
-- MODULE
local safe=true
local function mob(id,x)
    return {get_id=function()return id end,get_position=function()return {x=x,y=0}end,is_alive=function()return true end,is_targetable=function()return true end,
        is_hostile=function()return true end,cannot_be_damaged=function()return id==1 and safe end,get_path=function()return MONSTER_PREFIX.."X" end,get_animated_path=function()return ""end}
end
reachable=function()return true end
local ctx={now=0,pos={x=0,y=0},pilot={reach=function()return 12 end},bot={is_ignored=function()return false end,ignore=function()error("never ignored for good")end}}
local task={key="k"}
list={mob(1,13)}
local function wait(from,to)
    for t=from,to,200 do
        ctx.now=t
        local m=nearest_monster(ctx)
        if not m then return t end
        fight(ctx,task,m,"x")
    end
end
near=false ctx.pos.x=-60
assert(not wait(0,20000),"walking there is not waiting")
near=true ctx.pos.x=0
local t=wait(20200,60000)
assert(t and t-20200>=8000 and t-20200<9500,"goes on after 8 s: "..tostring(t))
ctx.now=t+60000 assert(not nearest_monster(ctx),"stays left out")
list[2]=mob(2,30)
ctx.now=t+61000 assert(nearest_monster(ctx).id==2,"other monsters are still fought")
safe=false list[2]=nil
ctx.now=t+62000 assert(nearest_monster(ctx).id==1,"comes out: fight it")
assert(not wait(t+62000,t+90000),"a monster that can be hurt has no limit")
return "undamageable monster OK, left after "..(t-20200)/1000 .." s"
