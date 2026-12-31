-- Substitute the marked parts of bot/init.lua. No live inputs.
local log,stopped={},nil
local Bot={running=true,phase="map",map={name="Wharf"},modules={},event=function(t)log[#log+1]=t end,hud={}}
function Bot.stop(r)Bot.running=false stopped=r end
function Bot.story_on()return false end
local Move={reset=function()end}
local Stats={break_due=function()return false end}
local visit={done={}}
local function finish_map()Bot.map.finished=true end
local function town_module()return false end
-- STOP_HOME
-- TOWN_TICK
local function area(id)return {now=1,cfg={},area={get_id=function()return id end,get_name=function()return id end}}end
local function reset()
    Bot.running,Bot.phase,Bot.map,Bot.stop_reason,Bot.stop_after_map,stopped=true,"map",{name="Wharf"},nil,false,nil
    visit={done={}}
end
-- a problem in a map: keeps running, stops at home with the reason
Bot.stop_home("F5 not sent") Bot.stop_home("second")
assert(Bot.running and Bot.stop_reason=="F5 not sent" and #log==1)
finish_map() town_tick(area("Hideout"))
assert(stopped=="F5 not sent")
-- a trip to town in the middle of the map is not the end of it
reset() Bot.stop_home("x") Bot.map.resume=true
town_tick(area("Hideout"))
assert(Bot.running and not stopped)
Bot.phase,Bot.map.resume="map",false visit={done={}}
finish_map() town_tick(area("Hideout"))
assert(stopped=="x")
-- solved in time: no stop, and another problem's stop is kept
reset() Bot.stop_home("x") Bot.cancel_stop("y") assert(Bot.stop_reason=="x")
Bot.cancel_stop("x") finish_map() town_tick(area("Hideout"))
assert(Bot.running and not stopped)
-- in town it stops at once, and the user's own schedule keeps its name
reset() Bot.phase="town" Bot.stop_home("x") assert(stopped=="x")
reset() Bot.stop_after_map=true Bot.stop_home("x") finish_map() town_tick(area("Hideout"))
assert(stopped=="scheduled stop")
return "stop at home OK"
