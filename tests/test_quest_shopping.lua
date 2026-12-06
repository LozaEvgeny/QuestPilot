local _,Q=...
local function scenario(fn)
    local saved={GetItemCount,GetItemInfo,C_Item,Auctionator,AuctionFrame,AuctionHouseFrame,InCombatLockdown,Q.knowledge}
    local bags,bank={},{}
    C_Item=nil
    GetItemCount=function(id,includeBank) return (bags[id] or 0)+(includeBank and (bank[id] or 0) or 0) end
    GetItemInfo=function(id) return "Item "..id,"|Hitem:"..id.."|h[Item "..id.."]|h" end
    AuctionFrame={IsShown=function() return true end};AuctionHouseFrame=nil
    InCombatLockdown=function() return false end
    local seen={};Auctionator={API={v1={MultiSearchAdvanced=function(caller,terms) seen.caller=caller;seen.terms=terms end}}}
    local model=Q.Journeys.ClassOverview(8410,{classID=7,faction="Horde",quests={},completed={}})
    local ok,err=pcall(fn,Q.QuestShopping,model.rows[1],bags,bank,seen,model)
    GetItemCount,GetItemInfo,C_Item,Auctionator,AuctionFrame,AuctionHouseFrame,InCombatLockdown,Q.knowledge=unpack(saved,1,8)
    assert(ok,err)
end

Test("quest shopping excludes owned banked and quest-only items",function()
    scenario(function(S,row,bags,bank,seen,model)
        bags[7069]=1;bank[7067]=1
        local terms=S.Terms(row);Eq(#terms,2)
        Eq(terms[1].searchString,"Item 7068");Eq(terms[1].quantity,1);assert(terms[1].isExact)
        Eq(terms[2].searchString,"Item 7070")
        local mats=S.Materials(row);Eq(mats[3].bank,1);Eq(mats[3].have,0)
        Eq(#S.Terms(model.rows[2]),0);Eq(#S.Terms(model.rows[3]),0)
        row.done=true;Eq(#S.Terms(row),0)
        local ok,reason=S.Search(row);assert(not ok);Eq(reason,"owned");Eq(seen.terms,nil)
    end)
end)

Test("quest shopping searches only explicit clicks and guards closed AH combat and missing addon",function()
    scenario(function(S,row,bags,bank,seen)
        S.Materials(row);S.Terms(row);S.Export(row);Eq(seen.terms,nil)
        AuctionFrame.IsShown=function() return false end
        local ok,reason=S.Search(row);assert(not ok);Eq(reason,"closed");Eq(seen.terms,nil)
        AuctionFrame.IsShown=function() return true end
        InCombatLockdown=function() return true end
        ok,reason=S.Search(row);assert(not ok);Eq(reason,"combat")
        InCombatLockdown=function() return false end
        ok,reason=S.Search(row,7068);assert(ok);Eq(reason,"searching")
        Eq(seen.caller,"QuestPilot");Eq(#seen.terms,1);Eq(seen.terms[1].searchString,"Item 7068")
        Auctionator=nil;ok,reason=S.Search(row);assert(not ok);Eq(reason,"addon")
    end)
end)

Test("quest shopping export matches Auctionator caret format and rejects delimiter injection",function()
    scenario(function(S,row)
        Eq(S.Export(row),'QuestPilot - 8410^"Item 7069"^"Item 7068"^"Item 7067"^"Item 7070"')
        GetItemInfo=function() return "Первородный огонь" end
        Eq(#S.Terms(row),4)
        for _,name in ipairs({'bad^term','bad;term','bad"term','bad\nterm','bad|term'}) do
            GetItemInfo=function() return name end
            local terms,reason=S.Terms(row);Eq(terms,nil);Eq(reason,"name")
            local value=S.Export(row);Eq(value,nil)
        end
        GetItemInfo=function(id) return "Item "..id end
        Auctionator.API.v1.MultiSearchAdvanced=function() error("unsupported") end
        local ok,reason=S.Search(row);assert(not ok);Eq(reason,"failed")
        GetItemCount=function() return nil end
        local terms,why=S.Terms(row);Eq(terms,nil);Eq(why,"counts")
    end)
end)
