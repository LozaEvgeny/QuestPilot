local _,Q=...
local U=Q.Util
local function fixture(fn)
    local old={state=Q.state,snapshot=Q.snapshot,knowledge=Q.knowledge,game=Q.game,api=ShortestPathForever,
        combat=InCombatLockdown,dead=UnitIsDeadOrGhost,refresh=Q.UI.Refresh,map=Q.Map.Open,bridge=U.Copy(Q.PathBridge)}
    local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    Q.state=Q.State.New({},"hint-coordinates")
    local s={quests={},completed={},items={[255662]=0,[255667]=0,[271882]=1},
        position={mapID=2652,x=.44,y=.36},faction="Horde",raceID=2,classID=7,locale="ruRU",level=40,historyKnown=true}
    for _,id in ipairs({96018,96010,93594,1051}) do
        k.cache[id]={id=id,name="Quest "..id,level=40,minLevel=1,locations={{mapID=2652,x=.461,y=.781}},
            turninLocations={{mapID=2652,x=.352,y=.466}}}
        s.quests[id]={title="Quest "..id,ready=false,objectives={}}
    end
    Q.snapshot,Q.knowledge,Q.game=s,k,{}
    Q.state.char.journey={kind="journal",questID=96018}
    local calls={}
    ShortestPathForever={API={version=2,NavigateRoute=function(owner,stops) calls.route=U.Copy(stops[1]);calls.owner=owner;return true end,
        Active=function() return false end,CurrentStop=function() end,Cancel=function() end}}
    Q.Map.Open=function(_,task) calls.map=U.Copy(task) end
    Q.UI.Refresh=function() end
    local before,journey=U.JSON(s),U.JSON(Q.state.char.journey)
    local ok,err=pcall(fn,s,k,calls,Q.HintUI)
    Eq(U.JSON(s),before,"click mutated journal/bags")
    Eq(U.JSON(Q.state.char.journey),journey,"click changed selected quest journey")
    Q.HintUI.frame:Hide()
    Q.state,Q.snapshot,Q.knowledge,Q.game=old.state,old.snapshot,old.knowledge,old.game
    ShortestPathForever,InCombatLockdown,UnitIsDeadOrGhost=old.api,old.combat,old.dead
    Q.UI.Refresh,Q.Map.Open=old.refresh,old.map
    for key in pairs(Q.PathBridge) do Q.PathBridge[key]=nil end
    for key,value in pairs(old.bridge) do Q.PathBridge[key]=value end
    assert(ok,err)
end

local function token(text,x,y)
    for link,label in text:gmatch("|H([^|]+)|h%[([^%]]+)%]|h") do
        if label==x..", "..y then return link end
    end
    error("missing clickable point "..x..", "..y)
end

Test("hint coordinates route all four pylon points without replacing the quest journey",function()
    fixture(function(s,k,calls,v)
        for _,p in ipairs({{46.1,78.1},{43.5,34.2},{73.0,23.3},{35.2,46.6}}) do
            v:Open(96018)
            assert(v.readBody.hyperlinksEnabled and v.actionPanel.hyperlinksEnabled and v.visual.hyperlinksEnabled)
            local link=token(v.expanded:GetText(),string.format("%.1f",p[1]),string.format("%.1f",p[2]))
            v.readBody.scripts.OnHyperlinkClick(v.readBody,link,"","LeftButton")
            assert(calls.route);Eq(calls.route.map,2652);assert(math.abs(calls.route.x-p[1]/100)<.000001)
            assert(math.abs(calls.route.y-p[2]/100)<.000001);Eq(calls.route.hold,false);Eq(calls.owner,"QuestPilot-map")
            Eq(v.frame:IsShown(),false)
        end
        v:Open(96018)
        local link=token(v.answer:GetText(),"46.1","78.1")
        assert(v.where:GetText():find("|H",1,true));v.actionPanel.scripts.OnHyperlinkClick(v.actionPanel,link,"","RightButton")
        Eq(calls.map.location.mapID,2652);Eq(calls.map.location.x,.461)
    end)
end)

Test("hint links retain Desolace map identity while the player and current quest point are in Shen'dralas",function()
    fixture(function(s,k,calls,v)
        for _,p in ipairs({{"67.9","78.9"},{"36.2","85.9"}}) do
            v:Open(96010)
            local link=token(v.expanded:GetText(),p[1],p[2])
            assert(v:TravelCoordinate(link,"LeftButton"));Eq(calls.route.map,1443)
        end
    end)
end)

Test("hint links refuse forged hidden stale combat dead and missing navigation clicks",function()
    fixture(function(s,k,calls,v)
        v:Open(96018)
        local link=token(v.answer:GetText(),"46.1","78.1")
        assert(not v:TravelCoordinate(link..":extra","LeftButton"));Eq(calls.route,nil)
        assert(not v:TravelCoordinate("item:6948","LeftButton"))
        assert(not v:TravelCoordinate(link,"MiddleButton"))
        InCombatLockdown=function() return true end
        assert(not v:TravelCoordinate(link,"LeftButton"));Eq(calls.route,nil)
        InCombatLockdown=function() return false end
        UnitIsDeadOrGhost=function() return true end
        assert(not v:TravelCoordinate(link,"LeftButton"));Eq(calls.route,nil)
        UnitIsDeadOrGhost=function() return false end
        local api=ShortestPathForever;ShortestPathForever=nil
        assert(not v:TravelCoordinate(link,"LeftButton"));Eq(calls.route,nil);assert(v.frame:IsShown())
        ShortestPathForever=api
        v:Open(96010);assert(not v:TravelCoordinate(link,"LeftButton"))
        v:Open(96018);assert(not v:TravelCoordinate(link,"LeftButton")) -- previous window session
        link=token(v.answer:GetText(),"46.1","78.1")
        s.quests[96018].ready=true
        assert(not v:TravelCoordinate(link,"LeftButton"));Eq(calls.route,nil)
        s.quests[96018].ready=false
        v:Open(96018);link=token(v.answer:GetText(),"46.1","78.1")
        v.frame:Hide();assert(not v:TravelCoordinate(link,"LeftButton"))
    end)
end)

Test("coordinate rendering escapes external markup and refuses unknown or ambiguous locations",function()
    local point={mapID=2652,x=.461,y=.781}
    local function render(text,points)
        return Q.Hints.CoordinateText(text,points,function(caption) return "LINK["..caption.."]" end)
    end
    Eq(render("46.1,78.1.",{point}),"LINK[46.1,78.1].")
    Eq(render("Пещеры Стенаний, 46.1, 78.1.",{point}),"Пещеры Стенаний, LINK[46.1, 78.1].")
    Eq(render("56.3, 92.2",{{mapID=1458,x=.5625,y=.922}}),"LINK[56.3, 92.2]")
    Eq(render("46.1, 78.1",{}),"46.1, 78.1")
    Eq(render("46.1, 78.1",{point,{mapID=1443,x=.461,y=.781}}),"46.1, 78.1")
    Eq(render("-46.1, 78.1; 146.1, 78.1; 4/8, 1/4",{point}),"-46.1, 78.1; 146.1, 78.1; 4/8, 1/4")
    Eq(render("|Hqphint:evil|htext|h",{}),"||Hqphint:evil||htext||h")
    Eq(render("||Hqphint:evil||htext||h",{}),"||Hqphint:evil||htext||h")
    Eq(render("46.1, 78.1",{{mapID=0,x=.461,y=.781}}),"46.1, 78.1")
end)
