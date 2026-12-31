-- Inject bot/items.lua and bot/loot_watch.lua at the markers.
local bag,cursor,stash,now={}, {},false,100
local core={
    log=function()end,get_update_time=function()return now end,
    game_ui={is_open=function()return stash end},
    inventory={get_items=function(k)if k=="cursor" then return cursor end return bag end},
    economy={get_price=function(r)return {chaos=100,divine=1,exalted=330,total=100*r.stack} end}
}
local items=(function()
-- ITEMS
end)()
local function require(name)assert(name=="bot.items")return items end
local watch=(function()
-- MODULE
end)()
local function orb(n)return {name="Divine Orb",id="div",class="StackableCurrency",stack=n,value=n,value_ex=330*n} end
local count,value,ex=0,0,0
local bot={phase="map",running=true,map={},record_loot=function(i)
    count+=i.stack value+=i.value ex+=i.value_ex
end}
local function scan(...)
    bag={...}
    now+=100
    watch.scan(bot,now,true)
end
local function confirm(n)
    local add=watch.confirm(bot.map,orb(n),now)
    if add then bot.record_loot(add) end
end
scan(orb(3))
assert(count==0)
scan(orb(5))
assert(count==2 and value==2 and ex==660)
confirm(1) confirm(1)
assert(count==2)
scan(orb(4),orb(1))
assert(count==2)
confirm(1)
scan(orb(6))
assert(count==3)
scan(orb(7))
confirm(3)
scan(orb(9))
assert(count==6 and value==6 and ex==1980)
cursor={orb(5)}
scan(orb(4))
cursor={}
scan(orb(9))
assert(count==6)
stash=true
scan(orb(12))
stash=false
scan(orb(12))
assert(count==6)
watch.reset()
scan(orb(15))
assert(count==6)
scan(orb(16))
assert(count==7 and value==7)
now+=6000
confirm(1)
scan(orb(17))
assert(count==8)
bot.map={}
scan(orb(20))
assert(count==8)
scan(orb(20),{name="Gold",class="StackableCurrency",stack=500})
assert(count==8)
bot.phase="town"
scan(orb(24))
assert(count==8)
assert(items.value(orb(4))==4 and items.value(orb(1))==1)
return true
