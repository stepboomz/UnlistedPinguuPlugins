-- Substitute stats.lua and dashboard.lua at markers. Simulated clock, no file I/O.
local request, line, writes, now = nil,nil,0,0
local cfg={breaks={enabled=true,play_minutes=120,break_minutes=20,jitter=0}}
local core={get_update_time=function()return now end,storage={
 get=function()end,read_export=function(file)if file=="pilot-breaks.txt" then return request end end,
 append_export=function(_,text)if text:match("^breaks") then line=text end return true end}}
local function require(name)
 assert(name=="bot.store")
 return {profile_name=function()return "Default" end,cfg=function()return cfg end,
 touch=function()end,flush=function()writes+=1 end}
end
local stats=(function()
-- STATS
end)()
local dashboard=(function()
-- MODULE
end)()
local bot={running=true,phase="map",stats=stats}
stats.session_start(cfg,0)
local function tick(id,values,profile)
 request=string.rep(id,32).."\t"..values.."\t"..(profile or "Default")
 now+=2000
 dashboard.tick(bot,now)
end
now=600000
tick("a","1\t60\t10\t0","Other")
tick("b","1\t60\t10\t51")
assert(writes==0)
tick("c","1\t60\t10\t0")
tick("c","1\t60\t10\t0")
assert(writes==1 and stats.next_break_in(now)==3600000-now and line:find("\tplay\t"))
now=3600000
tick("c","1\t60\t10\t0")
assert(line:find("\tdue\t0\t") and stats.break_due(cfg,now))
bot.phase="break"
tick("d","1\t60\t15\t0")
assert(line:find("\trest\t598\t") and stats.break_left(now)==598000)
tick("e","0\t60\t15\t0")
assert(line:find("\tdisabled\t") and stats.break_left(now)==0)
bot.running=false
bot.last_stop_time=123
tick("f","1\t60\t15\t0")
assert(line:find("\tstopped\t0\t123\t"))
return "break settings and clock OK"
