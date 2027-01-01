-- Substitute the marked parts of bot/init.lua. No live inputs.
local log,stopped={},nil
local Bot={running=true,phase="map",map={name="Wharf"},modules={},event=function(t)log[#log+1]=t end,hud={}}
function Bot.stop(r)Bot.running=false stopped=r end
function Bot.story_on()return false end
local Move={reset=function()end,stop_moving=function()end}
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
-- Explicit stop requests still wait for home.
Bot.stop_home("story death limit") Bot.stop_home("second")
assert(Bot.running and Bot.stop_reason=="story death limit" and #log==1)
finish_map() town_tick(area("Hideout"))
assert(stopped=="story death limit")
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
reset()
Bot.map.resume=true
Bot.next_map("F5 timeout")
Bot.next_map("another error")
assert(Bot.map.stall_exit=="map error: F5 timeout" and not Bot.map.resume and Bot.require_new_map)
finish_map() town_tick(area("Hideout"))
assert(Bot.running and Bot.phase=="town" and not Bot.map and not stopped)
reset()
Bot.stop_after_map=true
Bot.next_map("helper failed")
finish_map() town_tick(area("Hideout"))
assert(stopped=="scheduled stop")
return "stop and recovery at home OK"
