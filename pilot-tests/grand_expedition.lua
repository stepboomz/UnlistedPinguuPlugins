-- Inject libs/bot/expfarmer.lua at MODULE. No live Atlas or item access.
local function require()return {} end
local core={endgame={
    get_current_node=function()return {x=100,y=0}end,
    get_region_actions=function()return {{id="Ocean",action=1}}end,
    center_camera=function()end
}}
local EF=(function()
-- MODULE
end)()
local cfg={exp_auto_quest=false,exp_mode=EF.MODES[3],exp_subarea_policy="Actively Run"}
local loading=false
local H={sweep=function()return loading end,load_pending=function()return false end,load_all=function()return false end}
local function node(id,x,area,grand,open,links)
    return {id=id,x=x,y=0,area=area,content=grand and {"GrandExpedition"} or {},
        state={traversable=open,pin_state="available"},connections=links or {}}
end
local function pick(nodes,skip)return EF.choose(cfg,nodes,15,skip,50000,H)end
local near=node(1,99,"MapNear",true,true)
local far=node(2,20,"MapFar",true,true)
local boss=node(3,100,"ExpeditionSubArea_Boss",false,true)
local book=node(4,80,"ExpeditionLogBook_Reef",false,true)
local normal=node(5,100,"MapOrdinary",false,true)
local list={normal,boss,far,book,near}
loading=true
assert(select(3,pick(list))=="wait")
loading=false
assert(pick(list)==near and pick({near,far})==near)
assert(pick(list,{[1]=true})==book)
near.state.completed=true
assert(pick(list)==book)
near.state.completed=false
near.state.unlock_met=false
assert(pick(list)==book)
near.state.unlock_met=true
near.required_tier=16
assert(pick(list)==book)
assert(select(3,pick({near}))=="stop")
near.required_tier=15
near.state.traversable=false
local long=node(6,99,"MapLong",false,true,{7})
local mid=node(7,97,"MapMid",false,false,{1})
local short=node(8,50,"MapShort",false,true,{1})
local hop,reason=pick({long,mid,near,short})
assert(hop==short and reason:find("Grand Expedition: on the way to MapNear"))
assert(pick({long,mid,near,short,far})==far)
assert(select(3,pick({normal,boss}))=="ocean")
cfg.exp_force_extend=true
assert(select(3,pick({far}))=="ocean")
cfg.exp_force_extend=false
cfg.exp_mode=EF.MODES[1]
cfg.exp_subarea_policy="Run If Needed"
assert(pick(list)==book)
cfg.exp_mode=EF.MODES[2]
assert(pick(list)==boss)
return "Grand Expedition routing OK"
