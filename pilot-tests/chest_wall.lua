-- Substitute pickup.lua and modules/chests.lua. Grazed Prairie 2027-01-01: chests behind a wall.
local logs,way,sent=0,{},0
local list={}
local now=0
local core={log=function()logs+=1 end,nav={is_reachable=function(c)return way[c.x]==true end},combat={count_enemies=function()return 0 end},
    object_manager={get_entities=function()return list end,get_entity=function(id)for _,e in ipairs(list)do if e.get_id()==id then return e end end end,get_local_player=function()end}}
local Tasks={waiting={},path_blocked=function()return false end}
local Move={dist=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end,spot=function(x,y)return {x=x,y=y}end}
local Pickup
local function require(name)
    if name=="bot.move" then return Move elseif name=="bot.tasks" then return Tasks elseif name=="bot.pickup" then return Pickup end
    return {}
end
Pickup=(function()
-- PICKUP
end)()
local M=(function()
-- CHESTS
end)()
local function chest(id,x,status)
    return {get_id=function()return id end,get_position=function()return {x=x,y=0}end,get_path=function()return "Metadata/Chests/LeagueExpedition/Prairie_MossyChest3"end,
        is_targetable=function()return true end,is_opened=function()return false end,get_animated_path=function()return ""end,
        get_chest=function()return {name="Chest",rarity="rare"}end,
        -- the game says "in range" through the wall
        get_interaction_point=function()return {status=way[x] and "ok" or status,in_range=true}end}
end
local ctx={pos={x=0,y=0},mcfg=function()return {min_rarity="magic",league_any=true,radius=70}end,log_once=function(_,t)error(t)end,
    score=function(b)return b end,priority=function()return 1 end,act={interact=function()sent+=1 return "sent" end}}
local function offers()
    now+=500 ctx.now=now
    local out={}
    M.propose(ctx,out)
    return out
end
M.on_area()
list={chest(1,17,"unreachable"),chest(2,30,"unreachable"),chest(3,12,"ok"),chest(4,40,"unreachable")}
way[40]=true
local o=offers()
table.sort(o,function(a,b)return a.entity_id<b.entity_id end)
assert(#o==2 and o[1].entity_id==3 and o[2].entity_id==4,"only chests with a way")
offers()
assert(logs==2 and M.remembered()==2,"said once per chest")
way[17]=true
assert(#offers()==3,"the gate opened")
return "chests behind a wall OK"
