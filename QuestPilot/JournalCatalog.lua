local _, Q = ...
-- Optional, read-only view of the installed journal. No third-party data is bundled.
Q.JournalCatalog = {}
local Catalog = Q.JournalCatalog
local MAX_CATEGORIES, MAX_ROWS = 64, 2048
local ICONS = {
    raids = "Interface\\Icons\\Achievement_Boss_Onyxia",
    pvp = "Interface\\Icons\\Ability_DualWield",
    rewards = "Interface\\Icons\\INV_Misc_Coin_01",
}
local pages = { REALS = "OpenRealsPage", TIER = "OpenTierPage" }
local function value(t, key)
    if type(t) == "table" then return rawget(t, key) end
end
local function number(v, min, max)
    if type(v) ~= "number" or v ~= v or v < min or v > max then return nil end
    return v
end
local function integer(v, min, max)
    return number(v, min or 1, max or 1000000000) and v == math.floor(v) and v or nil
end
local function text(v)
    if type(v) ~= "string" or #v == 0 or #v > 2048 then return nil end
    return v:gsub("[%z\1-\31\127]", " "):gsub("|", "||")
end
local function locale() return Q.Locale and Q.Locale.Get() or "enUS" end
local function tr(ru, en) return locale() == "ruRU" and ru or en end
local function provider()
    local p = rawget(_G, "ForeverDungeonJournal_NS")
    return type(p) == "table" and p or nil
end
local function invoke(p, name, ...)
    local fn = value(p, name)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end
local function content(p, lang) return value(value(p, "ContentLocales"), lang or locale()) end
local function localized(p, section, key, fallback)
    return text(value(value(content(p), section), key)) or text(fallback) or ""
end
local function label(p, key, ru, en)
    return text(value(value(value(p, "Locales"), locale()), key)) or tr(ru, en)
end
local function keys(t)
    local out, key = {}, nil
    if type(t) ~= "table" then return out end
    for _ = 1, MAX_CATEGORIES do
        key = next(t, key)
        if key == nil then break end
        if type(key) == "string" and #key > 0 and #key <= 100 and not key:find("[%z\1-\31\127|]") then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end
local function art(v)
    if integer(v) then return v end
    if type(v) == "string" and #v <= 240 and v:match("^Interface[\\/][%w_\\/%. %-]+$") and not v:find("..", 1, true) then return v end
end
local function itemName(p, id, fallback)
    if id then
        local fn = value(_G.C_Item, "GetItemInfo") or _G.GetItemInfo
        if type(fn) == "function" then
            local ok, name, _, _, _, required = pcall(fn, id)
            if ok and text(name) then return text(name), integer(required, 0, 1000) end
        end
    end
    return text(fallback) or text(value(value(p, "PVP_ITEM_NAMES"), id)) or (tr("Предмет #", "Item #") .. tostring(id or "?"))
end
local function location(t)
    local map, x, y = integer(value(t, "mapID")), number(value(t, "x"), 0, 1), number(value(t, "y"), 0, 1)
    if map and x and y then return { mapID = map, x = x, y = y, label = text(value(t, "label")) } end
end
local function npc(p, t, boss)
    -- Display IDs, map coordinates and names alone never establish an NPC identity.
    local id = integer(value(t, "npcID")) or integer(value(t, "npc"))
    if not id then return nil end
    local english = value(t, boss and "name" or "targetName")
    local names = {}
    for _, lang in ipairs({ "enUS", "ruRU" }) do
        local explicit = text(value(value(t, "npcNames"), lang))
        local translated = text(value(value(content(p, lang), "bosses"), english))
        names[lang] = explicit or translated or (lang == "enUS" and text(english) or nil)
    end
    return { id = id, name = names[locale()] or text(english), npcNames = names,
        displayID = integer(value(t, "displayID")) or integer(value(t, "display")),
        location = location(t) }
