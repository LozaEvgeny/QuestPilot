local _,Q=...
local C=Q.CraftingCatalog
local globals={"C_TradeSkillUI","MastercraftDB","InCombatLockdown","GetTradeSkillLine","GetNumTradeSkills",
    "GetTradeSkillInfo","GetTradeSkillItemLink","GetTradeSkillRecipeLink","GetTradeSkillNumMade",
    "GetTradeSkillNumReagents","GetTradeSkillReagentInfo","GetTradeSkillReagentItemLink","IsTradeSkillLinked",
    "C_Timer","Enum","GetCraftDisplaySkillLine","GetNumCrafts","GetCraftInfo","GetCraftNumReagents",
    "GetCraftReagentInfo","GetCraftReagentItemLink"}
local function Isolated(fn)
    assert(C,"CraftingCatalog must be loaded")
    local saved={};for _,key in ipairs(globals) do saved[key]=_G[key];_G[key]=nil end
    local state,frame,open,pending,classic,changed=Q.state,C.frame,C.open,C.pending,C.classicCraft,C.OnChanged
    Q.state={char={},key="Player-TEST-1"};C.frame=nil;C.open=false;C.pending=false;C.classicCraft=false;C.OnChanged=nil
    local ok,err=pcall(fn)
    for _,key in ipairs(globals) do _G[key]=saved[key] end
    Q.state=state;C.frame=frame;C.open=open;C.pending=pending;C.classicCraft=classic;C.OnChanged=changed
    assert(ok,err)
end
local function Modern()
    C_TradeSkillUI={
        GetBaseProfessionInfo=function() return {professionID=164,professionName="Кузнечное дело"} end,
        GetAllRecipeIDs=function() return {1001,1002} end,
        GetRecipeInfo=function(id) return {name=id==1001 and "Test Axe" or "Test Hammer",learned=id==1001} end,
        GetRecipeSchematic=function(id) return {outputItemID=id+10000,quantityMin=2,reagentSlotSchematics={
            {reagentType=0,quantityRequired=3,reagents={{itemID=2001}}},
            {reagentType=1,quantityRequired=1,reagents={{itemID=2999}}}}} end,
        GetRecipeSourceText=function() return "|cffffffffTrainer|r |Hspell:123|hSmith|h" end,
        GetProfessionInfoByRecipeID=function() return {professionID=164} end,
    }
