-- Inject modules/abyss.lua at MODULE. No game actions.
local function require(name)
    if name=="snapshot" then return {threats=function()return {} end} end
    if name=="bot.store" then return {module=function()return {} end} end
    if name=="bot.move" then return {dist=function(a,b)return math.abs(a.x-b.x) end,stop_moving=function()end} end
    return {}
end
local areaId, response, presses = "Abyss_Depths3", {sent=true}, 0
local area={get_id=function()return areaId end}
local prompt="Are you sure you want to leave the area?"
local q={kind="confirmation",yes={},no={},message=prompt}
local core={log=function()end,object_manager={get_current_area=function()return area end},
    game_ui={get_confirmation=function()return q end,answer_confirmation=function(yes,opts)
        assert(yes and opts.direct)
        presses+=1
        return response
    end}}
local abyss=(function()
-- MODULE
end)()
local result="waiting"
local ctx={area=area,now=100,act={own_portal=function()return {} end,interact=function()return result end}}
local t={module=abyss,kind="abyss_exit",state={}}
local function check(now,expected,total)
    assert(abyss.confirm_exit(now)==expected and presses==total,tostring(now))
end
abyss.run(t,ctx)
check(110,false,0)
result="sent"
abyss.run(t,ctx)
result="waiting"
abyss.run(t,ctx)
q.message="Leave party?"
check(120,false,0)
q.message=prompt
check(124,false,0)
abyss.portal_result(ctx,"sent")
q.yes=nil
check(130,false,0)
q.yes={}
areaId="Abyss_Depths2"
check(140,false,0)
areaId="MapCaldera"
check(150,false,0)
areaId="Abyss_Depths3"
check(160,false,0)
result="sent"
abyss.run(t,ctx)
check(200,true,1)
check(1400,true,1)
check(10101,false,1)
response=false
result="sent"
ctx.now=11000
abyss.run(t,ctx)
check(11000,true,2)
check(11999,true,2)
check(12000,true,3)
check(13000,true,4)
check(14000,false,4)
-- Generic exit_map path with no current scheduler task.
response={sent=true}
ctx.now=20000
abyss.portal_result(ctx,"waiting")
check(20001,false,4)
abyss.portal_result(ctx,"sent")
check(20002,true,5)
check(22000,true,5)
abyss.on_area(area)
check(22001,false,5)
areaId="MapSinkhole"
abyss.portal_result(ctx,"sent")
check(22002,false,5)
areaId="Abyss_Depths3"
abyss.portal_result(ctx,"sent")
abyss.cancel_exit()
check(22003,false,5)
local pct=0.99
ctx.bot={by_id={clear={explored=function()return pct end}}}
assert(not abyss.depths_clear(ctx))
pct=1
assert(abyss.depths_clear(ctx))
areaId="MapSinkhole"
assert(not abyss.depths_clear(ctx))
areaId="Abyss_Depths3"
core.object_manager.get_entities=function()return {} end
core.nav={find_frontier=function()return {cell={x=775,y=374}} end}
ctx.pos={x=10,y=20}
ctx.mcfg=function()return {full_explore=true} end
ctx.tasks={done={},blacklist={}}
ctx.now=30000
local out={}
abyss.propose(ctx,out)
assert(out[1].cell.x==775 and out[1].cell.y==374 and out[1].data.search)
ctx.tasks.blacklist[out[1].key]=true
ctx.now=31200
out={}
abyss.propose(ctx,out)
assert(out[1].kind=="abyss_wait")
ctx.now=34000
out={}
abyss.propose(ctx,out)
assert(out[1].kind=="abyss_exit")
-- Flotsam: a frontier appears again between the portal cast and its spawn.
local attempts,available,used=0,false,0
ctx.cfg={}
ctx.act.own_portal=function()if available then return {} end end
ctx.act.open_portal=function()attempts+=1 return attempts>1 end
ctx.act.interact=function()used+=1 return "sent" end
abyss.run(t,ctx)
assert(not abyss.exiting(ctx))
ctx.now=38000
abyss.run(t,ctx)
assert(abyss.exiting(ctx))
ctx.tasks.blacklist={}
ctx.now=40000
out={}
abyss.propose(ctx,out)
assert(#out==1 and out[1].kind=="abyss_exit")
local nearby={kind="loot",cell={x=15,y=20}}
local fight={kind="fight",cell={x=17,y=20}}
local list=abyss.exit_tasks(ctx,{{kind="abyss_move"},{kind="explore"},nearby,fight,{kind="loot",cell={x=70,y=10}}})
assert(#list==3 and list[1]==nearby and list[2]==fight and list[3].kind=="abyss_exit")
abyss.run(t,ctx)
assert(attempts==2)
ctx.now=44000
abyss.run(t,ctx)
assert(attempts==3)
ctx.now=51000
abyss.run(t,ctx)
assert(attempts==3)
available=true
ctx.now=56100
abyss.run(t,ctx)
assert(attempts==3 and used==1)
check(56200,true,6)
abyss.on_area(area)
assert(not abyss.exiting(ctx))
out={}
abyss.propose(ctx,out)
assert(out[1].kind=="abyss_move")
return presses
