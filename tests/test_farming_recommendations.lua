local _,Q=...
local F=Q.Farming
-- Synthetic cards keep recommendation regression coverage in the public build
-- without redistributing any of the purchased catalog.
local function fixture(fn)
    local function card(id,level,mapID,faction,x)
        return {id=id,level=level,faction=faction,title="Test farm "..id,zone="Test zone",body="",note="",category="Test",
            destinations={{name="Test camp",point={mapID=mapID,x=x or .5,y=.5}}}}
    end
    local cards={card(1,19,1421),card(2,20,1413),card(3,14,1413),card(4,21,1413),
        card(5,16,1413),card(6,nil,1413),card(7,19,1413,"Alliance"),card(8,19,1413,nil,.9),card(9,19,1413,nil,.51)}
    local original=Q.Locale.Catalog
    Q.Locale.Catalog=function(name) if name=="FarmingData" then return {cards=cards} end;return original(name) end
    local ok,err=pcall(fn,cards,{level=19,classID=3,faction="Horde",position={mapID=1413,x=.5,y=.5}})
    Q.Locale.Catalog=original;assert(ok,err)
end

Test("farm recommendations prefer current zone level fit and nearest same-level camp",function()
    fixture(function(cards,s)
        local list=F.List(s,"",false)
        Eq(#list,5);Eq(list[1].id,9);Eq(list[2].id,8);Eq(list[3].id,2);Eq(list[4].id,5);Eq(list[5].id,1)
        Eq(F.Band(cards[2],s),"soon");Eq(F.Band(cards[3],s),"lower");Eq(F.Band(cards[4],s),"later")
        local hunter=Q.Util.JSON(list);s.classID=8;Eq(Q.Util.JSON(F.List(s,"",false)),hunter)
        s.level=20;Eq(F.Band(cards[2],s),"now")
    end)
end)

Test("farm catalog and explicit searches keep older future unknown and other-faction spots",function()
    fixture(function(cards,s)
        Eq(#F.List(s,"",true),9)
        for _,id in ipairs({3,4,6,7}) do
            local found=F.List(s,"Test farm "..id,false);Eq(#found,1);Eq(found[1].id,id)
        end
        Eq(#F.List(s,"",false,"Other"),0)
        s.position=nil;Eq(F.LocalDestination(cards[1],s),nil)
        Eq(F.List(s,"",false)[1].id,1)
        Eq(F.LocalityText(cards[1],s),Q.Locale.Translate("Твоя зона неизвестна"))
        s.level=nil;Eq(#F.List(s,"",false),0);Eq(#F.List(s,"",true),9)
    end)
end)

Test("farm nearest camp never compares coordinates across maps or mutates destinations",function()
    fixture(function(cards,s)
        local card=cards[1]
        card.destinations[2]={name="Far local",point={mapID=1413,x=.95,y=.95}}
        card.destinations[3]={name="Near local",point={mapID=1413,x=.52,y=.5}}
        local before=Q.Util.JSON(card)
        local destination,index=F.LocalDestination(card,s);Eq(index,3);Eq(destination.name,"Near local")
        s.position.mapID=1421;destination,index=F.LocalDestination(card,s);Eq(index,1)
        Eq(Q.Util.JSON(card),before)
        s.position.mapID=999;Eq(F.LocalDestination(card,s),nil)
    end)
end)

Test("all-level farming puts local unknown-level spots before distant matching-level farms",function()
    fixture(function(cards,s)
        s.level=60;cards[1].level=60
        local list=F.List(s,"",true);local localUnknown,distant
        for i,c in ipairs(list) do
            if c.id==6 then localUnknown=i end
            if c.id==1 then distant=i end
        end
        assert(localUnknown and distant and localUnknown<distant)
        Eq(F.Band(cards[6],s),"unknown")
        -- Choosing the level filter must not claim unknown requirements fit.
        for _,c in ipairs(F.List(s,"",false)) do assert(c.id~=6) end
    end)
end)

Test("reviewed zone-only farms are local without acquiring a route or translated-name dependency",function()
    fixture(function(cards,s)
        local c=cards[6];c.destinations={};c.zoneMapID=1413;c.zone="Unrelated localized name"
        local before=Q.Util.JSON(c)
        Eq(F.InCurrentZone(c,s),true);Eq(F.LocalDestination(c,s),nil);Eq(F.Task(c),nil)
        Eq(F.LocalityText(c,s),Q.Locale.Translate("В твоей зоне; точка не подтверждена"))
        Eq(Q.Util.JSON(c),before)
        s.position.mapID=1421;Eq(F.InCurrentZone(c,s),false)
        s.position.mapID=1413;c.zoneMapID="1413";Eq(F.InCurrentZone(c,s),false)
        c.zoneMapID=1413;c.destinations={{point={mapID=1421,x=.5,y=.5}}}
        Eq(F.InCurrentZone(c,s),false)
        c.destinations={};s.position=nil;Eq(F.InCurrentZone(c,s),false)
    end)
end)

Test("direct farming search keeps priority over a local body-only match",function()
    fixture(function(cards,s)
        cards[8].body="Test farm 1"
        local found=F.List(s,"Test farm 1",true)
        Eq(#found,2);Eq(found[1].id,1);Eq(found[2].id,8)
    end)
end)

Test("farm secure click rejects a changed farm even when the creature name and ID match",function()
    local current={id=12345,name="Test creature",farmID=1,action="farm"}
    local b=Q.Automation.CreateTargetButton(UIParent,"QuestPilotFarmTargetSquare",function() return current end)
    Q.Automation.ConfigureTargetButton(b,current,6);b:Show()
    b.scripts.PreClick(b,"LeftButton",false);Eq(b.attributes.type,"macro");Eq(b.clickExpected.farmID,1)
    current={id=12345,name="Test creature",farmID=2,action="farm"}
    b.scripts.PreClick(b,"LeftButton",false);Eq(b.attributes.type,nil);Eq(b.clickExpected,nil)
    current=nil;b.scripts.PreClick(b,"LeftButton",false);Eq(b.attributes.type,nil)
    b:Hide()
end)
