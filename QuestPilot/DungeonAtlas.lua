local _,Q=...
local A={requested={}}
Q.DungeonAtlas=A
local U=Q.Util
local function T(ru,en) return Q.Handbook.Text(ru,en) end
local function provider()
    local p=_G.ForeverDungeonJournal_NS
    return type(p)=="table" and type(p.DB)=="table" and p or nil
end
local function text(v) return type(v)=="string" and U.Text(v):sub(1,1200) or "" end
local function number(v,lo,hi) return type(v)=="number" and v==v and v>=lo and v<=hi end
function A.Texture(v)
    if number(v,1,100000000) then return v end
    if type(v)~="string" or #v>240 or v:find("..",1,true) then return end
    local s=v:lower():gsub("/","\\")
    if s:match("^interface\\") and not s:find(":",1,true) then return v end
end
local aliases={thanes={"Hall of Thanes"},temple={"Sunken Temple","The Temple of Atal'Hakkar"},
    sm={"Scarlet Monastery: Graveyard","Scarlet Monastery: Library","Scarlet Monastery: Armory","Scarlet Monastery: Cathedral"},
    spire={"Lower Blackrock Spire","Upper Blackrock Spire"},diremaul={"Dire Maul: East","Dire Maul: West","Dire Maul: North"},
    stratholme={"Stratholme: Living","Stratholme: Undead"}}
