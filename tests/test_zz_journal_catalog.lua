local _, Q = ...
local C = Q.JournalCatalog

local function fixture(fn)
    local oldProvider, oldItem, oldCItem = ForeverDungeonJournal_NS, GetItemInfo, C_Item
    local oldFaction, oldLocale = UnitFactionGroup, Q.Locale.Get
    local context = { locale = "ruRU" }
    local p = {
        RAIDS = { { key = "TEST", page = "Test raid", size = 10 } },
        DB = { ["Test raid"] = { bosses = {
            { name = "Test boss", npcID = 800001, lootNote = "TEST_TBD", loot = {
                { 800101, "Provider item", "Hands", 4 }, { 0, "Unconfirmed item", "Head", 4 },
            } },
            { name = "Empty boss", npcID = 800002, loot = {} },
            { name = "Recipes", recipeTab = true, loot = { {800102,"Duplicate recipe","Recipe",3} } },
        } } },
        ContentLocales = { ruRU = { dungeons = { ["Test raid"] = { name = "Тестовый рейд" } },
            bosses = { ["Test boss"] = "Тестовый босс" }, places = { ["Test vendor — Town"] = "Торговец — Город" } } },
        Locales = { ruRU = { TEST_TBD = "Список уточняется", PVP_HONOR_TITLE = "Честь и звания" } },
        PVP_REWARDS = { TEST_BG = {
            Horde = { faction = 801001, factionName = "Test faction", vendor = {
                display = 800901, targetName = "Test vendor", label = "Test vendor — Town", mapID = 9999, x = .5, y = .2,
            }, [5] = { { "Tiered item", 3, 800201, 20, 800202, 40 } },
                questRewards = { { "Choice item", 4, 800203, 60, choice = true } } },
            Alliance = { faction = 801002, factionName = "Other faction", [6] = { { "Other item", 3, 800204, 30 } } },
        } },
        PVP_ITEM_NAMES = { [800301] = "Honor item", [800302] = "Epic item", [800303] = "Upgrade seal", [800304] = "Test mark" },
        PVP_HONOR = { vendors = {}, sets = { Horde = { SHAMAN = {
            { "Test set", { 1, 800301, 800302 } },
        } } }, slotCost = { [1] = { 100, 800304, 3 } }, seals = { [1] = { 800303, 13, 50 } },
            ranks = { Horde = { [2] = { { 800305, 25, 800304, 1 } } } }, weapons = { Horde = { { 800306, 500, 800304, 10 } } } },
        PvPBattlegroundName = function() return "Тестовое поле боя" end,
        PvPBattlegroundInfo = function() return "Test battleground", 123456 end,
    }
    local rewards = { faction = 801003, factionName = "Neutral faction", vendor = {
        npc = 800401, display = 800902, targetName = "Known vendor", npcNames = { ruRU = "Проверенный торговец" },
        mapID = 9999, x = .25, y = .75, label = "Known vendor",
    }, [8] = { { "Faction reward", 4, 800402, 0 } } }
    p.FACTION_PAGES = { TEST_REP = { Horde = rewards, Alliance = rewards, source = "Test raid" } }
    ForeverDungeonJournal_NS, C_Item = p, nil
    GetItemInfo = function(id) if id == 800101 then return "Предмет из клиента", nil, 4, 60, 55 end end
    UnitFactionGroup = function() return "Horde" end
    Q.Locale.Get = function() return context.locale end
    local ok, err = pcall(fn, p, context)
    ForeverDungeonJournal_NS, GetItemInfo, C_Item = oldProvider, oldItem, oldCItem
    UnitFactionGroup, Q.Locale.Get = oldFaction, oldLocale
    assert(ok, err)
end

Test("journal private reward tables open through explicit allowlisted page action only", function()
    fixture(function(p)
        local opened=0;p.OpenRealsPage=function() opened=opened+1 end
        local categories=C.Categories("rewards");Eq(categories[1].key,"REALS");Eq(categories[1].external,true);Eq(opened,0)
        C.Items("rewards","REALS");Eq(opened,0)
        Eq(C.OpenCategory("REALS"),true);Eq(opened,1)
        Eq(C.OpenCategory("OpenRealsPage"),false);Eq(opened,1)
        p.OpenRealsPage=function() error("unavailable") end
        Eq(C.OpenCategory("REALS"),false)
    end)
end)

