-- Inject the real scheduler and route module with a fake clock. No game calls.
return function(Route, Tasks, setTime)
    local checks=0
    local function check(ok,msg)
        assert(ok,msg)
        checks+=1
    end
    local c={boss_lock=true,boss_lock_range=120,near_chests=true,chest_range=15,
        avoid_return=true,return_range=50,route_loot=true,route_loot_range=25,route_value=2}
    local dead=false
    local ctx={map={},pos={x=0,y=0},now=0,cfg={strategy="ContentFarmer",clearing=c},
        bot={by_id={clear={boss_down=function() return dead end}}}}
    local function task(id,key,x,kind)
        return {module={id=id},key=key,kind=kind or id,label=key,cell={x=x,y=0},score=100}
    end
    local function tick(ms,list,complete)
        ctx.now=ms
        setTime(ms)
        return Tasks.choose(Route.filter(list,ctx,Tasks.current,complete))
    end
    local hint=task("clear","boss_hint:9",110,"goto")
    local chest=task("chests","chests:1",10)
    chest.interrupt=true
    local spirit=task("exiles","spirit:1",-40,"spirit")
    local mirror=task("delirium","delirium_spawner:1",4,"spawner")
    mirror.interrupt=true
    local mob=task("expedition","exped_mob:1",42,"monster")
    local explore=task("clear","explore:1",250,"explore")
    local loot=task("loot","loot:2",21)
    loot.grab,loot.can_grab=true,true
    local valuable=task("loot","loot:3",-81)
    valuable.value,valuable.can_grab=2,true
    Tasks.reset()
    check(tick(0,{hint})==hint,"start hint")
    check(tick(5000,{chest,spirit,mirror,mob,explore,hint})==hint,"hold after ordinary hold expired")
    check(tick(5100,{hint,loot})==loot,"nearby loot")
    Tasks.finish(loot,"done")
    check(tick(5500,{mirror,hint})==hint,"return from loot")
    check(tick(5600,{hint,valuable})==valuable,"valuable detour")
    Tasks.finish(valuable,"done")
    check(tick(5900,{chest,hint})==hint,"resume after detour")
    local boss=task("clear","fight:123",65,"fight")
    boss.boss=true
    check(tick(6000,{mirror,hint,boss})==boss,"upgrade hint to boss")
    check(tick(6100,{valuable,boss})==boss,"no long detour in fight")
    local door=task("doors","door:1",8)
    door.interrupt=true
    check(tick(6200,{door,boss})==door,"door can interrupt")
    local ritual=task("ritual","ritual_active:1",0)
    ritual.interrupt=true
    check(tick(6300,{ritual,boss})==ritual,"active ritual")
    dead=true
    check(tick(6400,{mirror,hint})==mirror,"release on death")
    dead=false
    Tasks.reset()
    tick(0,{boss})
    boss.state={hp_at=14000}
    check(tick(16000,{mirror,boss})==boss,"damage keeps lock during long fight")
    check(tick(16100,{loot,boss})==boss,"no walking away in combat")
    Tasks.reset()
    tick(0,{hint})
    valuable.value=1.99
    check(tick(100,{valuable,hint})==hint,"below price cutoff")
    valuable.value=2
    valuable.can_grab=false
    check(tick(200,{valuable,hint})==hint,"no detour on low life")
    valuable.can_grab=true
    c.route_loot=false
    check(tick(300,{loot,hint})==hint,"loot exception off")
    c.route_loot=true
    check(tick(400,{mirror,explore})==mirror,"release missing target")
    Tasks.reset()
    hint.cell.x=121
    tick(0,{hint})
    check(tick(50,{mirror,hint})==mirror,"outside lock range")
    hint.cell.x=110
    Tasks.reset()
    tick(0,{hint})
    local arena=task("transitions","arena:8",10)
    arena.interrupt=true
    check(tick(200,{arena,hint})==arena,"arena transition available")
    Tasks.reset()
    tick(0,{hint})
    check(tick(15100,{mirror,hint})==mirror,"stalled lock released")
    check(tick(15200,{chest,hint})~=hint,"no immediate reacquisition")
    Tasks.reset()
    tick(0,{hint})
    Tasks.finish(hint,"fail","no_way")
    check(tick(100,{mirror,hint})==mirror,"failure cooldown")
    Tasks.reset()
    hint.unreachable=true
    check(tick(0,{hint})==hint,"normal planner retains blocked proposal")
    check(tick(10,{mirror,hint})==mirror,"no lock on blocked target")
    hint.unreachable=nil
    Tasks.reset()
    chest.data={x=16,y=0}
    check(tick(0,{chest,explore})==explore,"use actual chest not stand position")
    chest.data.league=true
    check(tick(10,{chest,explore})==chest,"league chest exempt")
    chest.data.league=nil
    chest.data.x=15
    check(tick(20,{chest,explore})==chest,"chest at boundary")
    chest.path=95
    check(tick(30,{chest,explore})==explore,"avoid long path around wall")
    Tasks.reset()
    tick(0,{explore,spirit})
    ctx.pos.x=24
    check(tick(5100,{spirit,explore})==explore,"passed spirit deferred")
    check(tick(5200,{spirit},true)==nil,"no return solely to finish optional activity")
    check(tick(5300,{spirit})==spirit,"unfinished map can still progress")
    Tasks.reset()
    check(tick(5400,{spirit,explore})==spirit,"area reset")
    Tasks.reset()
    local pit=task("abyss","abyss_pit:1021",24,"abyss_pit")
    tick(0,{explore,pit})
    ctx.pos.x=100
    check(tick(5100,{boss,pit},true)==boss,"boss before passed pit")
    dead=true
    check(tick(5200,{pit},true)==pit,"revisit passed pit after boss")
    ctx.cfg.strategy="Story"
    check(tick(5500,{chest,hint})==chest,"story unaffected")
    ctx.cfg.strategy="ContentFarmer"
    Tasks.reset()
    c.boss_lock,c.avoid_return,c.near_chests=false,false,false
    tick(0,{hint})
    check(tick(100,{chest,hint})==chest,"all off restores original behavior")
    return checks
end
