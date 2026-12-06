local _,Q=...
local A=Q.DungeonAtlas
Test("atlas keeps the complete item signature for icons and class filtering",function()
    local old=_G.C_Item
    _G.C_Item={GetItemInfo=function() return "Sword","item:123",3,50,40,"Weapon","Sword",1,"INVTYPE_WEAPON",12345,100,2,7 end,
        GetItemStats=function() return {ITEM_MOD_AGILITY_SHORT=5} end}
    local v=A.Item({id=123,name="fallback",kind="",quality=1})
    Eq(v.equip,"INVTYPE_WEAPON");Eq(v.icon,12345);Eq(v.classID,2);Eq(v.subID,7)
    Eq(A.Relevant(v,{id="2",role="agi",class="SHAMAN"}),false)
    _G.C_Item=old
end)
Test("atlas specialization leaves ambiguous unloaded and mixed items visible",function()
    local s={id="2",class="SHAMAN",role="agi"}
    Eq(A.Relevant({loaded=false},s),true)
    Eq(A.Relevant({loaded=true,stats={}},s),true)
    Eq(A.Relevant({loaded=true,stats={ITEM_MOD_AGILITY_SHORT=2,ITEM_MOD_INTELLECT_SHORT=2}},s),true)
    Eq(A.Relevant({loaded=true,stats={ITEM_MOD_INTELLECT_SHORT=10}},s),false)
    Eq(A.Relevant({loaded=true,stats={ITEM_MOD_INTELLECT_SHORT=10}},{id="all"}),true)
end)
Test("atlas cloth class rejects plate but keeps cloaks and healer gear",function()
    local s={id="1",class="PRIEST",role="heal"}
    Eq(A.Relevant({loaded=true,classID=4,subID=4,equip="INVTYPE_CHEST"},s),false)
    Eq(A.Relevant({loaded=true,classID=4,subID=1,equip="INVTYPE_CLOAK",stats={ITEM_MOD_INTELLECT_SHORT=2}},s),true)
    Eq(A.Relevant({loaded=true,stats={ITEM_MOD_STRENGTH_SHORT=10}},s),false)
end)
Test("atlas talent auto detection has an explicit all-loot fallback for hybrid ties",function()
    local old=_G.GetTalentTabInfo
    _G.GetTalentTabInfo=function(i) return "Tree"..i,123,i==2 and 31 or 0 end
    Eq(A.Spec("auto").role,"agi");Eq(A.Spec("2").name,"Tree2")
    _G.GetTalentTabInfo=function(i) return "Tree"..i,123,i<3 and 20 or 0 end
    Eq(A.Spec("auto").role,nil);Eq(A.Spec("malformed").id,"all")
    _G.GetTalentTabInfo=old
end)
Test("atlas texture paths reject traversal schemes and oversized values",function()
    Eq(A.Texture("Interface\\..\\WTF\\secret"),nil);Eq(A.Texture("https://example.com/a"),nil)
    Eq(A.Texture("Interface\\Icons\\INV_Misc_Book_09"),"Interface\\Icons\\INV_Misc_Book_09")
    Eq(A.Texture(12345),12345);Eq(A.Texture(0/0),nil)
end)
Test("atlas read-only provider validation rejects invalid coordinates and retains unplaced bosses",function()
    local old=_G.ForeverDungeonJournal_NS
    _G.ForeverDungeonJournal_NS={DB={["Ragefire Chasm"]={bosses={{name="One",loot={{11,"Item","Weapon",3}}},{name="Two",loot={}}}}},
        DUNGEON_MAPS={["Ragefire Chasm"]={floors={{texture="Interface\\Icons\\Map"}},bosses={{name="One",x=.5,y=.4},{name="Two",x=2,y=.4}}}}}
    local before=Q.Util.JSON(_G.ForeverDungeonJournal_NS)
    local v=A.Data("rfc");Eq(#v.bosses,2);Eq(#v.pins,1);Eq(v.bosses[1].order,1);Eq(v.bosses[2].order,nil)
    v.bosses[1].loot[1].name="changed"
    Eq(before,Q.Util.JSON(_G.ForeverDungeonJournal_NS))
    _G.ForeverDungeonJournal_NS=old
end)
Test("atlas reads Forever trait groups and active spec-group config without legacy globals",function()
    local oldTalent,oldTraits,oldClass,oldSpec=GetTalentTabInfo,C_Traits,C_ClassTalents,C_SpecializationInfo
    GetTalentTabInfo=nil;C_ClassTalents=nil
    C_SpecializationInfo={GetActiveSpecGroup=function() return 2 end,GetCombatConfigIDForSpecGroup=function(g) Eq(g,2);return 42 end}
    C_Traits={GetConfigInfo=function(id) Eq(id,42);return {treeIDs={99}} end,
        GetGroupDisplayInfoByTreeID=function() return {{groupID=7,orderIndex=2,displayName="Enhancement"},{groupID=6,orderIndex=1,displayName="Elemental"},{groupID=8,orderIndex=3,displayName="Restoration"}} end,
        GetTreeNodes=function() return {1,2,3} end,
        GetNodeInfo=function(_,id) return {groupIDs={id==3 and 6 or 7},ranksPurchased=id==3 and 2 or 5} end}
    local v=A.Spec("auto");Eq(v.role,"agi");assert(v.name:find("Enhancement",1,true))
    Eq(A.Spec("3").name,"Restoration")
    GetTalentTabInfo,C_Traits,C_ClassTalents,C_SpecializationInfo=oldTalent,oldTraits,oldClass,oldSpec
end)
