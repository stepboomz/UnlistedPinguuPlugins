-- Insert expedition.lua at MODULE without its final return. All SDK calls are mocked.
local moves = 0
local function require(name)
    if name=="bot.move" then return {to=function() moves+=1 return "moving" end} end
    return {}
end
local core={log=function() end,nav={is_reachable=function()return true end},storage={set=function()end},game_ui={is_open=function()return true end}}
-- MODULE
local ctx={pos={x=2049,y=1788},now=0,area={get_id=function()return "Headland" end},mcfg=function()return {} end}
local site={index=1,det={x=2227,y=2547},left=1,deployed={{x=2220,y=2540}}}
local s={exc={site},detonators={},remnants={},explosives={}}
local task={key="exped_placement:1",data={index=1},kind="expedition"}
local function time(n)
    ctx.now=n
    st.snap,st.snap_at=s,n
end
local n=0
local function check(v,msg)
    assert(v,msg)
    n+=1
end
time(0)
check(unconfirmed(ctx,site),"distant, missing")
check(not awaiting(ctx,site),"no high priority resume")
check(not leftover_position(ctx,s),"no leftover target")
check(run_expedition(task,ctx)=="done","cached placement released")
st.records[1]={locs=site.deployed}
check(run_cleanup(task,ctx)=="done","no premature cleanup")
check(M.run({key="exped_leftover",kind="goto",data={index=1},cell=site.det},ctx)=="done","cached goto released")
time(28000)
check(unconfirmed(ctx,site) and not st.fired[1],"far timeout must not count as fired")
check(moves==0,"no travel back")
ctx.pos=site.det
check(unconfirmed(ctx,site),"wait for streaming")
local live={get_position=function()return site.det end,is_targetable=function()return true end,get_state_machine=function()return {} end}
site.entity=live
check(not unconfirmed(ctx,site) and not st.missing[1],"reset on return")
check(awaiting(ctx,site) and leftover_position(ctx,s)==site,"restored live target")
live.get_state_machine=function()return {activated=1} end
check(not awaiting(ctx,site) and not leftover_position(ctx,s),"already fired")
check(run_expedition(task,ctx)=="done","already activated, no interact")
site.entity=nil
for _,t in ipairs({29000,30000,31000}) do time(t) check(unconfirmed(ctx,site),"near grace") end
time(32000)
check(not unconfirmed(ctx,site) and st.fired[1],"allow cleanup after 3 seconds nearby")
st=fresh()
core.storage.get=function()return {area="Headland",x=2220,y=2540,n=1,i=1} end
chain_of(ctx,s,site)
check(not st.fired[1],"first checkpoint not proof")
site.deployed={}
ctx.area.get_id=function()return "ExpeditionLogBook1" end
check(awaiting(ctx,site),"unused logbook discovery")
time(33000)
check(run_expedition(task,ctx)=="done" and not awaiting(ctx,site),"no loop on empty site")
check(moves==0,"no phantom movement")
return n
