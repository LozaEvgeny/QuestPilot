local _,Q=...
local function globals(values,fn)
    local old={}
    for key,value in pairs(values) do old[key]=_G[key];_G[key]=value~=false and value or nil end
    local ok,err=pcall(fn)
    for key in pairs(values) do _G[key]=old[key] end
    assert(ok,err)
end
Test("equipment report captures live enchanted slots stats talents skills and auras without personal identity",function()
    globals({
        UnitFactionGroup=function() return "Horde","Орда" end,
        GetInventoryItemID=function(_,slot) if slot==16 then return 123 end end,
        GetInventoryItemLink=function(_,slot) if slot==16 then return "|cffa335ee|Hitem:123:456:0:0:0:0:0:0:60|h[Топор]|h|r" end end,
        C_Item={GetItemInfo=function() return "Топор",nil,4,60,55,"Оружие","Двуручные топоры",1,"INVTYPE_2HWEAPON" end,
            GetItemStats=function() return {ITEM_MOD_HIT_RATING_SHORT=2,BAD=0/0,["script<script>"]=10} end},
        GetHitModifier=function() return 7 end,GetSpellHitModifier=function() return 0 end,
        GetNumTalentTabs=function() return 1 end,GetNumTalents=function() return 1 end,
        GetTalentInfo=function() return "Приливная концентрация",nil,1,2,2,2 end,
        GetNumSkillLines=function() return 2 end,
        GetSkillLineInfo=function(i) if i==1 then return "Оружие",true,false end;return "Двуручные топоры",false,false,300,0,5,300 end,
        C_UnitAuras={GetAuraDataByIndex=function(_,i,filter) if i==1 and filter=="HELPFUL" then return {name="Бонус",applications=1,spellId=123456,sourceUnit="otherplayer"} end end},
    },function()
        local before=Q.Util.JSON(Q.state.char);local r=Q.game:EquipmentReport()
        Eq(r.faction,"Horde");Eq(#r.equipment,19);Eq(r.equipment[16].id,123);Eq(r.equipment[16].itemString,"item:123:456:0:0:0:0:0:0:60")
        Eq(r.equipment[16].equip,"INVTYPE_2HWEAPON");Eq(r.equipment[16].stats.ITEM_MOD_HIT_RATING_SHORT,2)
        Eq(r.equipment[16].stats.BAD,nil);Eq(r.equipment[17].state,"empty");Eq(r.pendingItems,0)
        Eq(r.api.GetHitModifier["1"],7);Eq(r.api.GetSpellHitModifier["1"],0)
        assert(r.talentsRead);Eq(r.talents[1].rank,2);Eq(r.skills[1].modifier,5)
        Eq(r.auras[1].spellID,123456);Eq(r.auras[1].sourceUnit,nil)
        Eq(r.name,nil);Eq(r.guid,nil);Eq(r.realm,nil);Eq(Q.Util.JSON(Q.state.char),before)
        assert(not Q.Util.JSON(r):find("Player%-TEST"))
    end)
end)
Test("equipment report missing APIs cache failures and collapsed skills stay unknown",function()
    globals({GetInventoryItemID=function(_,slot) if slot==16 then return 123 end;if slot==17 then error("unavailable") end end,
        GetInventoryItemLink=false,C_Item={GetItemInfo=function() error("not ready") end,GetItemStats=function() return {BAD=math.huge} end},
        GetHitModifier=false,GetSpellHitModifier=function() error("unavailable") end,
        GetNumTalentTabs=false,GetNumSkillLines=function() return 1 end,
        GetSkillLineInfo=function() return "Оружие",true,true end,C_UnitAuras=false,UnitAura=false,
    },function()
        local r=Q.game:EquipmentReport()
        Eq(r.equipment[16].id,123);Eq(r.equipment[16].infoLoaded,false);Eq(r.equipment[16].linkLoaded,false)
        Eq(r.pendingItems,1);Eq(r.equipment[17].state,"unknown");Eq(r.api.GetHitModifier,nil)
        Eq(r.api.GetSpellHitModifier,nil);Eq(r.talentsRead,false);assert(r.skillsCollapsed)
        Eq(r.aurasRead,false);assert(#r.unavailable>0);Q.Util.JSON(r)
    end)
end)
Test("equipment report saves only on explicit command and combat preserves the previous report",function()
    local previous=Q.state.char.equipmentExportJSON
    local before=Q.Util.Copy(Q.state.char);before.equipmentExportJSON=nil
    globals({GetInventoryItemID=function() return nil end,GetInventoryItemLink=false},function()
        SlashCmdList.QUESTPILOT("gear")
        assert(type(Q.state.char.equipmentExportJSON)=="string")
        assert(Q.state.char.equipmentExportJSON:find('"format":"QuestPilotEquipment"',1,true))
        Eq(Q.UI.exportEdit.text,Q.state.char.equipmentExportJSON)
        local saved=Q.state.char.equipmentExportJSON
        globals({InCombatLockdown=function() return true end},function()
            local r,err=Q.game:ExportEquipment();Eq(r,nil);assert(err:find("боя",1,true))
            Eq(Q.state.char.equipmentExportJSON,saved)
        end)
        local after=Q.Util.Copy(Q.state.char);after.equipmentExportJSON=nil
        Eq(Q.Util.JSON(after),Q.Util.JSON(before))
    end)
    Q.state.char.equipmentExportJSON=previous
    Q.UI.exportFrame:Hide()
end)
Test("equipment report reads active Forever trait ranks without legacy talent globals",function()
    globals({GetNumTalentTabs=false,GetNumTalents=false,GetTalentInfo=false,C_ClassTalents=false,
        C_SpecializationInfo={GetActiveSpecGroup=function() return 2 end,GetCombatConfigIDForSpecGroup=function(group) Eq(group,2);return 42 end},
        C_Traits={GetConfigInfo=function(id) Eq(id,42);return {treeIDs={99}} end,
            GetTreeNodes=function() return {1,2} end,
            GetNodeInfo=function(_,id) return {ranksPurchased=id==1 and 2 or 0,activeRank=id==1 and 2 or 0,activeEntry={entryID=100+id}} end,
            GetEntryInfo=function(_,id) Eq(id,101);return {definitionID=201} end,
            GetDefinitionInfo=function(id) Eq(id,201);return {spellID=1234} end},
        C_Spell={GetSpellName=function(id) Eq(id,1234);return "Меткость" end,GetSpellDescription=function() return "+2%" end},
    },function()
        local r=Q.game:EquipmentReport();assert(r.talentsRead);Eq(r.talentSource,"traits");Eq(r.activeTalentGroup,2)
        Eq(#r.traitTalents,1);Eq(r.traitTalents[1].rank,2);Eq(r.traitTalents[1].spellID,1234)
        Eq(r.traitTalents[1].description,"+2%")
        C_Spell.GetSpellName=nil
        globals({GetSpellInfo=function() return "Меткость","Уровень 2",123456 end},function()
            local legacyName=Q.game:EquipmentReport();Eq(legacyName.traitTalents[1].name,"Меткость")
        end)
        C_Traits.GetEntryInfo=function() error("unavailable") end
        r=Q.game:EquipmentReport();Eq(r.talentsRead,false);Eq(r.traitTalents[1].rank,2)
    end)
end)
Test("equipment slash-command failure cannot break the chat Enter handler",function()
    local old=Q.game.ExportEquipment;local errors=Q.Util.Copy(Q.errors)
    Q.game.ExportEquipment=function() error("equipment API failed") end
    local ok=pcall(SlashCmdList.QUESTPILOT,"gear")
    Q.game.ExportEquipment=old
    assert(ok);assert(Q.errors[#Q.errors]:find("equipment API failed",1,true));Q.errors=errors
end)
Test("equipment report distinguishes unreadable skills and auras from successful empty lists",function()
    globals({GetNumSkillLines=function() return 1 end,GetSkillLineInfo=function() error("not ready") end,
        C_UnitAuras={GetAuraDataByIndex=function() error("not ready") end},UnitAura=false,
    },function()
        local r=Q.game:EquipmentReport();Eq(r.skillsRead,false);Eq(r.aurasRead,false)
        C_UnitAuras.GetAuraDataByIndex=function() return nil end
        GetNumSkillLines=function() return 0 end
        r=Q.game:EquipmentReport();Eq(r.skillsRead,true);Eq(r.aurasRead,true)
        C_UnitAuras.GetAuraDataByIndex=function() return {applications=1} end
        r=Q.game:EquipmentReport();Eq(r.aurasRead,false)
    end)
end)
