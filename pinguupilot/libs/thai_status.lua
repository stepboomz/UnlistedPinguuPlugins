-- Keep variable game data as ordinary text, never as config or item keys.
local prefixes = {
    ["Modified map: "]="@modified", ["Uncovering the Atlas: "]="@uncover", ["On the way: "]="@route",
    ["Then: "]="@then", ["Next: "]="@next", ["Reward: "]="@reward",
    ["Fighting "]="@fight", ["Picking up "]="@pick", ["Going to "]="@go",
    ["Exploring "]="@explore", ["Opening "]="@opening", ["Defeat the "]="@defeat",
    ["Starting "]="@start", ["Clearing "]="@clear", ["Talking to "]="@talk",
    ["Entering "]="@enter", ["Leaving "]="@leave", ["Collecting "]="@pick",
    ["Activating "]="@activate", ["Using "]="@use", ["Taking "]="@pick",
    ["Walking "]="@walk", ["Preparing "]="@prepare", ["Doing the "]="@handle",
    ["Waiting for "]="@wait", ["Key: "]="@keys",
}
local suffixes = {
    ["without a price"]="@unknown", ["enemy in the circle"]="@circle",
    ["enemies in the circle"]="@circle", ["altar left out"]="@missed",
    ["altars left out"]="@missed", ["did not close"]="@open", ["left"]="@left", ["nearby"]="@nearby",
}
return function(label)
    local maps = label:match("^Maps (%d+/%d+)$")
    if maps then return {"Maps",maps} end
    local key = label:match("^Hold (.-) to walk$")
    if key then return {"Hold",{raw=key},"to walk"} end
    for _,prefix in ipairs({"Turned on and off with","Active while you hold"}) do
        if label:sub(1,#prefix+1)==prefix.." " then return {prefix,{raw=label:sub(#prefix+2)}} end
    end
    local hotkey, ending = label:match("^Hold (.-) and your character walks to the mouse%.%s*(.*)$")
    if hotkey then return {"Hold",{raw=hotkey},"and your character walks to the mouse.",ending} end
    local n,rest = label:match("^(%d+) (.+)$")
    if n then
        if suffixes[rest] then return {suffixes[rest],n} end
        if rest:match("^steps? away$") then return {"@away",n,"@steps"} end
        if rest:match("^uses? left$") then return {"@left",n,"@uses"} end
    end
    n = label:match("^Break in (%d+) min$")
    if n then return {"@break",n,"@minute"} end
    n = label:match("^Step (%d+)$")
    if n then return {"@step",n} end
    for prefix,key in pairs(prefixes) do
        if label:sub(1,#prefix)==prefix then
            local rest = label:sub(#prefix+1)
            if key=="@pick" or key=="@modified" or key=="@uncover" or key=="@route" or key=="@keys" then
                return {key,{raw=rest}}
            end
            return {key,rest}
        end
    end
end
