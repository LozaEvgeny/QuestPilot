local _,Q=...
local U=Q.Util
local function fixture(fn)
    local saved={state=Q.state,snapshot=Q.snapshot,knowledge=Q.knowledge,game=Q.game,map=C_Map,
        open=Q.Map.Open,follow=Q.Journeys.FollowJournalQuest,combat=InCombatLockdown}
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    Q.state=Q.State.New({},"quest-hint-test")
    local s={quests={},completed={},items={},position={mapID=1416,x=.2,y=.4},faction="Horde",raceID=2,classID=7,
        locale="ruRU",level=40,historyKnown=true}
    for _,id in ipairs({1048,1049,1050,1051,1053,1113,1160,1951,96800,880009}) do
        k.cache[id]={id=id,name="Quest "..id,level=33,minLevel=1,locations={{mapID=1416,x=.323,y=.328}},
            turninLocations={{mapID=1424,x=.626,y=.19}}}
    end
    s.quests[1051]={title="Месть Воррела",ready=false,objectives={{text="Кольцо: 0/1",type="item",finished=false,numFulfilled=0,numRequired=1}}}
    Q.snapshot,Q.knowledge=s,k;Q.game={Snapshot=function() return U.Copy(s) end}
    local calls={};Q.Map.Open=function(_,task) calls.map=task end
    Q.Journeys.FollowJournalQuest=function(id) calls.follow=id;return true end
    local before=U.JSON(Q.state.char)
    local ok,err=pcall(fn,s,k,calls)
    Eq(U.JSON(Q.state.char),before,"browsing hints mutated saved state")
    if Q.HintUI.frame then Q.HintUI.frame:Hide() end
    Q.state,Q.snapshot,Q.knowledge,Q.game=saved.state,saved.snapshot,saved.knowledge,saved.game
    C_Map,Q.Map.Open,Q.Journeys.FollowJournalQuest,InCombatLockdown=saved.map,saved.open,saved.follow,saved.combat
    assert(ok,err)
end

