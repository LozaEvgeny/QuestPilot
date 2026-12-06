local _,Q=...
Test("BiS sets fill all sixteen slots without competing quest rewards",function()
    Eq(#Q.BiSData.sets,3)
    for _,spec in ipairs(Q.BiSData.sets) do
        Eq(#spec.entries,16);Eq(spec.hit,6)
        local ids,slots={},{}
        for _,e in ipairs(spec.entries) do
            assert(Q.BiSData.items[e.id]);assert(not ids[e.id]);assert(not slots[e.gameSlot])
            ids[e.id]=true;slots[e.gameSlot]=true
        end
        assert(not (ids[20133] and ids[20134]));assert(not (ids[13965] and ids[13968]))
        assert(slots[11] and slots[12] and slots[13] and slots[14] and slots[16] and slots[18]);assert(not slots[17])
    end
    local easy=Q.BiSData.sets[3]
    assert(easy.bonuses[1]:find("2%",1,true));assert(easy.knownGold>2900000 and easy.knownGold<3100000)
    assert(Q.BiSData.items[9533].name:find("Масонского",1,true))
end)

Test("BiS menu changes only the preview and preserves the active route",function()
    local b=Q.BiSUI;local oldTab,oldAdvanced=Q.UI.tab,Q.UI.advanced
    local before=Q.Util.JSON(Q.state.char);local oldSet,oldSelected=b.setIndex,b.selected
    b:Open();Eq(Q.UI.tab,"bis");Eq(b.frame:IsShown(),true);Eq(Q.MenuUI.body:IsShown(),false)
    Eq(Q.HandbookUI.frame:IsShown(),false);Eq(Q.FarmingUI.frame:IsShown(),false)
    for i=1,3 do
        b.tabs[i]:GetScript("OnClick")();Eq(b.setIndex,i)
        for j=1,16 do b.rows[j]:GetScript("OnClick")();Eq(b.selected,j);assert(#b.details.text>100) end
    end
    Eq(Q.Util.JSON(Q.state.char),before)
    Q.MenuUI:Open("route");Eq(b.frame:IsShown(),false);Eq(b.pending,nil)
    b.setIndex=oldSet;b.selected=oldSelected;Q.UI.tab=oldTab;Q.UI.advanced=oldAdvanced;Q.UI:Refresh()
end)

Test("BiS dressing room waits for the base and item cache and rejects stale set retries",function()
    local b=Q.BiSUI;local old={model=b.model,tab=Q.UI.tab,set=b.setIndex,selected=b.selected,info=GetItemInfo,citem=C_Item,current=b.current}
    local cache,applied={},{};local naked=0;local units={}
    b:Open()
    b.model={SetUnit=function(_,unit) units[#units+1]=unit end,GetModelFileID=function() return 55 end,
        Undress=function() naked=naked+1;applied={} end,TryOn=function(_,link) applied[#applied+1]=tonumber(link:match("item:(%d+)")) end}
    GetItemInfo=function(id) if cache[id] then return "Cached item" end end
    C_Item={RequestLoadItemDataByID=function() end}
    local ok,err=pcall(function()
        b.setIndex=1;b.current=false;b:Preview(true)
        b:Tick(.1);Eq(naked,0);Eq(#applied,0)
        b:Tick(.5);Eq(naked,1);Eq(#applied,0)
        for id in pairs(b.pending) do cache[id]=true end
        b:Tick(.5);Eq(#applied,10);Eq(units[1],"player");assert(b.modelStatus.text:find("Примерка",1,true))
        b.setIndex=3;b:Preview(true);b:Tick(.6)
        local expected={};for _,e in ipairs(Q.BiSData.sets[3].entries) do expected[e.id]=true end
        for id in pairs(b.pending) do cache[id]=true end
        b:Tick(.5);Eq(#applied,10)
        for _,id in ipairs(applied) do assert(expected[id],"stale item applied") end
        b.current=true;b:Preview(true);b:Tick(.6);Eq(naked,2);assert(b.modelStatus.text:find("Сейчас надето",1,true))
        b.current=false;cache={};b:Preview(true);b:Tick(.6);b:Tick(16)
        assert(b.modelStatus.text:find("Не загружено",1,true));Eq(b.age,nil)
        Q.MenuUI:Open("route");Eq(b.pending,nil);Eq(b.previewKey,nil)
    end)
    b.model=old.model;GetItemInfo=old.info;C_Item=old.citem;b.setIndex=old.set;b.selected=old.selected;b.current=old.current
    Q.UI.tab=old.tab;Q.UI:Refresh();assert(ok,err)
end)
