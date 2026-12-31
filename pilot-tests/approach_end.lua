-- Substitute the marked part of act.lua (Act.approach). The walkable ground ends 30 cells away.
local Act={}
local INTERACT_RANGE,ENTITY_SHIFT,DIRECT_RANGE,NO_PROGRESS_MS,STANDING_MS,CLOSE_AFTER_SENDS=8,3,25,5000,12000,2
local approach={}
local core={log=function()end}
local Move={status="",dist=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end,to=function()return "moving"end,spot=function()end}
function Act.position(e)return e.at end
-- APPROACH
local e={at={x=30,y=0},get_id=function()return 1 end,get_path=function()return "Chest"end,get_kind=function()return "chest"end,
    get_interaction_point=function(s)return {status="ok",nav=s.at}end}
local casting=false
local ctx={pos={x=0,y=0},pilot={casting=function()return casting end}}
local function run(from,to,move)
    for t=from,to,200 do
        ctx.now=t
        if move then ctx.pos.x=move(t) end
        local st,why=Act.approach(ctx,e,"k")
        if st~="moving" then return st,why,t end
    end
end
local st,why,t=run(0,60000)
assert(st=="fail" and why:find("no_way",1,true) and t>12000 and t<13000,tostring(st)..tostring(t))
approach={} casting=true
assert(not run(100000,130000),"casting is not standing around")
approach={} casting=false
assert(not run(200000,230000,function(t)return -((t//400)%60)end),"a long way round is allowed")
return "approach end OK"