end
Test("crafting catalog has honest empty coverage and does not fabricate a full database",function() Isolated(function()
    local categories,status=C.Categories();Eq(#categories,9);assert(status:find("локальные наблюдения",1,true))
    for _,category in ipairs(categories) do Eq(category.count,0);assert(category.subtitle:find("Открой окно",1,true)) end
    Eq(Q.state.char.catalogRecipes,nil)
    local rows,why=C.Items("unknown");Eq(#rows,0);assert(#why>0)
end) end)
Test("crafting modern scan retains unlearned recipes and exact outputs without optional reagents",function() Isolated(function()
    Modern();local ok,count,key=C.Scan();Eq(ok,true);Eq(count,2);Eq(key,"blacksmithing")
    local rows,coverage=C.Items(key);Eq(#rows,2);Eq(rows[1].spellID,1001);Eq(rows[1].id,11001)
    Eq(rows[1].learned,true);Eq(rows[2].learned,false);Eq(rows[1].outputCount,2)
    Eq(#rows[1].reagents,1);Eq(rows[1].reagents[1].id,2001);Eq(rows[1].reagents[1].count,3)
    Eq(rows[1].source,"Trainer Smith");Eq(rows[1].npc,nil);assert(coverage:find("неизученные",1,true))
    C_TradeSkillUI=nil;Eq(#C.Items(key),2)
    local before=Q.Util.JSON(Q.state.char);C.Items(key);C.Categories();Eq(Q.Util.JSON(Q.state.char),before)
end) end)
Test("crafting scan refuses linked combat stale-profession and failed API data without losing saved recipes",function() Isolated(function()
    Modern();assert(C.Scan());local before=Q.Util.JSON(Q.state.char)
    C_TradeSkillUI.IsTradeSkillLinked=function() return true end
    local ok,why=C.Scan();Eq(ok,false);Eq(why,"linked");Eq(Q.Util.JSON(Q.state.char),before)
    C_TradeSkillUI.IsTradeSkillLinked=nil;InCombatLockdown=function() return true end
    ok,why=C.Scan();Eq(ok,false);Eq(why,"combat");Eq(Q.Util.JSON(Q.state.char),before)
    InCombatLockdown=nil;C_TradeSkillUI.GetProfessionInfoByRecipeID=function() return {professionID=171} end
    ok,why=C.Scan();Eq(ok,false);Eq(why,"changing_profession");Eq(Q.Util.JSON(Q.state.char),before)
    C_TradeSkillUI.GetProfessionInfoByRecipeID=nil;C_TradeSkillUI.GetRecipeInfo=function() error("unavailable") end
    Eq(C.Scan(),false);Eq(Q.Util.JSON(Q.state.char),before)
    C_TradeSkillUI.GetAllRecipeIDs=function() return {} end
    Eq(C.Scan(),false);Eq(Q.Util.JSON(Q.state.char),before)
end) end)
Test("crafting observed adapter is bounded read only and keeps other characters learning state unknown",function() Isolated(function()
    MastercraftDB={recipes={
        ["Player-TEST-1"]={Alchemy={list={{id=8001,name="Observed Potion",output=9001,learned=false,outputQty=1,reagents={{itemID=7001,qty=2}}}}}},
        other={Alchemy={list={{id=8002,name="Other Potion",output=9002,learned=true,reagents={}}}}},
    },own={loc="ruRU",rc={
        [8003]={n="Pure Observation",sk=171,mk={9003,3,3},rg={{7002,4}}},
        [8004]={n=string.rep("x",201),sk=171,mk={9004},rg={}},
        [8005]={n="Invalid Fields",sk=171,mk={-1,0},rg={{-2,1},{7003,-4}}},
    },tr={
        [123]={n="Учитель",s="Horde",sv={{8001,75,10,100}}},
        [124]={n="Enemy",s="Alliance",sv={{8002,75,10,100}}},
        [125]={n="Нейтральный учитель",s="Neutral",sv={{8003,100,15,200}}},
        bad={n="Unverified",sv={{8003,75}}},
    }}}
    local before=Q.Util.JSON(MastercraftDB);local rows=C.Items("alchemy");Eq(#rows,4)
    local found={};for _,r in ipairs(rows) do found[r.spellID]=r end
    Eq(found[8001].learned,false);Eq(found[8002].learned,nil);Eq(found[8003].learned,nil)
    Eq(found[8001].npc.id,123);Eq(found[8001].npc.npcNames.ruRU,"Учитель");Eq(found[8001].skill,75)
    Eq(found[8002].npc,nil);Eq(found[8003].npc.id,125);Eq(found[8003].outputCount,3)
    Eq(found[8003].reagents[1].id,7002);Eq(found[8003].reagents[1].count,4)
    Eq(found[8005].id,nil);Eq(#found[8005].reagents,0);Eq(found[8004],nil)
    Eq(Q.Util.JSON(MastercraftDB),before);Eq(Q.state.char.catalogRecipes,nil)
end) end)
Test("crafting partial modern responses never replace previously complete recipe facts",function() Isolated(function()
    Modern();assert(C.Scan());local before=Q.Util.JSON(Q.state.char)
    local info=C_TradeSkillUI.GetRecipeInfo;local schematic=C_TradeSkillUI.GetRecipeSchematic
    C_TradeSkillUI.GetRecipeInfo=function(id) if id==1001 then return info(id) end end
    local ok,why=C.Scan();Eq(ok,false);Eq(why,"incomplete_recipes");Eq(Q.Util.JSON(Q.state.char),before)
    C_TradeSkillUI.GetRecipeInfo=info
    C_TradeSkillUI.GetRecipeSchematic=function(id) if id==1002 then return schematic(id) end end
    ok,why=C.Scan();Eq(ok,false);Eq(why,"incomplete_schematic");Eq(Q.Util.JSON(Q.state.char),before)
    C_TradeSkillUI.GetRecipeSchematic=function() error("not ready") end
    Eq(C.Scan(),false);Eq(Q.Util.JSON(Q.state.char),before)
    C_TradeSkillUI.GetRecipeSchematic=function() return {outputItemID=11001} end
    Eq(C.Scan(),false);Eq(Q.Util.JSON(Q.state.char),before)
    C_TradeSkillUI.GetRecipeSchematic=schematic
    assert(C.Scan());Eq(#C.Items("blacksmithing"),2)
end) end)
Test("crafting absent schematic API preserves exact prior materials while allowing metadata only clients",function() Isolated(function()
    Modern();assert(C.Scan());C_TradeSkillUI.GetRecipeSchematic=nil
    C_TradeSkillUI.GetRecipeInfo=function(id) return {name=id==1001 and "Test Axe" or "Test Hammer",learned=true} end
    assert(C.Scan());local rows=C.Items("blacksmithing")
    Eq(rows[1].id,11001);Eq(rows[1].outputCount,2);Eq(rows[1].reagents[1].id,2001);Eq(rows[1].reagentData,true)
    Eq(rows[2].learned,true)
    Q.state.char.catalogRecipes=nil;assert(C.Scan());rows=C.Items("blacksmithing")
    Eq(#rows,2);Eq(rows[1].id,nil);Eq(rows[1].reagentData,false);Eq(#rows[1].reagents,0)
end) end)
Test("crafting native records take priority and never reinterpret an output item as a recipe spell",function() Isolated(function()
    Modern();assert(C.Scan())
    MastercraftDB={own={rc={[1001]={n="Wrong cached name",sk=164,mk={55,1},rg={{66,7}}}}}}
    local rows=C.Items("blacksmithing");Eq(#rows,2);Eq(rows[1].id,11001);Eq(rows[1].name,"Test Axe")
    Q.state.char.catalogRecipes.professions.tailoring={rows={{kind="recipe",id=999,name="Nameless spell",reagents={}}}}
    local classic=C.Items("tailoring");Eq(#classic,1);Eq(classic[1].id,999);Eq(classic[1].spellID,nil)
end) end)
Test("crafting classic scan skips headers preserves materials and labels its limited scope",function() Isolated(function()
    GetTradeSkillLine=function() return "Tailoring" end
    GetNumTradeSkills=function() return 2 end
    GetTradeSkillInfo=function(i) return i==1 and "Header" or "Simple Robe",i==1 and "header" or "optimal" end
    GetTradeSkillItemLink=function() return "|Hitem:5001|h[Robe]|h" end
    GetTradeSkillRecipeLink=function() return "|Henchant:6001|h[Robe]|h" end
    GetTradeSkillNumMade=function() return 1 end
    GetTradeSkillNumReagents=function() return 1 end
    GetTradeSkillReagentInfo=function() return "Cloth",nil,4 end
    GetTradeSkillReagentItemLink=function() return "item:7001" end
    Eq(C.Scan(),true);local rows,coverage=C.Items("tailoring");Eq(#rows,1);Eq(rows[1].id,5001);Eq(rows[1].spellID,6001)
    Eq(rows[1].reagents[1].count,4);Eq(rows[1].learned,true);assert(coverage:find("неполное",1,true))
end) end)
Test("crafting event collector waits for ready data and cancels after profession closes",function() Isolated(function()
    Modern();local scheduled={};C_Timer={After=function(_,fn) scheduled[#scheduled+1]=fn end}
    C.Initialize();local frame=C.frame;C.Initialize();Eq(C.frame,frame)
    local event=frame:GetScript("OnEvent")
    event(frame,"TRADE_SKILL_SHOW");event(frame,"TRADE_SKILL_LIST_UPDATE");Eq(#scheduled,1)
    event(frame,"TRADE_SKILL_CLOSE");scheduled[1]();Eq(Q.state.char.catalogRecipes,nil)
    event(frame,"TRADE_SKILL_SHOW");Eq(#scheduled,2);scheduled[2]();Eq(#C.Items("blacksmithing"),2)
end) end)
