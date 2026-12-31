-- Replace the two markers with pickup.lua and modules/strongbox.lua respectively.
local c, mc, ignored, count, sends, opens, moves, blocked
local e={get_id=function()return 42 end,get_chest=function()return c end,
    get_path=function()return "Strongbox" end,get_position=function()return {x=30,y=0} end}
local core={log=function()end, inventory={use_on_entity=function()sends+=1 end},
    league={map_content={get=function()return {{kind="strongbox",entity=e}} end}},
    object_manager={get_entity=function()return e end}}
local mocks={
    ["bot.move"]={spot=function()end,dist=function(a,b)return math.abs(a.x-b.x) end,
        to=function(_,_,_,opts) moves+=1 assert(opts.near==6) return blocked and "fail" or "moving" end},
    ["bot.tasks"]={waiting={}},["bot.widgets"]={rank=function()return 1 end},
    ["bot.items"]={find=function()return 1 end,count=function()return count end}}
local function require(name)return mocks[name] or {} end
mocks["bot.pickup"]=(function()
-- PICKUP
end)()
local M=(function()
-- STRONGBOX
end)()
local ctx={pos={x=0,y=0},now=0,mcfg=function()return mc end,priority=function()return 1 end,
    score=function()return 1 end,log_once=function(_,err)error(err)end,
    bot={ignore=function(id)ignored[id]=true end,is_ignored=function(id)return ignored[id] end},
    act={every=function()return true end,interact=function()opens+=1 return "sent" end}}
local function reset()
    M.on_area()
    c,mc,ignored={rarity="magic",identified=false,mods={}},{identify=true},{}
    ctx.pos.x,ctx.now,count,sends,opens,moves,blocked=0,0,20,0,0,0,false
end
local function tick(t)
    ctx.now=t
    return M.run({entity_id=42,key="strongbox:42",state={}},ctx)
end
local n=0
local function check(x)n+=1 assert(x,"check "..n)end
reset()
local out={}
M.propose(ctx,out)
check(#out==1)
tick(0) tick(999)
check(sends==1)
tick(1000) tick(2000)
check(sends==2 and moves==1)
ctx.pos.x=25
tick(2200)
check(sends==3)
check(tick(3200)=="done" and ignored[42] and M.remembered()==0)
ctx.pos.x=-150
out={}
M.propose(ctx,out)
check(#out==0)
check(tick(9000)=="done" and sends==3 and opens==0)
reset()
tick(0) tick(1000) tick(2000)
check(tick(10000)=="done" and sends==2 and ignored[42])
reset()
blocked=true
tick(0) tick(1000)
check(tick(2000)=="done" and ignored[42])
reset()
tick(0)
c.identified=true
c.mods={{id="ok"}}
tick(100)
check(opens==1 and sends==1)
reset()
tick(0)
count=0
check(tick(1100)=="done" and opens==0)
reset()
mc.exalt=true
c.identified=true c.rarity="rare" c.mods={{},{},{}}
tick(0)
for i=1,3 do table.insert(c.mods,{}) tick(150*i) end
check(sends==3 and opens==1)
reset()
ctx.pos.x=29
mc.alchemy=true c.identified=true c.rarity="normal"
for i=0,10 do tick(i*1000) end
check(sends==3 and opens==0 and ignored[42])
reset()
mc.alchemy=true c.identified=true
for i=0,10 do c.mods=i%2==0 and {} or {{}} tick(i*350) end
check(sends==9 and ignored[42])
reset()
mc.alchemy=true mc.keep=count c.identified=true c.rarity="normal"
tick(0)
check(sends==0 and opens==1)
return n
