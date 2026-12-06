local _,Q=...
Test("NPC gossip offers retain live titles without database or coordinates and are bounded",function()
    local old=C_GossipInfo
    C_GossipInfo={GetAvailableQuests=function() return {{questID=90001,title="New | quest"},{questID=90001,title="Duplicate"},
        {questID=90002,title="Ignored",isIgnored=true},{questID=-1,title="Title only"}} end}
    local s=Q.State.New({},"offers"); local g=Q.GameAdapter.New(s)
    g:Offers(); Eq(g.offered[90001],true); Eq(g.offered[90002],nil); Eq(#g.offerRows,2)
    Eq(g.offerRows[1].title,"New | quest"); Eq(g.offerRows[2].id,nil)
    Eq(#g:VisibleOffers({quests={[90001]={}}},s.char.preferences),1)
    g:RemoveOffer(90001); Eq(#g.offerRows,1)
    g:ClearOffers(); Eq(#g.offerRows,0); Eq(g.dialogKind,nil)
    C_GossipInfo={GetAvailableQuests=function() local out={} for i=1,100 do out[i]={questID=i,title="A"} end return out end}
    g:Offers(); Eq(#g.offerRows,50)
    C_GossipInfo=old
end)

Test("legacy quest greeting uses actual fifth-return ID not gossip index",function()
    local a,b,c=GetNumAvailableQuests,GetAvailableTitle,GetAvailableQuestInfo
    GetNumAvailableQuests=function() return 2 end
    GetAvailableTitle=function(i) return "Greeting " .. i end
    GetAvailableQuestInfo=function(i) return false,0,false,false,i==1 and 90003 or nil end
    local g=Q.GameAdapter.New(Q.State.New({},"greeting")); g:Offers("greeting")
    Eq(g.offerRows[1].id,90003); Eq(g.offerRows[2].id,nil); Eq(g.offered[1],nil); Eq(g.offered[2],nil)
    GetNumAvailableQuests,GetAvailableTitle,GetAvailableQuestInfo=a,b,c
end)

Test("dialog offers are isolated from leveling and expire on removal close or NPC switch",function()
    local oldID,oldTitle=GetQuestID,GetTitleText
    GetQuestID=function() return 92612 end;GetTitleText=function() return "Помощь на Лунной поляне" end
    local ok,err=pcall(function()
        local g=Q.GameAdapter.New(Q.State.New({},"hyjal-offers"))
        g:Offers("detail");local s=g:Snapshot()
        Eq(s.dialogOffers[92612],true);Eq(next(s.offered),nil)
        g:RemoveOffer(92612);Eq(next(g:Snapshot().dialogOffers),nil)
        Eq(s.dialogOffers[92612],true) -- snapshot has its own immutable copy
        g:Offers("detail");g:ClearOffers();Eq(next(g:Snapshot().dialogOffers),nil)
        g:Offers("detail");GetQuestID=function() return 96930 end;g:Offers("detail")
        s=g:Snapshot();Eq(s.dialogOffers[92612],nil);Eq(s.dialogOffers[96930],true)
        GetQuestID=function() return "92612" end;g:Offers("detail")
        Eq(next(g:Snapshot().dialogOffers),nil) -- title/string ID never proves availability
    end)
    GetQuestID,GetTitleText=oldID,oldTitle;assert(ok,err)
end)
