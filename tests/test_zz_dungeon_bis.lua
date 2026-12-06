local _,Q=...
local L,B=Q.DungeonBiS,Q.DungeonBiSUI
local function snapshot()
    local s=Q.Util.Copy(Q.snapshot);s.class="SHAMAN";s.classID=7;s.level=60;s.faction="Horde"
    s.quests={};s.completed={};s.rewardItems={};s.bisItems={};s.equippedItems={};return s
end
Test("dungeon BiS maps only curated items to reviewed sources and separates quest rewards",function()
    local total=0;local ids={}
    for key,sources in pairs(Q.DungeonBiSSources) do
        assert(Q.DungeonCatalog[key]);local seen={}
        for _,src in ipairs(sources) do
            assert(not seen[src.id]);seen[src.id]=true;ids[src.id]=true;total=total+1
            assert(#L.Membership(src.id)>0);local item=Q.BiSData.items[src.id];assert(item)
            if src.npc then assert(item.sources[1].url:find("npc="..src.npc,1,true)) end
            if src.kind=="quest" then assert(not src.npc);assert(#src.stages>0);assert(item.sources[1].url:find("quest="..src.quest,1,true)) end
        end
    end
    Eq(total,17);Eq(#Q.Util.Keys(ids),17)
    local s=snapshot();Eq(#L.Rows("spire",s,"all"),5);Eq(#L.Rows("spire",s,"easy"),2)
    Eq(#L.Rows("spire",s,"ideal"),2);Eq(#L.Rows("rfc",s),0)
    s.class="HUNTER";Eq(#L.Rows("spire",s),0)
    s.class="SHAMAN";s.faction="Alliance";Eq(#L.Rows("spire",s),0)
    s.inInstance=true;s.instanceType="party";s.instanceID=229;Eq(L.Current(s),"spire")
    s.instanceType="raid";Eq(L.Current(s),nil);s.instanceType="party";s.instanceID=99999;Eq(L.Current(s),nil)
end)
Test("dungeon BiS ownership uses exact IDs equipment bags and bank with unknown fallback",function()
    local oldCount,oldItem,oldInv=GetItemCount,C_Item,GetInventoryItemID
    local s=snapshot();C_Item=nil
    GetInventoryItemID=function(_,slot) if slot==12 then return 17713 end end
    GetItemCount=function(id,bank)
        if id==11815 then return 1 end
        if id==11662 then return bank and 1 or 0 end
        if id==12549 then return 0 end
    end
    L.ReadInventory(s)
    GetItemCount=oldCount;C_Item=oldItem;GetInventoryItemID=oldInv
    local a,b,c=L.Status(17713,s);Eq(c,"equipped");assert(b)
    a,b,c=L.Status(11815,s);Eq(c,"bags");assert(b)
    a,b,c=L.Status(11662,s);Eq(c,"bank");assert(b)
    a,b,c=L.Status(12549,s);Eq(c,"missing");assert(not b)
    a,b,c=L.Status(13944,s);Eq(c,"unknown");assert(not b)
    s.bisItems[13944]={total=1};a,b,c=L.Status(13944,s);Eq(c,"owned");assert(b)
    local rows=L.Rows("brd",s,"all",true);Eq(#rows,1);Eq(rows[1].id,12549)
    s.bisItems[12549]={carried=1,total=1};Eq(#L.Rows("brd",s,"all",true),0)
    s.bisItems[12549]={carried=0,total=0};Eq(#L.Rows("brd",s,"all",true),1)
    s.completed[4974]=true;rows=L.Rows("spire",s,"easy",true);Eq(#rows,1);Eq(rows[1].id,16673)
    s.quests[4974]={ready=true};a,b,c=L.Status(13965,s,4974);assert(c~="completed")
end)
Test("dungeon BiS boss previews reject stale or untrusted actors and never invent outdoor pins",function()
    local s=snapshot();local k=Q.Knowledge.New();k:Connect(nil);k:Index()
    local row=L.Rows("brd",s)[1];local task=L.Task(row,k,s,Q.state.char.preferences)
    local actor=Q.Guide.ActionNPC(task,k,s,{});assert(actor);Eq(actor.id,row.source.npc)
    local preview=Q.Guide.PreviewTargets(task,k,s,{});Eq(#preview,1);Eq(preview[1].id,actor.id)
    local pin,why=Q.Guide.PreviewDestination(task,actor.id,k,s,{});Eq(pin,nil);Eq(why,"indoor")
    local stale=Q.Util.Copy(task);stale.id=13965;Eq(L.Actor(stale,k,s),nil)
    stale=Q.Util.Copy(task);stale.sourceIndex=3;Eq(L.Actor(stale,k,s),nil)
    k.Read=function() return "Bad\n/cast test" end;Eq(L.Actor(task,k,s),nil)
    local trash={key="brd",index=3,id=12549};Eq(L.Task(trash,k,s,{}),nil)
end)
Test("dungeon BiS UI is browse only has item tooltips and follows ownership changes",function()
    local old=Q.snapshot;Q.snapshot=snapshot();local before=Q.Util.JSON(Q.state.char)
    local exportShown=Q.UI.exportFrame and Q.UI.exportFrame:IsShown();if Q.UI.exportFrame then Q.UI.exportFrame:Hide() end
    local hintShown=Q.HintUI.frame and Q.HintUI.frame:IsShown();if Q.HintUI.frame then Q.HintUI.frame:Hide() end
    B.filter="all";B.neededOnly=false;B:Open("brd")
    Eq(Q.UI.tab,"dungeons");Eq(Q.DungeonAtlasUI.section,"bis");assert(B.frame:IsVisible());Eq(#B.rows,3)
    B.buttons[1]:GetScript("OnEnter")(B.buttons[1]);Eq(GameTooltip.hyperlink,"item:"..B.rows[1].id)
    B.buttons[2]:GetScript("OnClick")(B.buttons[2]);Eq(B.row.id,B.rows[2].id)
    local npc=B:TargetNPC();assert(npc,"task="..Q.Util.JSON(B:Task()).." export="..tostring(Q.UI.exportFrame and Q.UI.exportFrame:IsShown()));Eq(B.preview:Choices()[1].id,npc.id)
    B.preview:Open(true)
    -- WoW propagates OnHide to children; the light harness normally does not.
    local hide=Q.DungeonUI.frame.Hide;local hidden=0
    Q.DungeonUI.frame.Hide=function(owner) hidden=hidden+1;hide(owner);B.frame:GetScript("OnHide")() end
    Q.MenuUI:Refresh();Q.DungeonUI.frame.Hide=hide
    Eq(hidden,0);assert(B.preview.frame:IsShown(),"same-card refresh closed pinned model")
    local id=B.row.id;Q.snapshot.bisItems[id]={carried=1,total=1};B:Refresh(true);Eq(B.row.status,"В сумке")
    B.neededButton:GetScript("OnClick")();Eq(#B.rows,2)
    Eq(Q.Util.JSON(Q.state.char),before)
    Q.DungeonAtlasUI:Select("quests");Eq(B:Task(),nil);Eq(B:TargetNPC(),nil)
    B:Open("zf");Eq(#B.rows,1);assert(B.text:GetText():find("не добыча босса",1,true))
    Q.snapshot=old;B.filter="all";B.neededOnly=false;Q.MenuUI:Open("route")
    if Q.UI.exportFrame then Q.UI.exportFrame:SetShown(exportShown) end
    if Q.HintUI.frame then Q.HintUI.frame:SetShown(hintShown) end
end)
Test("dungeon BiS notice tracks instance entry dismiss leave and manual reopening without changing route",function()
    local old,inside,info,wasShown=Q.snapshot,IsInInstance,GetInstanceInfo,Q.UI.frame:IsShown()
    Q.snapshot=snapshot();Q.snapshot.inInstance=true;Q.snapshot.instanceType="party";Q.snapshot.instanceID=230
    IsInInstance=function() return true,"party" end
    GetInstanceInfo=function() return "BRD","party",0,0,0,0,0,230 end
    Q.UI.frame:Hide();B.visit=nil;local before=Q.Util.JSON(Q.state.char)
    B:UpdateNotice();assert(B.notice:IsShown());assert(B.noticeText:GetText():find("3 из 3",1,true))
    B.dismiss:GetScript("OnClick")();B:UpdateNotice();Eq(B.notice:IsShown(),false)
    B:Open();assert(B.frame:IsVisible());Eq(Q.DungeonUI.key,"brd");Eq(Q.Util.JSON(Q.state.char),before)
    Q.UI.frame:Hide();B:UpdateNotice();Eq(B.notice:IsShown(),false)
    IsInInstance=function() return false,"none" end;B:UpdateNotice();Eq(B.visit,nil)
    IsInInstance=function() return true,"party" end;B:UpdateNotice();assert(B.notice:IsShown())
    GetInstanceInfo=function() return "Unknown","party",0,0,0,0,0,9999 end;B:UpdateNotice();Eq(B.notice:IsShown(),false)
    Q.snapshot=old;IsInInstance=inside;GetInstanceInfo=info;Q.UI.frame:SetShown(wasShown);Q.MenuUI:Open("route");B:UpdateNotice()
end)
