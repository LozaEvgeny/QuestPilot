local Q=QuestPilot
Q:Initialize();local k=Q.knowledge;k:Index()
local s=Q.game:Snapshot();s.classID=3;s.class="HUNTER";s.raceID=96;s.faction="Horde"
s.historyKnown=true;s.reputations[68]=4613;s.position={mapID=1424,x=.62,y=.20}
Q.snapshot=s
local count=0
for _,chapter in ipairs(Q.UndercityData.chapters) do
    for _,id in ipairs(chapter.ids) do
        local fact=k:Get(id);assert(fact,"Missing curated quest "..id)
        assert(not fact.classMask or fact.classMask==0 or Q.Util.MaskMatches(fact.classMask,3),"Class quest "..id)
        assert(Q.Util.RaceMatches(fact.raceMask,96)~=false,"Skyborne restriction "..id)
        assert(not fact.repeatable,"Repeatable entered one-time itinerary "..id)
        count=count+1
    end
end
assert(count==209)
for _,row in ipairs(Q.UndercityData.cloth) do
    local f=k:Get(row.id);assert(f and f.minLevel==row.min)
    assert(f.finishers[1][1]==14729)
    local rep=k:Read("Quest",row.id,"reputationReward");local found=false
    for _,r in ipairs(rep) do if r[1]==68 and r[2]==row.rep then found=true end end
    assert(found,"Cloth reward "..row.id)
end
assert(k:Read("Npc",10042,"name"),"Corrupted Saber identity")
local giverPoints=k:Spawns("Npc",9996);assert(#giverPoints>0 and giverPoints[1].mapID==1448)
s.level=29
local first=Q.Undercity.Target(true);assert(first.id==527 and first.action=="accept")
local actor=Q.Guide.ActionNPC(first,k,s,Q.state.char.preferences)
assert(actor and actor.id==2215,"Initial giver must be Darthalia")
assert(Q.Guide.PreviewNPCs(first,k,s,Q.state.char.preferences)[1].id==actor.id)
-- At level 33, early grey quests must not become an XP fallback; required
-- introductions and completed turn-ins are the only known-low-level exceptions.
do
    s.level=33
    for mode=1,3 do
        local progress=Q.Undercity.Progress(s,k,Q.state.char.preferences,mode)
        local task=progress.task
        if task and Q.Undercity.LowLevel(k:Get(task.id),s.quests[task.id],s) then
            assert(task.undercityXPNote,"Unexplained low-level XP task "..task.id)
        end
    end
    Q.state.char.undercityMode=2
    local progress=Q.Undercity.Current(s,false)
    assert(progress.filtered>0,"Early-zone XP filter hid nothing")
    assert(not progress.task,"Early-zone catch-up still offers grey quests at level 33")
    Q.state.char.undercityXPFilter=false
    assert(Q.Undercity.Target(true),"Reputation catch-up cannot be restored")
    Q.state.char.undercityXPFilter=nil;Q.state.char.undercityMode=1;s.level=29
end
-- Turning in the first chain stage must unlock the continuation instead of repeating it.
s.completed[527]=true;s.quests[528]={title=k:Name(528,s),ready=true,objectives={}}
assert(Q.Undercity.Target(true).id==528)
s.quests[528]=nil;s.completed[528]=true
assert(Q.Undercity.Target(true).id~=527 and Q.Undercity.Target(true).id~=528)
do
    local item=k:Get(1480).starters[3][1]
    local old,oldC=GetItemCount,C_Item and C_Item.GetItemCount
    GetItemCount=function(id) return id==item and 1 or 0 end
    if C_Item then C_Item.GetItemCount=GetItemCount end
    Q.game:Enrich(s,k,{1480});assert(s.items[item]==1,"Starter item not read from bags")
    GetItemCount=old;if C_Item then C_Item.GetItemCount=oldC end
end
-- Item-only starters must never send the player to a fictitious quest giver.
for _,id in ipairs({1480,361,95328,460}) do
    local f=k:Get(id);local item=f.starters[3][1]
    local task={id=id,action="accept"};s.items[item]=1
    Q.Undercity.AdjustItemStart(task,k,s)
    assert(task.fromBag and not task.location and task.instruction)
    s.items[item]=0;task={id=id,action="accept"}
    Q.Undercity.AdjustItemStart(task,k,s)
    assert(task.undercityItemStage=="drop" and task.instruction)
    if task.location then
        local field=task.location.entity=="Npc" and "npcDrops" or "objectDrops"
        local found=false;for _,source in ipairs(k:Read("Item",item,field) or {}) do if source==task.location.entityID then found=true end end
        assert(found,"Starter source identity was guessed")
    end
end
-- Simulate each level band's previous content as completed, leaving its own
-- prerequisites complete as appropriate; ensure selection remains level-gated.
for _,level in ipairs({29,33,40,43,50,52,56,60}) do
    s.level=level;s.quests={};s.completed={}
    for _,entry in ipairs(Q.Undercity.Catalog(k)) do
        local f=k:Get(entry.id)
        if f and (f.level or 0)<level-4 then s.completed[entry.id]=true end
    end
    for mode=1,3 do
        local progress=Q.Undercity.Progress(s,k,Q.state.char.preferences,mode)
        if progress.task then
            assert(not s.completed[progress.task.id],"Completed work selected")
            assert((k:Get(progress.task.id).minLevel or 1)<=level,"Level gate bypassed")
            assert(mode==3 or not progress.chapter.group,"Group quest entered solo route")
        end
    end
end
-- Real item-use event: no kitten carrier is never accepted as turn-in evidence.
s.level=54;s.quests={[4506]={title=k:Name(4506,s),ready=false,objectives={{text="Return cat",type="event",finished=false}}}}
s.items[12565]=1
local carrier=Q.Undercity.Target(true);assert(carrier.id==4506 and carrier.undercityStage=="carrier")
assert(carrier.location.mapID==1448 and not Q.Guide.ActionNPC(carrier,k,s,Q.state.char.preferences))
s.items[12565]=0
local escort=Q.Undercity.Target(true);assert(escort.id==4506 and escort.undercityStage=="escort")
assert(Q.Guide.ActionNPC(escort,k,s,Q.state.char.preferences).id==10042)
assert(not Q.Guide.ActionNPC(carrier,k,s,Q.state.char.preferences),"Stale item-use task still targets")
s.quests[4506].ready=true
assert(Q.Guide.ActionNPC(Q.Undercity.Target(true),k,s,Q.state.char.preferences).id==9996)
-- Every catalog page renders using the real localized provider; browsing must
-- not silently replace the player's active journey.
Q.HandbookUI:Open("chains");Q.HandbookUI.chain="undercity"
local before=Q.state.char.activeGuide
for mode=1,4 do
    Q.state.char.undercityMode=mode;Q.HandbookUI:Refresh()
    assert(type(Q.HandbookUI.details:GetText())=="string")
    assert(Q.state.char.activeGuide==before)
end
assert(#Q.errors==0,table.concat(Q.errors,"\n"))
print("PASS Undercity real provider: "..count.." curated quests, "..#Q.Undercity.IDs(k).." IDs with prerequisites, Skyborne gates, NPC transitions, item escort and four modes ("..GetLocale()..")")
