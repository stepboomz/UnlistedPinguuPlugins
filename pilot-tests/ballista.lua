-- Inject ballista.lua in place of MODULE, omitting its final return.
local down, hp, sent, failed = false, 100, 0, false
local function unit(id,x)
    return {get_id=function()return id end,get_position=function()return {x=x,y=0} end,
        is_targetable=function(self)return not self.disabled end,is_alive=function()return true end,
        get_health=function()return hp end,get_state_machine=function()return {kneeling=down and 1 or 0} end}
end
local entities={unit(1,0),unit(2,25),unit(3,-40)}
local moved
local function require()
    return {dist=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end,
        to=function(_,c)moved=c return "moving" end}
end
local core={log=function()end,nav={find_walkable_cell=function(x,y)return {x=x,y=y} end},
    object_manager={get_entity=function(id)return entities[id] end,
    get_entities=function(q)if q.kind then return {entities[1]} end return {entities[2],entities[3]} end}}
-- MODULE
local ctx={now=0,pos={x=0,y=0},cfg={},bot={},act={interact=function()
    if failed then return "fail","blocked" end
    sent+=1 return "sent"
end}}
local function tick(k,ms)
    ctx.now+=ms or 200
    down=k
    local out={}
    B.propose(ctx,out)
    return out[1]
end
local n=0
local function check(v) n+=1 assert(v,"check "..n) end
entities[2].disabled=true
check(not tick(false))
check(B.position(ctx,1,ctx.pos,20,"fight") and moved.x==13)
check(not B.position(ctx,9,ctx.pos,20,"fight"))
check(not B.position(ctx,1,ctx.pos,6,"fight"))
entities[2].disabled=false
local first=tick(true)
check(first.interrupt and first.entity_id==2)
down=false
check(B.run(first,ctx)=="done" and sent==0)
tick(false)
failed=true
check(B.run(tick(true),ctx)=="fail")
check(not tick(true))
tick(false)
failed=false
local third=tick(true)
check(third.key~=first.key and third.entity_id==2)
check(B.run(first,ctx)=="done")
check(B.run(third,ctx)=="running" and sent==1)
tick(false)
local other=tick(true)
check(other.entity_id==3)
check(B.run(other,ctx)=="running")
entities[3].disabled=true
check(not tick(true))
check(s.ack)
tick(false)
check(s.misses==0)
entities[3].disabled=false
B.reset()
tick(false)
hp=90
tick(false,19000)
tick(false,2000)
check(s.id==2)
tick(false,19000)
check(s.id==3)
B.reset()
check(B.run(other,ctx)=="done")
check(tick(true).entity_id==2)
B.reset()
ctx.cfg.strategy="Story"
check(not tick(true))
return n
