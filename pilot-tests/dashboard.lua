-- Inject bot/dashboard.lua at MODULE. No game or storage access.
local lines,stamp={},1500
local core={get_update_time=function()return stamp end,storage={append_export=function(file,line,opt)
    assert(file=="pilot-dashboard.tsv" and opt.keep==2)
    table.insert(lines,line)
    return true
end}}
local d=(function()
-- MODULE
end)()
local m={name="Caldera",entered_at=os.time(),kills=122,loot=2,value_ex=20,abyss={total=4,closed=3}}
local bot={running=true,map=m,status="Explore: moving"}
d.device("Caldera",{name="Waystone (Tier 15)"},{{name="Abyss Tablet"}},{base_name=function(row)return row.name end,value_ex=function()return 3 end})
d.enter(m)
d.tick(bot,stamp)
d.tick(bot,stamp+200)
assert(#lines==3)
d.write(m,"loot","Exalted Orb",1,1,0.003)
d.write(m,"loot","Exalted Orb",1,1,0.003)
assert(lines[4]~=lines[5])
d.write(m,"status","escaped\ntext\tchecked","moving")
assert(lines[6]:find("escaped text checked"))
core.storage.append_export=function()error("busy")end
d.tick(bot,stamp+2100)
return table.concat(lines)