function A.Names(key)
    local p=provider();local d=Q.DungeonCatalog[key];local out={}
    if not p or not d then return out end
    for _,name in ipairs(aliases[key] or {d.name.enUS}) do if type(p.DB[name])=="table" then out[#out+1]=name end end
    if #out==0 and p.DB[d.name.enUS] then out[1]=d.name.enUS end
    return out
end
local function localized(p,kind,name)
    local locale=Q.locale or (GetLocale and GetLocale()) or "enUS"
    local l=p.ContentLocales and p.ContentLocales[locale]
    local v=l and l[kind] and l[kind][name]
    return type(v)=="string" and text(v) or type(v)=="table" and text(v.name) or text(name)
end
function A.Art(key)
    local p=provider();local name=A.Names(key)[1]
    local art=name and p.DUNGEON_HOME_ART and A.Texture(p.DUNGEON_HOME_ART[name])
    local crop=art and p.DUNGEON_HOME_TEXCOORD and p.DUNGEON_HOME_TEXCOORD[name]
    if type(crop)~="table" or not number(crop[1],0,1) or not number(crop[2],0,1)
        or not number(crop[3],0,1) or not number(crop[4],0,1) then crop=nil end
    return art or Q.DungeonBrowser.Art[key],crop or {.03,.97,.25,.80}
end
function A.Data(key,wing)
    local p=provider();local names=A.Names(key);local name=names[wing or 1]
    local out={available=p~=nil,names=names,name=name,bosses={},floors={},pins={}}
    if not name then return out end
    local d=p.DB[name];local map=p.DUNGEON_MAPS and p.DUNGEON_MAPS[name]
    out.label=localized(p,"dungeons",name);out.icon=A.Texture(d.icon)
    local loc=p.ContentLocales and p.ContentLocales[(GetLocale and GetLocale()) or "enUS"]
    out.description=text(loc and loc.dungeons and loc.dungeons[name] and loc.dungeons[name].description or d.description)
    local byName={}
    for i,b in ipairs(type(d.bosses)=="table" and d.bosses or {}) do if i>150 then break end
        if type(b)=="table" and type(b.name)=="string" then
            local boss={key=b.name,name=localized(p,"bosses",b.name),loot={},npcID=b.npcID,
                level=p.BOSS_LEVELS and p.BOSS_LEVELS[name] and p.BOSS_LEVELS[name][b.name]}
            local display=b.displayID or (p.STATIC_DISPLAY_IDS and p.STATIC_DISPLAY_IDS[b.portraitNpcID or b.npcID])
            if number(display,1,10000000) then boss.displayID=display end
            for j,item in ipairs(type(b.loot)=="table" and b.loot or {}) do if j>500 then break end
                if type(item)=="table" and U.ID(item[1]) then
                    boss.loot[#boss.loot+1]={id=item[1],name=text(item[2]),kind=text(item[3]),quality=number(item[4],0,8) and item[4] or 1}
                end
            end
            byName[b.name]=boss;out.bosses[#out.bosses+1]=boss
        end
    end
    if type(map)~="table" then return out end
    for i,f in ipairs(type(map.floors)=="table" and map.floors or {}) do if i>20 then break end
        if type(f)=="table" then
            out.floors[i]={texture=A.Texture(f.texture),tiles=A.Texture(f.tiles),
                bottom=number(f.texBottom,.1,1) and f.texBottom or 1,
                right=number(f.texRight,.1,1) and f.texRight or 1,
                label=text(f.label),uiMapID=f.uiMapID,
                copy=A.Texture(U.Call(p.MapArtCopy,f))}
        end
    end
    local order=0
    for i,pin in ipairs(type(map.bosses)=="table" and map.bosses or {}) do if i>200 then break end
        if type(pin)=="table" and byName[pin.name] and number(pin.x,0,1) and number(pin.y,0,1) then
            local boss=byName[pin.name];local floor=tonumber(pin.floor) or 1
            if out.floors[floor] then
                if not boss.order then order=order+1;boss.order=order end
                local item={x=pin.x,y=pin.y,floor=floor,boss=boss,order=boss.order}
                out.pins[#out.pins+1]=item;boss.pin=boss.pin or item
            end
        end
    end
    -- The map defines encounter order where verified. Unplaced encounters
    -- follow alphabetically, with no invented number or coordinates.
    table.sort(out.bosses,function(a,b)
        if a.order~=b.order then return (a.order or 1000)<(b.order or 1000) end
        return a.name<b.name
    end)
    local e=map.entrance
    if type(e)=="table" and number(e.x,0,1) and number(e.y,0,1) then
        out.entrance={x=e.x,y=e.y,floor=tonumber(e.floor) or 1}
    end
    out.transitions={}
    for i,v in ipairs(type(map.transitions)=="table" and map.transitions or {}) do if i>40 then break end
        if type(v)=="table" and number(v.x,0,1) and number(v.y,0,1) and out.floors[v.to] then
            out.transitions[#out.transitions+1]={x=v.x,y=v.y,floor=v.floor or 1,to=v.to}
        end
    end
    return out
end
function A.Portrait(texture,boss)
    texture:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01")
    local p=provider()
    if p and type(p.SetBakedPortrait)=="function" and boss.displayID then
        pcall(p.SetBakedPortrait,texture,boss.displayID)
    end
end
function A.Item(item)
    local api=_G.C_Item or {}
    -- Util.Call intentionally returns only eight values; the item signature
    -- needs thirteen (including equipment type, icon and class/subclass IDs).
    local read=api.GetItemInfo or _G.GetItemInfo
    local result=type(read)=="function" and {pcall(read,item.id)} or {}
    if not result[1] then result={} end
    local name,link,quality,level,kind,sub,equip,icon,classID,subID=result[2],result[3],result[4],result[6],result[7],result[8],result[10],result[11],result[13],result[14]
    if not name and not A.requested[item.id] then
        A.requested[item.id]=true;U.Call(api.RequestLoadItemDataByID,item.id)
    end
    local stats=name and U.Call(api.GetItemStats or _G.GetItemStats,link or ("item:"..item.id))
    return {id=item.id,name=text(name or item.name),link=link,quality=quality or item.quality,level=level,
        kind=name and ((equip and _G[equip] or kind or "")..(sub and (" · "..sub) or "")) or item.kind,
        icon=A.Texture(icon) or "Interface\\Icons\\INV_Misc_QuestionMark",loaded=name~=nil,
        equip=equip,classID=classID,subID=subID,stats=type(stats)=="table" and stats or nil}
end

-- Classic talent trees: choose any tree or auto-detect the one with most
-- points. No synthetic 'active spec' when no points or a tied hybrid build.
local roles={WARRIOR={"str","str","tank"},PALADIN={"heal","tank","str"},HUNTER={"agi","agi","agi"},
    ROGUE={"agi","agi","agi"},PRIEST={"heal","heal","caster"},SHAMAN={"caster","agi","heal"},
    MAGE={"caster","caster","caster"},WARLOCK={"caster","caster","caster"},DRUID={"caster","feral","heal"}}
function A.TalentTrees()
    local trees={}
    if type(_G.GetTalentTabInfo)=="function" then
        for i=1,3 do
            local a,b,c,_,e=U.Call(GetTalentTabInfo,i)
            trees[i]={name=type(a)=="string" and a or type(b)=="string" and b or nil,
                points=type(a)=="string" and tonumber(c) or tonumber(e)}
        end
        return trees
    end
    local traits=_G.C_Traits or {};local special=_G.C_SpecializationInfo or {}
    local configID=U.Call((_G.C_ClassTalents or {}).GetActiveConfigID)
    if not U.ID(configID) then
        local group=U.Call(special.GetActiveSpecGroup)
        configID=U.ID(group) and U.Call(special.GetCombatConfigIDForSpecGroup,group) or nil
    end
    if not U.ID(configID) then return trees end
    local config=U.Call(traits.GetConfigInfo,configID)
    local treeID=type(config)=="table" and type(config.treeIDs)=="table" and config.treeIDs[1]
    if not U.ID(treeID) then return trees end
    local groups=U.Call(traits.GetGroupDisplayInfoByTreeID,treeID)
    local nodes=U.Call(traits.GetTreeNodes,treeID)
    if type(groups)~="table" or type(nodes)~="table" then return trees end
    local indexed={}
    for i,g in ipairs(groups) do if i>12 then break end
        if type(g)=="table" and U.ID(g.groupID) then
            local v={name=text(g.displayName),points=0,order=tonumber(g.orderIndex) or i,id=g.groupID}
            trees[#trees+1]=v;indexed[g.groupID]=v
        end
    end
    table.sort(trees,function(a,b) if a.order==b.order then return a.id<b.id end;return a.order<b.order end)
    for i,nodeID in ipairs(nodes) do if i>500 then break end
        local node=U.ID(nodeID) and U.Call(traits.GetNodeInfo,configID,nodeID)
        if type(node)=="table" and node.isVisible~=false then
            local rank=tonumber(node.ranksPurchased) or 0
            if rank<=0 then rank=tonumber(node.activeRank) or 0 end
            if number(rank,0,20) then for _,groupID in ipairs(type(node.groupIDs)=="table" and node.groupIDs or {}) do
                if indexed[groupID] then indexed[groupID].points=indexed[groupID].points+rank;break end
            end end
        end
    end
    return trees
end
function A.Specs()
    local _,class=U.Call(_G.UnitClass,"player");local out={{id="all",name=T("Вся добыча","All loot")},{id="auto",name=T("Мой спек","My spec")}}
    local best,points,tied=nil,0,false
    local trees=A.TalentTrees()
    for i,role in ipairs(roles[class] or {}) do
        local tree=trees[i] or {};local name,spent=tree.name,tree.points
        out[#out+1]={id=tostring(i),name=name or T("Ветка ","Tree ")..i,role=role,class=class}
        if type(spent)=="number" and spent>points then best=out[#out];points=spent;tied=false
        elseif type(spent)=="number" and spent==points and spent>0 then tied=true end
    end
    if best and not tied then out[2].role=best.role;out[2].class=class;out[2].name=T("Мой спек: ","My spec: ")..best.name end
    return out
end
function A.Spec(id)
    for _,v in ipairs(A.Specs()) do if v.id==id then return v end end
    return A.Specs()[1]
end
local weapons={WARRIOR={0,1,2,3,4,5,6,7,8,10,13,15,16,18},PALADIN={0,1,4,5,6,7,8},
    HUNTER={0,1,2,3,6,7,8,10,13,15,16,18},ROGUE={0,2,3,4,7,13,15,16,18},PRIEST={4,10,15,19},
    SHAMAN={0,1,4,5,10,13,15},MAGE={7,10,15,19},WARLOCK={7,10,15,19},DRUID={4,5,6,10,13,15}}
function A.Relevant(info,spec)
    if not spec or spec.id=="all" or not spec.role then return true end
    if not info.loaded then return true,"pending" end
    local c=spec.class
    if info.classID==2 and weapons[c] then
        local allowed=false;for _,id in ipairs(weapons[c]) do if info.subID==id then allowed=true end end
        if info.subID and not allowed then return false end
    end
    if info.classID==4 and info.equip~="INVTYPE_CLOAK" then
        local max=({MAGE=1,WARLOCK=1,PRIEST=1,ROGUE=2,DRUID=2,HUNTER=3,SHAMAN=3,PALADIN=4,WARRIOR=4})[c]
        if info.subID and info.subID>=1 and info.subID<=4 and max and info.subID>max then return false end
        if info.subID==6 and c~="PALADIN" and c~="WARRIOR" and c~="SHAMAN" then return false end
        if info.subID==7 and c~="PALADIN" or info.subID==8 and c~="DRUID" or info.subID==9 and c~="SHAMAN" then return false end
    end
    local s=info.stats
    if not s or not next(s) then return true,"unknown" end
    local function sum(keys) local n=0;for key in keys:gmatch("%S+") do n=n+(tonumber(s["ITEM_MOD_"..key.."_SHORT"]) or 0) end;return n end
    local strength=sum("STRENGTH")
    local agility=sum("AGILITY ATTACK_POWER RANGED_ATTACK_POWER")
    local magic=sum("INTELLECT SPELL_POWER SPELL_DAMAGE_DONE SPELL_HEALING_DONE MANA_REGENERATION")
    local physical=strength+agility
    -- Mixed gear and effects with no readable stats stay visible. This is a
    -- conservative relevance filter, never a BiS score or equip permission.
    if spec.role=="caster" or spec.role=="heal" then
        if magic==0 and physical>0 then return false end
    elseif spec.role=="str" or spec.role=="agi" or spec.role=="feral" then
        if physical==0 and magic>0 then return false end
    end
    return true
end
