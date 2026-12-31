-- Inject modules/expedition.lua without return M. No live inputs.
local logs,threats,moved={}, {}, nil
local block=false
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
local mover={}
local function require(name)
    if name=="bot.move" then return mover end
    if name=="bot.act" then return {pool_share=function(me)return me.life end} end
    if name=="snapshot" then return {threats=function()return threats end} end
    if name=="bot.circle" then return {remnant_step=function(pos,t)return {x=t.x,y=t.y+(pos.y>t.y and -10 or 30),dir=1}end} end
    return {}
end
local core={log=function(t)logs[#logs+1]=t end,storage={set=function()end,get=function()end},
    object_manager={get_entity=function()end,get_entities=function()return {}end},
    nav={is_reachable=function(p)return not (block and p.x==70) end,find_walkable_cell=function(x,y)return {x=x,y=y}end}}
-- MODULE
local pos={x=0,y=0}
mover.to=function(_,cell,key,o)
    moved=key
    local d=distance(pos,cell)
    if d<=(o.near or 6) then return "arrived" end
    local s=math.min(1,5/d) -- 25 cells a second
    pos.x,pos.y=pos.x+(cell.x-pos.x)*s,pos.y+(cell.y-pos.y)*s
    return "moving"
end
local ignored={}
local me={life=1}
local ctx={now=0,pos=pos,me=me,cfg={clearing={back_forth=true}},mcfg=function()return {}end,pilot={reach=function()return 25 end},
    bot={is_ignored=function(id)return ignored[id]end,ignore=function(id)ignored[id]=true end,report_damage=function()end}}
local task={key="exped_cleanup:1",kind="cleanup",data={index=1}}
local r={id=775,state=5,pos={x=0,y=0},distance=0}
local far,labels=0,{}
local function tick()
    ctx.now+=200
    st.snap,st.snap_at={explosives={},remnants={r},by_id={[775]=r},exc={},markers={},detonators={}},ctx.now
    r.distance=distance(pos,r.pos)
    far=math.max(far,r.distance)
    local busy=running_remnant(ctx,{r})
    if not busy then return nil end
    local _,label=clear_around(ctx,task,busy)
    labels[tostring(label):gsub("%d+/%d+","")]=true
    return label
end
local function has(t)for _,l in ipairs(logs)do if l:find(t,1,true)then return true end end return false end
local function reset()
    st=fresh() logs,labels,threats,ignored,far={}, {}, {}, {}, 0
    pos.x,pos.y=0,0 r.state=5
end
local function mob(id,x,y)return {id=id,x=x,y=y,distance=distance(pos,{x=x,y=y}),health_percent=100,targetable=true,entity={get_path=function()return "Metadata/Monsters/X"end}}end

-- 1: nothing anywhere: search both rings, come back, then give the rune up.
local released
for i=1,600 do if tick()==nil then released=ctx.now break end end
assert(has("searching 12 spots"),"search starts")
assert(far>90 and far<=145,"search leaves the rune but stays in range: "..far)
assert(has("search finished"),"one round")
assert(has("does not continue"),"idle limit works although the bot moved away")
assert(released and released<=95000,"bounded "..tostring(released))
local idle_release=released

-- 2: monsters 130 cells away, only visible within 80 cells of the bot.
reset() local t0=ctx.now local found
for i=1,300 do
    local m=mob(9,0,130)
    threats=m.distance<=80 and {m} or {}
    if tostring(tick()):find("Going to the monsters",1,true) then found=ctx.now-t0 break end
end
assert(found and found<40000,"finds hidden pack")
threats={mob(9,0,130)}
for i=1,60 do threats={mob(9,0,130)} tick() end
assert(distance(pos,{x=0,y=130})<=20,"walks up to it")

-- 3: monster near the rune is fought as before, no search.
reset() pos.x=10
for i=1,100 do threats={mob(5,60,0)} assert(tick()=="Clearing mobs around expedition remnant") end
assert(not has("searching"))

-- 4: last seen place comes first.
threats={}
for i=1,40 do tick() if has("searching") then break end end
assert(st.hunts[775].points[1].x==60 and st.hunts[775].points[1].y==0,"last seen first")

-- 5: an unreachable monster must not hold the rune for good.
reset() block=true
local gone
for i=1,600 do threats={mob(7,70,0)} if tick()==nil then gone=true break end end
block=false
assert(has("unreachable 1") and gone,"unreachable monster does not hold the rune")

-- 6: rune finishes: nothing left over; other states do not search.
reset()
for i=1,60 do tick() end
r.state=6 st.snap_at=-1
assert(running_remnant(ctx,{r})==nil and st.running[775]==nil)
reset() r.state=7
for i=1,60 do
    ctx.now+=200 st.snap,st.snap_at={explosives={},remnants={r}},ctx.now
    clear_around(ctx,task,r)
end
assert(not has("searching"),"no search while waiting for loot")

-- 7: low life: recover wins over searching.
reset() me.life=0.3
for i=1,60 do tick() end
assert(not has("searching"),"recover first")
return string.format("Expedition hunt OK: far pack found after %.1f s, empty rune released after %.1f s",found/1000,idle_release/1000)
