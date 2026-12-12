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
