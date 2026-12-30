-- Presentation only. Do not translate user-supplied map, tab, profile or guide names.
local function raw(s)
    return { raw = s }
end

local strategies = {
    AlchAndGo = "Quick maps", FullClear = "Clear everything", BossRusher = "Objectives only",
    ContentFarmer = "League content", Story = "Story",
}

local function leave(label)
    local parts = {"Leaves"}
    for clause in label:sub(8):gmatch("[^,]+") do
        clause = clause:gsub("^%s+", "")
        local pct = clause:match("^after exploring ([%d.]+%%)$")
        local minutes = clause:match("^after ([%d.]+) min at the latest$")
        if pct then
            table.insert(parts,"after exploring")
            table.insert(parts,pct)
        elseif minutes then
            table.insert(parts,"at the latest")
            table.insert(parts,minutes)
            table.insert(parts,"min")
        elseif clause == "when the objectives are done" then
            table.insert(parts,clause)
        else
            return nil
        end
    end
    return parts
end

local function loot(label)
    local text, filter = label:gsub(", if your loot filter shows it$", "")
    local parts
    if text:sub(1,11) == "Also takes " then
        parts = {"Also takes"}
        for _, what in ipairs(string.split(text:sub(12), " and ")) do
            local amount = what:match("^all from (.- div)$")
            if amount then
                table.insert(parts,"all from")
                table.insert(parts,amount)
            elseif what == "every unique" or what == "gold" then
                table.insert(parts,what)
            else
                return nil
            end
        end
    elseif text == "Takes only what fits your rules" then
        parts = {text}
    else
        return nil
    end
    if filter > 0 then table.insert(parts,"if your loot filter shows it") end
    return parts
end

local function tiers(label)
    local list = label:match("^Waystones: tier (.+)$")
    if not list then return nil end
    local values,more = list:gsub(" and more$", "")
    local parts = {"Waystones: tier",raw((values:gsub(", then ", " > ")))}
    if more > 0 then table.insert(parts,"and more") end
    return parts
end

local function tablets(label)
    local value = label:match("^Tablets: (.+)$")
    if not value then return nil end
    local slots = value:match("^(%d+) slots? filled$")
    if slots then return {"Tablets:","slots filled",slots} end
    local n,kind = value:match("^up to (%d+) (.+)$")
    if n then return {"Tablets:",kind,"Up to",n} end
    return {"Tablets:",value}
end

local function started(label)
    local style,profile = label:match("^Started %((.-), profile (.*)%)$")
    if style then return {"Started",strategies[style] or raw(style),"profile",raw(profile)} end
end

local function counts(label)
    local kills,rare = label:match("^(%d+) %((%d+) rare%)$")
    if kills then return {kills,"rare kills",rare} end
    local qty,value = label:match("^(%d+) items?, worth (.+ div)$")
    if qty then return {qty,"item count","item value",value} end
    local mobs = label:match("^(%d+) monsters?$")
    if mobs then return {mobs,"monster count"} end
    local problems = label:match("^(%d+) things need your attention$")
    if problems then return {problems,"things need your attention"} end
end

local function entered(label)
    local area, map = label:match("^Entered (.+) %(part of (.+)%)$")
    if area then return {"Entered",raw(area),"part of",raw(map)} end
    local name = label:match("^Entered (.+)$")
    if name then return {"Entered",raw(name)} end
end

local function story(label)
    local reach,n = label:match("^Fights from (.+), stops after (%d+) deaths?$")
    if not reach then return nil end
    local cells = reach:match("^(%d+) cells?$")
    if cells then return {"Fight from",cells,"cells","stops after",n,"deaths (count)"} end
    return {"Fight from",reach,"stops after",n,"deaths (count)"}
end

local function one(pattern,key,literal)
    return function(label)
        local rest = label:match(pattern)
        if rest then return {key,literal and raw(rest) or rest} end
    end
end

-- Dispatch by the initial word so unrelated UI labels skip the pattern list.
local matchers = {
    ["Goal:"] = one("^Goal: (.+)$","Goal:"),
    Play = one("^Play style: (.+)$","Play style:"),
    Leaves = leave, ["Waystones:"] = tiers,
    Taken = one("^Taken from stash tabs? (.+)$","Taken from stash tab",true),
    ["Tablets:"] = tablets,
    ["Loot:"] = function(label)
        local n = label:match("^Loot: (%d+) rules?$")
        if n then return {"Loot rules",n,"rules"} end
    end,
    Also = loot, Takes = loot,
    ["Stash:"] = one("^Stash: loot goes into tabs? (.+)$","Stash: loot goes into",true),
    Keeps = function(label)
        local ways,tabs = label:match("^Keeps (%d+) waystones? and (%d+) tablets? with you$")
        if ways then return {"Keeps","Waystones",ways,"Tablets",tabs} end
    end,
    Fights = story,
    Leveling = one("^Leveling guide: (.+)$","Leveling guide:",true),
    ["Now:"] = one("^Now: (.+)$","Now:",true),
    The = function(label)
        local phase = label:match("^The bot is running  %-  (.+)$")
        if phase then return {"The bot is running",phase} end
        local why = label:match("^The game refuses them: (.+)$")
        if why then return {"The game refuses them:",raw(why)} end
    end,
    Stash = one('^Stash tab "(.+)" was not found$',"Stash tab not found",true),
    It = function(label)
        local kind = label:match("^It is chosen for your (.+)$")
        if kind then return {"It is chosen for your",(kind:gsub("^%l",string.upper))} end
    end,
    Entered = entered,
    Next = one("^Next map: (.+)$","Next map:",true),
    Started = started,
    ["Stopped:"] = one("^Stopped: (.+)$","Stopped:"),
    ["Relogging:"] = one("^Relogging: (.+)$","Relogging:"),
    Back = one("^Back in (.+)$","Back in",true),
    Town = one("^Town run during (.+)$","Town run during",true),
    Stashing = one("^Stashing done, going back into (.+)$","Stashing done, going back into",true),
    Gave = one("^Gave up on (.+)$","Gave up on",true),
    ["Failed:"] = one("^Failed: (.+)$","Failed:",true),
    Used = one("^Used a Sacred Bloom on (.+)$","Used a Sacred Bloom on",true),
    An = one("^An open map is still running %((.+)%), going back in$","an open map is still running",true),
}

return function(label)
    if type(label) ~= "string" then return nil end
    local first = label:match("^(%S+) ")
    if not first then return nil end
    if first:match("^%d+$") then return counts(label) end
    local fn = matchers[first]
    if fn then return fn(label) end
    if label:sub(-14) == " is turned off" then return {label:sub(1,-15),"is turned off"} end
    if label:sub(-31) == ", going to town and coming back" then
        return {label:sub(1,-32),"going to town and coming back"}
    end
    local timed = label:match("^(.+) took too long, going on$")
    if timed then return {raw(timed),"took too long, going on"} end
end
