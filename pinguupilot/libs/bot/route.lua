-- Run after distance scoring, before both exit checks and task selection.
-- Never mutate cached proposals or mark a deferred activity completed.
local Route = {}
local state = {}
local STALL, RETRY = 15000, 20000

function Route.reset()
    state = { retry = {}, passed = {} }
end
Route.reset()

local function distance(a,b)
    local dx,dy = a.x-b.x,a.y-b.y
    return math.sqrt(dx*dx+dy*dy)
end

local function module(t)
    return (t.via or t.module).id
end

-- A real target can replace a hint, but another hint cannot steal the route.
local function rank(t)
    if module(t) ~= "clear" or t.unreachable or not t.cell then return 0 end
    if t.boss then return 3 end
    if t.key == "boss_spot" or t.completion_icon then return 2 end
    if t.key:sub(1,10) == "boss_hint:" then return 1 end
    return 0
end

function Route.failed(key,now)
    if state.key == key then
        state.key = nil
        state.retry[key] = now + RETRY
    end
end

local function focus(list,ctx,c,current)
    local clear = ctx.bot.by_id.clear
    if not c.boss_lock or c.kill_bosses == false or (clear and clear.boss_down and clear.boss_down()) then
        state.key = nil
        return nil
    end
    local winner,level = nil,0
    for _,t in ipairs(list) do
        local r = rank(t)
        if r>0 and (state.retry[t.key] or 0)<=ctx.now then
            local continuing = t.key == state.key
            local starting = t == list[1] or (current and current.key == t.key)
            local d = distance(ctx.pos,t.cell)
            if continuing or (d <= c.boss_lock_range and (starting or r>=2 or state.key)) then
                if r>level or (r==level and continuing) then winner,level=t,r end
            end
        end
    end
    if not winner then state.key=nil return nil end
    local d = distance(ctx.pos,winner.cell)
    -- Standing still is expected during combat. Damage is progress too.
    if winner.boss and current and current.key==winner.key and current.state and current.state.hp_at then
        state.at=math.max(state.at or 0,current.state.hp_at)
    end
    if state.key~=winner.key or d < state.best-3 then
        state.key,state.best,state.at = winner.key,d,ctx.now
    elseif ctx.now-state.at >= STALL then
        Route.failed(winner.key,ctx.now)
        return nil
    end
    return winner
end

local optional = {
    chests=true, breakables=true, shrines=true, strongbox=true, essence=true,
    monoliths=true, exiles=true, delirium=true, remnants=true,
    expedition=true, breach=true, ritual=true, abyss=true,
}
local function active(t,id)
    if type(t.data)=="table" and t.data.hold then return true end
    if id=="ritual" then return t.interrupt or t.kind=="rewards" end
    if id=="expedition" or id=="breach" then return t.interrupt or t.grab end
    if id=="abyss" then return t.kind=="fight" or t.kind=="abyss_wait" or t.kind=="abyss_chest_wait" or t.kind=="abyss_exit" end
    return false
end

local function behind(t,ctx,c)
    if not c.avoid_return or not t.cell then return false end
    local d = distance(ctx.pos,t.cell)
    if d<=c.return_range then
        state.passed[t.key]=true
        return false
    end
    if not state.passed[t.key] or not state.dx then return false end
    local x,y=t.cell.x-ctx.pos.x,t.cell.y-ctx.pos.y
    return x*state.dx+y*state.dy < -0.4*d
end

local function allowed(t,ctx,c,boss,current)
    local id=module(t)
    if id=="chests" and c.near_chests and not (t.data and t.data.league) then
        local point = t.data and t.data.x and t.data or t.cell
        if not point or distance(ctx.pos,point)>c.chest_range or t.unreachable
            or (t.path and t.path>c.chest_range*2+8) then return false end
    end
    if optional[id] and not active(t,id) then
        -- A boss still takes precedence, but walking past a pit is not completion.
        local passed = id ~= "abyss" and behind(t,ctx,c)
        if boss then return false end
        if passed and not (current and current.key==t.key) then
            -- Keep required objectives and rewards available once exploration ends.
            return nil
        end
    end
    if not boss or t==boss then return true end
    if id=="clear" then
        return t.kind=="wait_loot" or (t.kind=="fight" and not t.boss and (t.straight or 999)<=25)
    end
    if id=="loot" and t.kind=="loot" then
        if not c.route_loot or t.unreachable or not t.cell then return false end
        local d=distance(ctx.pos,t.cell)
        if t.grab and d<=c.route_loot_range then return not boss.boss or t.interrupt==true end
        return not boss.boss and t.can_grab and (t.value or 0)>=c.route_value
            and d<=c.boss_lock_range
    end
    return true
end

function Route.detour(current,best)
    return state.key==current.key and not current.boss and module(best)=="loot" and best.kind=="loot"
end

function Route.filter(list,ctx,current,completed)
    if not ctx.map or ctx.cfg.strategy=="Story" or not ctx.pos then state.key=nil return list end
    local c=ctx.cfg.clearing
    local a=state.anchor
    local moved=a and distance(a,ctx.pos) or 0
    if not a or moved>=12 then
        if moved>=12 then state.dx,state.dy=(ctx.pos.x-a.x)/moved,(ctx.pos.y-a.y)/moved end
        state.anchor={x=ctx.pos.x,y=ctx.pos.y}
    end
    local boss=focus(list,ctx,c,current)
    local out,deferred={},{}
    local pickup
    for _,t in ipairs(list) do
        local ok=allowed(t,ctx,c,boss,current)
        if ok then
            if boss and not boss.boss and module(t)=="loot" and t.kind=="loot" and not pickup then
                pickup=t
            end
            out[#out+1]=t
        elseif ok==nil then deferred[#deferred+1]=t end
    end
    -- A short pickup may beat the approach, never an active event, doorway or fight.
    if pickup and out[1]==boss then
        for i,t in ipairs(out) do
            if t==pickup then
                out[1],out[i]=pickup,boss
                break
            end
        end
    end
    if #out==0 and not completed then return deferred end
    return out
end

return Route