Test("quest hint follows real readiness and never treats bag count as completion",function()
    fixture(function(s,k)
        s.items[5538]=1
        local c=Q.Hints.Card(1051,k,s,Q.state.char.preferences)
        Eq(c.action,"objective");assert(c.answer:find("Нэнси",1,true));Eq(c.location.mapID,1416)
        Eq(c.itemID,5538);Eq(#c.nodes,3)
        s.quests[1051].ready=true
        c=Q.Hints.Card(1051,k,s,Q.state.char.preferences)
        Eq(c.action,"turnin");assert(c.answer:find("Монике",1,true));Eq(c.location.mapID,1424)
        Eq(c.itemID,nil);assert(not c.answer:find("Нэнси",1,true))
        s.quests[1051]=nil;s.completed[1051]=true
        c=Q.Hints.Card(1051,k,s,Q.state.char.preferences)
        Eq(c.action,"completed");Eq(c.location,nil);Eq(c.inJournal,false)
    end)
end)

Test("different Scarlet book quests have distinct visual landmarks and suppress false outdoor pins",function()
    fixture(function(s,k)
        for _,id in ipairs({1049,1160,96800}) do s.quests[id]={title="Book",ready=false,objectives={}} end
        local a=Q.Hints.Card(1049,k,s,Q.state.char.preferences)
        local b=Q.Hints.Card(1160,k,s,Q.state.char.preferences)
        local c=Q.Hints.Card(96800,k,s,Q.state.char.preferences)
        Eq(a.itemID,5535);Eq(b.itemID,5861);Eq(c.itemID,273169)
        assert(a.answer:find("полке",1,true));assert(b.answer:find("стола",1,true));assert(c.answer:find("справа",1,true))
        for _,v in ipairs({a,b,c}) do Eq(v.location,nil);Eq(v.task.location,nil);assert(v.task.indoor) end
    end)
end)

Test("hint UI refresh changes target and retains completed objective rows",function()
    fixture(function(s,k,calls)
        local v=Q.HintUI;v:Open(1051)
        assert(v.answer:GetText():find("Нэнси",1,true));Eq(v.card.action,"objective")
        s.quests[1051].ready=true;s.quests[1051].objectives[1].finished=true
        s.quests[1051].objectives[1].numFulfilled=1
        v:Refresh();assert(v.answer:GetText():find("Монике",1,true))
        Eq(v.card.location.mapID,1424);assert(v.goalsText:GetText():find("1/1",1,true))
        v.goalsTab.scripts.OnClick();Eq(v.body:IsShown(),false);Eq(v.goals:IsShown(),true)
        v.hintTab.scripts.OnClick();Eq(v.body:IsShown(),true);Eq(v.goals:IsShown(),false)
        Eq(calls.map,nil);Eq(calls.follow,nil)
        s.quests[1051]=nil;s.completed[1051]=true
        Eq(v:Map(),false);Eq(v:Follow(),false);Eq(calls.follow,nil)
    end)
end)

Test("hint map and follow clicks resolve fresh selection and refuse combat or abandoned quest",function()
    fixture(function(s,k,calls)
        local v=Q.HintUI;v:Open(1051)
        InCombatLockdown=function() return true end;v:Refresh()
        Eq(v.mapButton:IsEnabled(),false);Eq(v.follow:IsEnabled(),false)
        Eq(v:Map(),false);Eq(v:Follow(),false)
        InCombatLockdown=function() return false end
        s.quests[1051].ready=true;Eq(v:Map(),true);Eq(calls.map.action,"turnin");Eq(calls.map.location.mapID,1424)
        v:Open(1051);Eq(v:Follow(),true);Eq(calls.follow,1051)
        calls.follow=nil;v:Open(1051);s.quests[1051]=nil
        Eq(v:Follow(),false);Eq(calls.follow,nil)
    end)
end)

Test("native map tile layout is bounded row-major and clips last tiles",function()
    fixture(function()
        C_Map={GetMapArtLayers=function() return {{layerWidth=1002,layerHeight=668,tileWidth=256,tileHeight=256}} end,
            GetMapArtLayerTextures=function() return {1,2,3,4,5,6,7,8,9,10,11,12} end}
        local p={mapID=1416,x=.323,y=.328}
        local layout=Q.Hints.MapTiles(p,386,244)
        Eq(#layout.tiles,12);Eq(layout.tiles[5].x,0);assert(layout.tiles[5].y>0)
        Eq(layout.tiles[4].u,234/256);Eq(layout.tiles[12].v,156/256)
        assert(layout.width<=386 and layout.height<=244)
        C_Map.GetMapArtLayers=function() return {{layerWidth=100000,layerHeight=1000,tileWidth=1,tileHeight=1}} end
        Eq(Q.Hints.MapTiles(p,386,244),nil)
        C_Map.GetMapArtLayers=function() error("not loaded") end;Eq(Q.Hints.MapTiles(p,386,244),nil)
        Eq(Q.Hints.MapTiles({mapID=1,x=2,y=.5},386,244),nil)
    end)
end)

Test("missing map art shows useful landmarks and switching quests cannot reuse old pin",function()
    fixture(function(s,k)
        C_Map={}
        local v=Q.HintUI;v:Open(1051)
        Eq(v.pin:IsShown(),false);Eq(v.nodes[1]:IsShown(),true)
        s.quests[1049]={title="Компендиум",ready=false,objectives={}}
        v:Open(1049);Eq(v.mapButton:IsEnabled(),false);Eq(v.mapCanvas:IsShown(),false)
        assert(v.nodes[2].title:GetText():find("полка",1,true))
        v:Cycle(1);Eq(v.id,1051);Eq(v.card.itemID,5538)
    end)
end)

Test("all authored cards fit their text panels in Russian and English",function()
    fixture(function(s,k)
        local v=Q.HintUI
        local previousLocale=Q.state.char.preferences.uiLocale
        for _,locale in ipairs({"ruRU","enUS"}) do
            Q.state.char.preferences.uiLocale=locale
            for id in pairs(Q.QuestHints) do
                s.quests[id]={title="Quest",ready=false,objectives={}}
                v:Open(id)
                assert(v.summary:GetStringHeight()<=v.summary:GetHeight(),"summary overflow "..id..locale)
                assert(v.answer:GetStringHeight()<=v.answer:GetHeight(),"answer overflow "..id..locale)
                assert(v.tip:GetStringHeight()<=v.tip:GetHeight(),"tip overflow "..id..locale)
                for _,n in ipairs(v.nodes) do if n:IsShown() then
                    assert(n.body:GetStringHeight()<=n.body:GetHeight(),"node overflow "..id..locale)
                end end
            end
        end
        Q.state.char.preferences.uiLocale=previousLocale
    end)
end)

Test("uncurated failed and absent quests have honest fallback without a fake route",function()
    fixture(function(s,k)
        s.quests[880009]={title="Unknown mechanism",ready=false,failed=true,objectives={}}
        local v=Q.HintUI;v:Open(880009)
        assert(v.answer:GetText():find("провалено",1,true));Eq(v.follow:IsEnabled(),false);Eq(v.mapButton:IsEnabled(),false)
        Eq(Q.Hints.Card(889999,k,s,Q.state.char.preferences),nil)
        Eq(v:Open("1051"),false)
    end)
end)
