-- Insert device.lua from local function apply_actions up to local function craftable.
local st, sends, stuck = {}, {}, {}
local MAX_SENDS = 3
local calls, sent, blocked, missing = 0, 0, 0, false
local core = { log=function() end, inventory={} }
function core.inventory.apply(src, cur, dest, row, opts)
    calls += 1
    if opts and opts.queued then return nil, "queue_full" end
    if blocked > 0 then blocked -= 1 return nil, "busy" end
    if blocked == -1 then return {sent=false}, "not sent" end
    sent += 1
    return { sent=true }
end
local function find_currency()
    if not missing then return {}, {stash_tab=3}, "Currency" end
end
local function stash_open() return true end
local ctx = {now=0, act={every=function() return true end}, log_once=function() end}
-- APPLY
local function tick(sig, name)
    ctx.now += 1000
    return apply_actions(ctx, {}, {name="test"}, "main", {{key=name, name=name}}, sig)
end
for _,name in ipairs({"Exalted Orb","Orb of Augmentation"}) do
    blocked = 4
    local before = sent
    for i=1,5 do tick(name,name) end
    assert(sent == before+1, name .. " skipped after transient refusals")
    tick(name,name)
    assert(sent == before+1, "resent before allowing time for item refresh")
    tick(name.." changed",name)
    assert(sent == before+2, "changed item incorrectly blocked")
end
blocked = 100
local before = calls
local reason
for i=1,20 do local _, note=tick("persistent","Exalted Orb") reason=note end
assert(calls-before < 20 and reason and reason:find("busy"), "busy should stop with a reason")
blocked = -1
for i=1,4 do local _, note=tick("unsent","Exalted Orb") reason=note end
assert(reason and reason:find("not sent"), "negative receipt treated as sent")
blocked = 0
before = sent
for i=1,10 do local _, note=tick("unchanged","Exalted Orb") reason=note end
assert(sent-before==3 and reason:find("unchanged"), "must cap unchanged item retries")
missing=true
local status,note=tick("missing","Exalted Orb")
assert(status==nil and note==nil, "missing currency is distinct from busy")
return "device currency OK"
