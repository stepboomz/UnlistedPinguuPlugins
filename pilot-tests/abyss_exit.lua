-- Inject modules/abyss.lua at MODULE. No game actions.
local function require() return {} end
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
    assert(abyss.confirm_exit(t,now)==expected and presses==total,tostring(now))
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
q.yes=nil
check(130,false,0)
q.yes={}
areaId="Abyss_Depths2"
check(140,false,0)
areaId="MapCaldera"
check(150,false,0)
areaId="Abyss_Depths3"
t.kind="abyss_move"
check(160,false,0)
t.kind="abyss_exit"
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
return presses
