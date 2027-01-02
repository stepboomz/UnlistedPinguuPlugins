-- Inject dashboard.lua at MODULE. Only mock objects and a memory feed.
local cmd, saved, lines, calls = nil, {}, {}, 0
local me = {
    get_vitals=function()return {life={current=500,max=800,reserved=100},energy_shield={current=50,max=100}}end,
    get_position=function()return {x=4,y=5}end,is_alive=function()return true end
}
local core = {
    get_update_time=function()return 100 end,
    object_manager={get_local_player=function()return me end},
    storage={
        set=function(k,v)saved[k]=v return true end,get=function(k)return saved[k] end,
        append_export=function(_,line)table.insert(lines,line)return true end,
        read_export=function(f)if f=="pilot-control.txt" then return cmd end end,
    },
}
local bot={running=true,status="playing",stop_home=function(reason)
    assert(reason=="scheduled stop")
    calls+=1
end}
local function load_dashboard()
-- MODULE
end
local d=load_dashboard()
cmd=string.rep("b",32).."\t"..(os.time()-12).."\tstop"
d.tick(bot,0)
assert(calls==0 and lines[1]:find("\t500\t700\t50\t100\t4\t5\t"))
cmd=string.rep("a",32).."\t"..os.time().."\tstop"
d.tick(bot,2100)
assert(calls==1 and lines[3]:find("\tfinishing\t"))
d.tick(bot,4300)
load_dashboard().tick(bot,6500)
assert(calls==1)
return true
