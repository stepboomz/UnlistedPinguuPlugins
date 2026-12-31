-- Inject the three modules at the markers. Never touch live storage.
local saved,now,request,feed={config="keep"},10000,nil,{}
local core={get_update_time=function()return now end,storage={
    get=function(k)return saved[k]end,
    set=function(k,v)saved[k]=v return true end,
    read_export=function(file)if file=="pilot-reset.txt" then return request end end,
    append_export=function(_,line)table.insert(feed,line)return true end,
}}
local stats=(function()
-- STATS
end)()
local totals=(function()
-- HUD
end)()
local function require(name)
    assert(name=="bot.store")
    return {profile_name=function()return "Default" end,cfg=function()return {breaks={enabled=false}} end}
end
local dashboard=(function()
-- MODULE
end)()
local m={kills=7,rare_kills=1,value=1,loot=5,value_ex=10,deaths=2,started=1000,entered_at=123,name="test"}
local bot={stats=stats,hud_totals=totals,session=totals.load(),map=m,running=true,pickups={1},events={1}}
bot.session.maps=5
bot.session.started=1000
stats.add_death()
request="bad"
dashboard.tick(bot,now)
assert(bot.session.maps==5)
now+=2500
request=string.rep("a",32)
dashboard.tick(bot,now)
assert(saved.pilot_dashboard_reset==request and saved.config=="keep" and stats.data().total.deaths==0)
assert(bot.session.maps==0 and #bot.pickups==0 and #bot.events==0)
assert(m.started==1000 and m.kills==7 and stats.view(m).kills==0)
assert(feed[#feed]:find(":"..request))
now+=40000
m.kills+=2
bot.session.maps=1
dashboard.tick(bot,now)
stats.add_map(m)
assert(stats.data().total.kills==2 and stats.data().total.seconds==40 and bot.session.maps==1)
return true
