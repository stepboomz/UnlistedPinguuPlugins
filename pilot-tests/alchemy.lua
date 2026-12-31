-- Replace the WAYSTONES marker with libs/bot/waystones.lua.
local device = {alchemy_exalt=true}
local unlocked = true
local core = {quests={is_league_flag_set=function()return unlocked end}}
local function require(name)
    if name=="bot.store" then return {module=function() return device end} end
    return {base_name=function(row) return row.name end}
end
local W=(function()
-- WAYSTONES
end)()
local spec={tiers="14-15",rarity="rare",exalt=false}
local slot={type="Abyss",regal="match",roll=true}
local row={tier=15,name="Abyss Tablet",mods={}}
local function check(rarity,count,stone,tablet)
    row.rarity=rarity
    row.mods={{implicit=true},{enchant=true}}
    for i=1,count do table.insert(row.mods,{id="mod"..i}) end
    local actions=W.evaluate(spec,W.facts(row)).actions
    assert(#actions==(stone and 1 or 0) and (not stone or actions[1].key==stone),rarity.." waystone "..count)
    local a=W.tablet_next(row,slot,"off")
    assert((a and a.key)==tablet,rarity.." tablet "..count)
end
check("normal",0,"alch","alch")
check("magic",1,"alch","alch")
check("magic",2,"alch","alch")
check("rare",3,"exalt","exalt")
check("rare",4,"exalt",nil)
check("rare",5,"exalt",nil)
check("rare",6,nil,nil)
assert(spec.exalt==false)
row.rarity="normal"
assert(#W.nexus_actions(W.facts(row))==1)
unlocked=false
assert(W.tablet_next(row,slot,"off")==nil)
unlocked=true
row.corrupted=true
assert(W.tablet_next(row,slot,"off")==nil)
row.corrupted=false
row.name="Breach Tablet"
assert(W.tablet_next(row,{roll=true},"off").key=="transmute")
row.name="Abyss Tablet"
device.alchemy_exalt=false
assert(W.tablet_next(row,slot,"off").key=="transmute")
assert(#W.evaluate(spec,W.facts(row)).actions==2)
return "alchemy/exalt OK"
