-- Inject evade/blasts.lua at BLASTS, evade/dangers.lua at DANGERS and circle.lua at CIRCLE.
local now,pos,mobs,things,host,shapes=0,{x=0,y=0},{},{},{},{}
local function d(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
local function thing(id,path,x,y,hostile)
    return {get_id=function()return id end,get_path=function()return path end,get_position=function()return {x=x,y=y}end,is_hostile=function()return hostile end}
end
local function danger(c)
    for _,s in ipairs(shapes)do if s.radius and d(s,c)<=s.radius then return {in_danger=true,high=s.high}end end
    return {in_danger=false,high=false}
end
local core={log=function()end,get_update_time=function()return now end,
    object_manager={get_local_player=function()return {get_position=function()return pos end}end,get_entities=function()return things end},
    combat={get_dangers=function()return host,{}end},
    nav={grid_to_world=function(x,y)return {x=x,y=y}end,find_walkable_cell=function(x,y)return {x=x,y=y}end,
        raycast=function()return {blocked=false}end,get_danger=danger,projectile_los=function()return {blocked=false}end,
        set_danger_shapes=function(_,l)shapes=l return true end}}
local mover={ROLL_LENGTH=20,dist=d,fenced=function()return false end}
local loaded={["bot.move"]=mover,snapshot={threats=function()return mobs end}}
local function require(name)return loaded[name]end
loaded["bot.evade.blasts"]=(function()
-- BLASTS
end)()
local Blasts=loaded["bot.evade.blasts"]
local D=(function()
-- DANGERS
end)()
local Circle=(function()
-- CIRCLE
end)()
local cfg={enabled=true,on_death=true,delayed=true}
local function tick(ms)now+=ms D.update({now=now,pos=pos},cfg)end
local P="Metadata/Monsters/MonsterMods/"
-- a blast is known from the moment it lies there, and becomes a danger in time to walk out
things={thing(1,P.."LeagueExpedition2/OnDeathPrismaticExplosion_@80",0,0,true)}
tick(100)
assert(#Blasts.list==1 and Blasts.over({x=20,y=0}) and not Blasts.over({x=30,y=0}))
assert(not danger(pos).in_danger,"not yet, it still has 3.7 s")
local left
for i=1,60 do tick(50) if danger(pos).high then left=Blasts.list[1].t break end end
assert(left and left>27/14 and left<2.6,"enough time to walk out from the middle: "..tostring(left))
assert(D.due and D.due.skill:find("^OnDeath"),"named in the log")
-- once it has gone off it does not hold the bot any longer, even if the object stays
for i=1,60 do tick(50)end
assert(#Blasts.list==0 and not danger(pos).in_danger)
-- a new one counts again, others do not
things={thing(2,P.."OnDeathColdExplosion_@81",5,0,true),thing(3,P.."Player/OnDeathFireExplosionParent@81",5,0,true),
    thing(4,P.."OnDeathFireExplosion@81",5,0,false),thing(5,P.."GroundOnDeath/ShockedGroundDaemon@80",5,0,true)}
tick(50) assert(#Blasts.list==1 and Blasts.list[1].name=="OnDeathColdExplosion_",Blasts.list[1].name)
-- the host knows it better
host={{kind="delayed",shape="circle",x=6,y=0,radius=12,hits_in=3,skill="GSx",confidence="read",hits_player=true}}
tick(50) assert(#Blasts.list==1 and Blasts.list[1].radius==12 and #Blasts.rows(pos)==0)
host={}
-- switch
cfg.on_death=false tick(50) assert(#Blasts.list==0) cfg.on_death=true
-- rolls: never into a waiting blast, never through one about to go off
local function wait(n)for i=1,n do tick(50)end end
local target={x=0,y=0}
Blasts.clear() things={thing(10,P.."OnDeathFireExplosion@81",0,45,true)} pos={x=18,y=0} tick(50)
local rolls,bad=0,0
for turn=1,40 do
    local c=Circle.roll_target(target,true)
    if c then rolls+=1 if d(c,{x=0,y=45})<=26 then bad+=1 end pos=c end
    Blasts.clear() tick(50)
end
assert(rolls==40 and bad==0,"rolls "..rolls.." into a blast "..bad)
-- standing in one it still rolls, and out of it
Blasts.clear() things={thing(11,P.."OnDeathFireExplosion@81",18,0,true)} pos={x=30,y=0} tick(50)
assert(Blasts.over(pos)) local c=Circle.roll_target({x=18,y=0},true)
assert(c and not Blasts.over(c),"out of the blast")
-- straight through: refused while the blast is on the far side
Blasts.clear() things={thing(12,P.."OnDeathFireExplosion@81",-30,0,true)} pos={x=12,y=0} tick(50)
assert(Circle.roll_target(target,false)==nil)
Blasts.clear() things={} tick(50) assert(Circle.roll_target(target,false))
-- about to go off half way
Blasts.list={{x=10,y=0,radius=3,t=0.3}} pos={x=20,y=0} assert(Circle.roll_target({x=10,y=0},false)==nil)
Blasts.list={{x=10,y=0,radius=3,t=3}} assert(Circle.roll_target({x=10,y=0},false))
-- Aiming past a blast still lands 20 cells away. Starting inside another
-- blast must not bypass the landing or segment checks.
pos={x=0,y=0}
Blasts.list={{x=-5,y=0,radius=25,t=1},{x=21,y=0,radius=5,t=2}}
assert(not Blasts.safe_path(pos,{x=80,y=0},20))
assert(not Blasts.safe_path(pos,{x=-20,y=0},20))
assert(Blasts.safe_path(pos,{x=0,y=20},20))
Blasts.list={{x=3,y=0,radius=1,t=0.1}}
assert(not Blasts.safe_path(pos,{x=20,y=0},20))
assert(not Circle.roll_target({x=40,y=0},false))
-- many at once: always answers, never errors
math.randomseed(4)
for n=1,300 do
    Blasts.list={} for i=1,25 do Blasts.list[i]={x=math.random(-40,40),y=math.random(-40,40),radius=25,t=math.random()*3.7}end
    pos={x=math.random(-20,20),y=math.random(-20,20)} Circle.roll_target(target,true)
end
return string.format("death blast OK | leaves with %.1f s left | %d rolls, %d into a blast",left,rolls,bad)
