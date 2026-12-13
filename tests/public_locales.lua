local Q=QuestPilot
QuestPilotDB={characters={[UnitGUID("player")]={preferences={uiLocale=SAVED_UI}}}}
Q:Initialize()
for i=1,12000 do
    TEST_TIME=TEST_TIME+.016;Q:Tick(.016)
    if Q.plan and not Q.job and not Q.pending then break end
end
Eq(Q.Locale.Get(),EXPECTED_UI)
assert(Q.plan and #Q.errors==0,table.concat(Q.errors,"\n"))
Eq(#Q.FarmingData.cards,0);Eq(next(Q.FarmingEnglish),nil);Eq(next(Q.FarmingEnglishNPCs),nil)
local before=Q.Util.JSON(Q.state.char)
Q.snapshot.level=60;Q.snapshot.class="SHAMAN";Q.snapshot.faction="Horde"
for _,tab in ipairs({"route","class","dungeons","chains","professions","farming","bis"}) do Q.MenuUI:Open(tab) end
Q.FarmingUI:Open()
Eq(#Q.Farming.List(Q.snapshot,"",true),0)
assert(not Q.FarmingUI.go:IsShown() and not Q.FarmingUI.images:IsShown())
assert(not Q.Farming.Start(10001))
assert(Q.FarmingUI.empty:GetText():find(EXPECTED_UI=="enUS" and "not included" or "не входит",1,true))
Q.BiSUI:Open()
for i=1,3 do
    Q.BiSUI.tabs[i]:GetScript("OnClick")()
    for j=1,16 do Q.BiSUI.rows[j]:GetScript("OnClick")() end
end
Q.HyjalUI:Open(92859)
Eq(Q.Util.JSON(Q.state.char),before,"public browsing changed saved character")
if EXPECTED_UI=="enUS" then
    local function english(value)
        if type(value)=="string" then assert(not value:find("[\208\209]"),value:sub(1,150))
        elseif type(value)=="table" then
            for key,entry in pairs(value) do
                if key~="ru" and key~="ruRU" and key~="npcNames" then english(entry) end
            end
        end
    end
    for _,name in ipairs({"BiSData","HyjalData","BiSRewardData","DungeonBiSSources"}) do english(Q.Locale.Catalog(name)) end
end
local s={locale=GetLocale(),level=60,class="SHAMAN",faction="Horde",quests={},completed={},items={}}
local p=Q.Handbook.Progress(s,"gnomeregan_teleport",false)
local actor=Q.Handbook.NPC({guideID="gnomeregan_teleport",id=p.step.id,guideIndex=p.index,guideAction=p.action,guidePreview=true},Q.knowledge,s)
Eq(actor.name,GetLocale()=="ruRU" and "Ногг" or "Nogg")
Q.state.char.equipmentFilters={class="MAGE"}
Q.EquipmentUI:Open("craft")
local craft=Q.EquipmentUI
Eq(craft.categoryKey,"tailoring");assert(craft.entry and craft.entry.merchantCraft)
Eq(craft.heading:GetText(),EXPECTED_UI=="enUS" and "Merchant's Favor crafted equipment" or "Экипировка за торговые обязательства")
Eq(craft.recipeButton:IsShown(),true)
local seller=Q.Guide.ActionNPC(craft:Task(),Q.knowledge,Q.snapshot,{})
Eq(seller.id,248202);Eq(seller.name,GetLocale()=="ruRU" and "Джим'бек" or "Jim'bek")
craft:OpenShopping()
Eq(craft.shoppingFrame.status,"materials");Eq(craft.shoppingFrame.code:GetText(),"")
Eq(craft.shoppingFrame.copy:GetText(),EXPECTED_UI=="enUS" and "Select string" or "Выделить строку")
craft.shoppingFrame:Hide()
Q.MenuUI:Open("route")
assert(not Q.Automation.TargetMacro("NPC\n/cast Hearthstone"))
assert(Q:SetLanguage("en"));Eq(Q.Locale.Get(),"enUS")
assert(not Q:SetLanguage("unknown"));Eq(Q.Locale.Get(),"enUS")
assert(#Q.errors==0,table.concat(Q.errors,"\n"))