Test("journal catalog reports missing providers and unsupported categories honestly", function()
    fixture(function()
        ForeverDungeonJournal_NS = nil
        local rows, status = C.Categories("raids"); Eq(#rows, 0); Eq(status, "missing_provider")
        rows, status = C.Items("pvp", "HONOR"); Eq(#rows, 0); Eq(status, "missing_provider")
        rows, status = C.Categories("other"); Eq(status, "invalid_kind")
        ForeverDungeonJournal_NS = {}
        rows, status = C.Categories("rewards"); Eq(#rows, 0); Eq(status, "empty")
        rows, status = C.Items("raids", "nope"); Eq(#rows, 0); Eq(status, "unknown_category")
    end)
end)

Test("journal raid groups retain unknown loot and empty bosses without inventing item or NPC IDs", function()
    fixture(function(p, c)
        local categories, status = C.Categories("raids")
        Eq(status, "ready"); Eq(#categories, 1); Eq(categories[1].title, "Тестовый рейд")
        Eq(categories[1].subtitle, "10 игроков")
        local rows = C.Items("raids", "TEST")
        Eq(#rows, 4); Eq(rows[1].kind, "boss"); Eq(rows[1].name, "Тестовый босс")
        Eq(rows[1].npc.id, 800001); Eq(rows[1].npc.npcNames.ruRU, "Тестовый босс")
        Eq(rows[2].id, 800101); Eq(rows[2].name, "Предмет из клиента"); Eq(rows[2].group, "Тестовый босс")
        Eq(rows[2].requiredLevel, 55); Eq(rows[2].level, 55)
        Eq(rows[3].kind, "unknown"); Eq(rows[3].itemID, nil); Eq(rows[4].npc.id, 800002)
        assert(rows[2].requirements:find("Список уточняется", 1, true))
        rows[1].npc.npcNames.ruRU = "Changed"; rows[2].name = "Changed"
        local again = C.Items("raids", "TEST")
        Eq(again[1].npc.npcNames.ruRU, "Тестовый босс"); Eq(p.DB["Test raid"].bosses[1].loot[1][2], "Provider item")
        c.locale = "enUS"
        categories = C.Categories("raids"); Eq(categories[1].title, "Test raid")
        rows = C.Items("raids", "TEST"); Eq(rows[1].name, "Test boss")
        categories = C.Categories("pvp"); Eq(categories[1].title, "Test battleground")
    end)
end)

Test("journal PvP catalogs expose both factions level variants and rank costs", function()
    fixture(function()
        local categories = C.Categories("pvp"); Eq(#categories, 2); Eq(categories[1].art, 123456)
        local rows = C.Items("pvp", "TEST_BG")
        Eq(#rows, 4); Eq(rows[1].itemID, 800201); Eq(rows[2].itemID, 800202)
        Eq(rows[1].requiredLevel, 20); Eq(rows[2].level, 40)
        Eq(rows[1].faction, "Horde"); Eq(rows[4].faction, "Alliance")
        assert(rows[1].requirements:find("Дружелюбие", 1, true)); assert(rows[2].requirements:find("40", 1, true))
        assert(rows[3].requirements:find("на выбор", 1, true))
        assert(rows[3].source:find("Награда за задание", 1, true)); Eq(rows[3].npc, nil)
        Eq(rows[1].npc, nil) -- A display ID and a vendor name are not a creature ID.
        assert(rows[1].source:find("Торговец — Город", 1, true))
        rows = C.Items("pvp", "HONOR"); Eq(#rows, 6)
        Eq(rows[1].class, "SHAMAN"); Eq(rows[1].itemID, 800301)
        Eq(rows[1].requiredLevel, 55); Eq(rows[2].requiredLevel, 60)
        assert(rows[1].requirements:find("100 чести", 1, true)); assert(rows[1].requirements:find("3 × Test mark", 1, true))
        Eq(rows[2].itemID, 800302); assert(rows[2].requirements:find("Звание 13", 1, true))
        assert(rows[2].requirements:find("Upgrade seal", 1, true)); assert(rows[2].requirements:find("Honor item", 1, true))
        Eq(rows[#rows - 1].itemID, 800306); assert(rows[#rows - 1].requirements:find("Звание 14", 1, true))
    end)
end)

Test("journal faction rewards deduplicate neutral pages and copy verified vendor identity", function()
    fixture(function(p)
        local categories = C.Categories("rewards"); Eq(#categories, 1)
        local rows = C.Items("rewards", "TEST_REP"); Eq(#rows, 1); Eq(rows[1].faction, nil)
        Eq(rows[1].npc.id, 800401); Eq(rows[1].npc.displayID, 800902); Eq(rows[1].npc.location.x, .25)
        Eq(rows[1].npc.npcNames.ruRU, "Проверенный торговец")
        rows[1].npc.location.x = .99
        Eq(p.FACTION_PAGES.TEST_REP.Horde.vendor.x, .25)
        p.FACTION_PAGES.TEST_REP.Horde.vendor.x = 42
        rows = C.Items("rewards", "TEST_REP"); Eq(rows[1].npc.location, nil)
    end)
end)

Test("journal adapter bounds malformed provider input and never calls provider UI", function()
    fixture(function(p)
        local calls = 0
        p.OpenRaid = function() calls = calls + 1; error("must not open UI") end
        p.PvPBattlegroundName = function() error("broken optional reader") end
        p.PvPBattlegroundInfo = function() return "Safe fallback", "../../bad" end
        local categories = C.Categories("pvp"); Eq(categories[1].title, "Safe fallback"); Eq(categories[1].art, nil)
        p.DB["Test raid"].bosses[1].loot = { false, {}, { -5, "Unknown |Hitem:1|h", "", 900 }, { 0/0 }, { 800105, {}, nil, 4 } }
        local rows = C.Items("raids", "TEST")
        Eq(#rows, 4); Eq(rows[2].id, nil); Eq(rows[2].quality, nil)
        assert(rows[2].name:find("||H", 1, true)); Eq(rows[3].itemID, 800105)
        local bad = setmetatable({}, { __index = function() error("unexpected table accessor") end })
        p.RAIDS = { bad }; rows = C.Categories("raids"); Eq(#rows, 0)
        local huge = {}; for i = 1, 3000 do huge["BG" .. i] = {} end
        p.PVP_REWARDS = huge; rows = C.Categories("pvp"); assert(#rows <= 64)
        local loot = {}; for i = 1, 512 do loot[i] = { 800101, "Repeated item", "Hands", 4 } end
        local bosses = {}; for i = 1, 10 do bosses[i] = { name = "Large boss", loot = loot } end
        p.RAIDS = { { key = "TEST", page = "Test raid" } }; p.DB["Test raid"].bosses = bosses
        rows = C.Items("raids", "TEST"); Eq(#rows, 2048)
        Eq(calls, 0)
    end)
end)