end
local function append(out, row)
    if #out >= MAX_ROWS then return false end
    row.key = tostring(#out + 1) .. ":" .. tostring(row.itemID or row.kind)
    row.requirements, row.source = row.requirements or "", row.source or ""
    out[#out + 1] = row
    return true
end
local function item(out, p, id, fallback, quality, group, source, requirements, side, actor, class, requiredLevel)
    id = integer(id)
    if not id and not text(fallback) then return end
    local name, clientLevel = itemName(p, id, fallback)
    local level = integer(requiredLevel, 0, 1000) or clientLevel
    append(out, { id = id, itemID = id, name = name, quality = integer(quality, 0, 8),
        kind = id and "item" or "unknown", group = group, source = source, requirements = requirements,
        faction = side, npc = actor, class = class, level = level, requiredLevel = level })
end
local function sides()
    local ok, side = pcall(function() return UnitFactionGroup and UnitFactionGroup("player") end)
    return ok and side == "Alliance" and { "Alliance", "Horde" } or { "Horde", "Alliance" }
end
local function sideName(side) return side == "Alliance" and tr("Альянс", "Alliance") or tr("Орда", "Horde") end
local function factionName(p, side)
    local id, fallback = value(side, "faction"), value(side, "factionName")
    return text(value(value(value(p, "PVP_FACTION_NAMES"), id), locale()))
        or (locale() ~= "enUS" and text(invoke(p, "LocalizeReputationName", fallback)))
        or localized(p, "places", fallback, fallback)
end
local function standing(rank)
    local ru = { [5] = "Дружелюбие", [6] = "Уважение", [7] = "Почтение", [8] = "Превознесение" }
    local en = { [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
    return tr(ru[rank], en[rank]) or tostring(rank)
end
local function rankText(rank) return tr("Звание ", "Rank ") .. tostring(rank) end
local function levelText(level) return integer(level) and (tr("Уровень ", "Level ") .. tostring(level)) or "" end
local function join(a, b) return a ~= "" and b ~= "" and (a .. " · " .. b) or a .. b end
local function raidList(p)
    local out, seen = {}, {}
    for i = 1, MAX_CATEGORIES do
        local raid = value(value(p, "RAIDS"), i)
        if raid == nil then break end
        local key, page = value(raid, "key"), value(raid, "page")
        if text(key) and #key <= 100 and text(page) and not seen[key] and type(value(value(p, "DB"), page)) == "table" then
            seen[key] = true
            out[#out + 1] = { key = key, page = page, raid = raid }
        end
    end
    return out
end

function Catalog.Categories(kind)
    if not ICONS[kind] then return {}, "invalid_kind" end
    local p = provider()
    if not p then return {}, "missing_provider" end
    local out = {}
    if kind == "raids" then
        for _, entry in ipairs(raidList(p)) do
            local page = value(value(p, "DB"), entry.page)
            local translated = value(value(content(p), "dungeons"), entry.page)
            local size = integer(value(entry.raid, "size"), 1, 100)
            out[#out + 1] = { key = entry.key, title = text(value(translated, "name")) or text(entry.page),
                subtitle = size and (tostring(size) .. tr(" игроков", " players")) or tr("Рейд", "Raid"),
                description = text(value(translated, "description")) or text(value(page, "description"))
                    or tr("Данные DungeonJournal; полный список добычи ещё уточняется.", "DungeonJournal data; the full loot list is still being confirmed."),
                icon = ICONS.raids, art = art(value(entry.raid, "art")) }
        end
    elseif kind == "pvp" then
        for _, key in ipairs(keys(value(p, "PVP_REWARDS"))) do
            local english, picture = invoke(p, "PvPBattlegroundInfo", key)
            local title = invoke(p, "PvPBattlegroundName", key)
            if locale() == "enUS" and text(english) then title = english end
            out[#out + 1] = { key = key, title = text(title) or text(english) or key,
                subtitle = tr("Поля боя · репутация и награды", "Battlegrounds · reputation and rewards"),
                description = tr("Награды обеих фракций и варианты по уровню.", "Both factions' rewards and level variants."),
                icon = ICONS.pvp, art = art(picture) }
        end
        if type(value(p, "PVP_HONOR")) == "table" and #out < MAX_CATEGORIES then
            out[#out + 1] = { key = "HONOR", title = label(p, "PVP_HONOR_TITLE", "Честь и звания", "Honor and ranks"),
                subtitle = tr("Комплекты · оружие · звания", "Sets · weapons · ranks"),
                description = tr("Требования, честь и знаки для предметов из базы DungeonJournal.", "Requirements, honor and marks from DungeonJournal."), icon = ICONS.pvp }
        end
    else
        for _, key in ipairs({ "REALS", "TIER" }) do
            if type(value(p, pages[key])) == "function" then
                out[#out + 1] = { key = key, external = true, icon = ICONS.rewards,
                    title = key == "REALS" and tr("Награды за реалы", "Undermine real rewards") or tr("Комплекты и улучшения", "Sets and upgrades"),
                    subtitle = tr("Открыть в Dungeon Journal", "Open in Dungeon Journal"),
                    description = tr("Нажми кнопку внизу справа: откроется готовый раздел Dungeon Journal с предметами и условиями покупки. Этот список доступен в самом журнале.",
                        "Click the button at the bottom right to open Dungeon Journal's items and purchase requirements. This list is available within the journal itself.") }
            end
        end
        for _, key in ipairs(keys(value(p, "FACTION_PAGES"))) do
            local page = value(value(p, "FACTION_PAGES"), key)
            local side = value(page, sides()[1]) or value(page, sides()[2])
            if type(side) == "table" then
                out[#out + 1] = { key = key, title = factionName(p, side), icon = ICONS.rewards,
                    subtitle = tr("Репутация · торговец", "Reputation · vendor"),
                    description = localized(p, "places", value(page, "source"), value(page, "source")) }
            end
        end
    end
    return out, #out > 0 and "ready" or "empty"
end

-- Called only by an explicit UI click; never probe pages during enumeration.
function Catalog.OpenCategory(key)
    local p = provider()
    local fn = p and pages[key] and value(p, pages[key])
    if type(fn) ~= "function" then return false end
    return pcall(fn)
end

local function raidItems(p, key, out)
    for _, entry in ipairs(raidList(p)) do
        if entry.key == key then
            local page = value(value(p, "DB"), entry.page)
            for i = 1, 128 do
                local boss = value(value(page, "bosses"), i)
                if boss == nil or #out >= MAX_ROWS then break end
                if type(boss) == "table" and not value(boss, "recipeTab") then
                    local english = value(boss, "name")
                    local name = localized(p, "bosses", english, english)
                    local noteKey = value(boss, "lootNote")
                    local note = noteKey and label(p, noteKey, "Добыча уточняется", "Loot is being confirmed") or ""
                    local actor = not value(boss, "trash") and npc(p, boss, true) or nil
                    append(out, { kind = "boss", name = name, group = name, source = entry.page, requirements = note, npc = actor })
                    for j = 1, 512 do
                        local loot = value(value(boss, "loot"), j)
                        if loot == nil or #out >= MAX_ROWS then break end
                        if type(loot) == "table" then
                            item(out, p, value(loot, 1), value(loot, 2), value(loot, 4), name, name,
                                join(text(value(loot, 3)) or "", note), nil, not value(boss, "trash") and npc(p, boss, true) or nil)
                        end
                    end
                end
            end
            return true
        end
    end
end
local function reputationItems(p, page, out)
    local previous
    for _, sideKey in ipairs(sides()) do
        local side = value(page, sideKey)
        -- Neutral faction pages share the same source table for both player factions.
        if type(side) == "table" and side ~= previous then
            local neutral = value(page, "Alliance") == value(page, "Horde")
            local faction
            if not neutral then faction = sideKey end
            local factionText = factionName(p, side)
            local vendor = value(side, "vendor")
            local source = join(factionText, localized(p, "places", value(vendor, "label"), value(vendor, "label")))
            for section = 5, 11 do
                local listKey = section <= 8 and section or ({ [9] = "questRewards", [10] = "mounts", [11] = "supplies" })[section]
                local title = section <= 8 and standing(section) or ({ [9] = tr("Награды за задания", "Quest rewards"),
                    [10] = tr("Средства передвижения", "Mounts"), [11] = tr("Припасы", "Supplies") })[section]
                for i = 1, 256 do
                    local reward = value(value(side, listKey), i)
                    if reward == nil or #out >= MAX_ROWS then break end
                    if type(reward) == "table" then
                        for j = 3, 65, 2 do
                            local id = value(reward, j)
                            if id == nil or #out >= MAX_ROWS then break end
                            if integer(id) then
                                local requirements = levelText(value(reward, j + 1))
                                if section <= 8 then requirements = join(factionText .. ": " .. title, requirements) end
                                if value(reward, "quest") then requirements = join(requirements, tr("Награда за задание", "Quest reward")) end
                                if value(reward, "choice") then requirements = join(requirements, tr("Одна награда на выбор", "Choose one reward")) end
                                local rewardSource, actor = source, npc(p, vendor)
                                if section == 9 or value(reward, "quest") or value(reward, "choice") then
                                    rewardSource, actor = join(factionText, tr("Награда за задание", "Quest reward")), nil
                                end
                                item(out, p, id, value(reward, 1), value(reward, 2),
                                    join(faction and sideName(faction) or "", title), rewardSource, requirements, faction, actor, nil, value(reward, j + 1))
                            end
                        end
                    end
                end
            end
            previous = side
        end
    end
end
local function cost(p, honor, mark, quantity)
    local result = integer(honor, 0) and (tostring(honor) .. tr(" чести", " honor")) or ""
    if integer(mark) and integer(quantity) then result = join(result, tostring(quantity) .. " × " .. itemName(p, mark)) end
    return result
end
local function honorItems(p, out)
    local h = value(p, "PVP_HONOR")
    for _, side in ipairs(sides()) do
        local vendor = value(value(h, "vendors"), side)
        local source = join(sideName(side), localized(p, "places", value(vendor, "label"), value(vendor, "label")))
        local sets = value(value(h, "sets"), side)
        for _, class in ipairs(keys(sets)) do
            for i = 1, 16 do
                local set = value(value(sets, class), i)
                if set == nil or #out >= MAX_ROWS then break end
                local className = text(value(_G.LOCALIZED_CLASS_NAMES_MALE, class)) or class
                local group = join(sideName(side) .. " · " .. className, text(value(set, 1)) or "")
                for j = 2, 20 do
                    local piece = value(set, j)
                    if piece == nil then break end
                    local slot = integer(value(piece, 1), 1, 20)
                    local price, seal = value(value(h, "slotCost"), slot), value(value(h, "seals"), slot)
                    local rare, epic = integer(value(piece, 2)), integer(value(piece, 3))
                    if rare then item(out, p, rare, nil, 3, group, source,
                        join(levelText(55), cost(p, value(price, 1), value(price, 2), value(price, 3))), side, npc(p, vendor), class, 55) end
                    if epic then
                        local requirement = levelText(60)
                        local sealID, rank = integer(value(seal, 1)), integer(value(seal, 2), 1, 14)
                        if rank then requirement = join(requirement, rankText(rank)) end
                        if sealID then requirement = join(requirement, itemName(p, sealID)) end
                        if rare then requirement = join(requirement, itemName(p, rare)) end
                        requirement = join(requirement, cost(p, value(seal, 3)))
                        item(out, p, epic, nil, 4, group, source, requirement, side, npc(p, vendor), class, 60)
                    end
                end
            end
        end
        local group = join(sideName(side), tr("Награды за звания", "Rank rewards"))
        for rank = 1, 14 do
            for i = 1, 128 do
                local reward = value(value(value(value(h, "ranks"), side), rank), i)
                if reward == nil or #out >= MAX_ROWS then break end
                if integer(value(reward, 1)) then item(out, p, value(reward, 1), nil, nil, group, source,
                    join(rankText(rank), cost(p, value(reward, 2), value(reward, 3), value(reward, 4))), side, npc(p, vendor)) end
            end
        end
        for slot = 1, 20 do
            local seal = value(value(h, "seals"), slot)
            if integer(value(seal, 1)) then item(out, p, value(seal, 1), nil, 3, group, source,
                join(rankText(integer(value(seal, 2), 1, 14) or "?"), cost(p, value(seal, 3))), side, npc(p, vendor)) end
        end
        for i = 1, 128 do
            local weapon = value(value(value(h, "weapons"), side), i)
            if weapon == nil or #out >= MAX_ROWS then break end
            if integer(value(weapon, 1)) then item(out, p, value(weapon, 1), nil, nil, group, source,
                join(rankText(14), cost(p, value(weapon, 2), value(weapon, 3), value(weapon, 4))), side, npc(p, vendor)) end
        end
    end
end

function Catalog.Items(kind, key)
    if not ICONS[kind] then return {}, "invalid_kind" end
    local p = provider()
    if not p then return {}, "missing_provider" end
    if not text(key) or #key > 100 then return {}, "unknown_category" end
    local out, found = {}, false
    if kind == "raids" then found = raidItems(p, key, out)
    elseif kind == "pvp" and key == "HONOR" and type(value(p, "PVP_HONOR")) == "table" then
        found = true; honorItems(p, out)
    else
        local page = value(value(p, kind == "pvp" and "PVP_REWARDS" or "FACTION_PAGES"), key)
        if type(page) == "table" then found = true; reputationItems(p, page, out) end
    end
    return out, not found and "unknown_category" or (#out > 0 and "ready" or "empty")
end
