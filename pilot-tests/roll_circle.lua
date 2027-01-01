-- Inject libs/bot/circle.lua at MODULE. No game inputs. Monsters block a roll here.
local pos={x=18,y=0}
local mobs,wall,unsafe,shut={},nil,false,false
local function d(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
local core={log=function()end,get_update_time=function()return 0 end,
    object_manager={get_local_player=function()return {get_position=function()return pos end}end},
    nav={grid_to_world=function(x,y)return {x=x,y=y}end,find_walkable_cell=function(x,y)return {x=x,y=y}end,
        raycast=function(_,to)return {blocked=shut or wall~=nil and to.y>wall}end,
        get_danger=function(c)return {in_danger=unsafe and c.y<0}end}}
local mover={ROLL_LENGTH=20,dist=d,fenced=function()return false end,issue=function()return true end}
local function require(name)
    if name=="bot.evade.blasts" then return {over=function()return false end,safe_path=function()return true end} end
    if name=="snapshot" then return {threats=function()
        local out={}
        for _,m in ipairs(mobs)do out[#out+1]={x=m.x,y=m.y,distance=d(pos,m),health_percent=100}end
        return out
    end} end
    return mover
end
local Circle=(function()
-- MODULE
end)()
local target={x=0,y=0,id=1}
local function roll(to) -- stops at the first body
    local n=d(pos,to) local ux,uy=(to.x-pos.x)/n,(to.y-pos.y)/n
    local start={x=pos.x,y=pos.y}
    for step=1,20 do
        local p={x=start.x+ux*step,y=start.y+uy*step}
        for _,m in ipairs(mobs)do if d(p,m)<3 and d(p,m)<d(pos,m) then return step-1 end end
        pos=p
    end
    return 20
end
-- free space: keeps the ring and goes all the way round in one direction
local turned,last=0,0
for i=1,12 do
    roll(Circle.roll_target(target,true))
    local a=math.atan2(pos.y,pos.x) local s=a-last
    if s>math.pi then s-=2*math.pi elseif s<-math.pi then s+=2*math.pi end
    turned+=s last=a
    assert(d(pos,target)>12 and d(pos,target)<26,"ring "..d(pos,target))
end
assert(math.abs(turned)>4*math.pi*0.9,"about two rounds: "..turned)
-- from afar it closes in
pos={x=70,y=0}
for i=1,4 do roll(Circle.roll_target(target,true))end
assert(d(pos,target)<27,"closes in")
-- same pack for both modes, 20 bodies around the target
local function pack(seed)
    math.randomseed(seed) mobs={{x=0,y=0}}
    for i=1,19 do local a,r=math.random()*2*math.pi,4+math.random()*16 mobs[#mobs+1]={x=math.cos(a)*r,y=math.sin(a)*r}end
end
local function play(circle)
    local moved,jam,close=0,0,0
    for seed=1,200 do
        pack(seed) pos={x=22,y=0}
        for i=1,10 do
            local to=Circle.roll_target(target,circle)
            local n=to and roll(to) or 0
            moved+=n if n<5 then jam+=1 end
            for _,m in ipairs(mobs)do if d(pos,m)<8 then close+=1 end end
        end
    end
    return moved/2000,jam/20,close/2000
end
local m0,j0,c0=play(false) local m1,j1,c1=play(true)
assert(m1>m0 and j1<j0/2 and c1<c0,"circle must jam less")
-- walls, danger and being shut in
mobs,pos,wall={},{x=18,y=0},5
for i=1,8 do local c=Circle.roll_target(target,true) assert(c and c.y<=5) pos=c end
wall,unsafe,pos=nil,true,{x=0,y=18}
for i=1,8 do local c=Circle.roll_target(target,true) assert(c and c.y>=0) pos=c end
unsafe,shut=false,true
assert(Circle.roll_target(target,true)==nil)
shut=false pos={x=0,y=0}
assert(Circle.roll_target(target,true),"on top of the target it still gets out")
return string.format("circle OK | through: %.1f cells a roll, %.0f%% jammed, %.1f bodies close | circle: %.1f cells, %.0f%% jammed, %.1f close",m0,j0,c0,m1,j1,c1)
