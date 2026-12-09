local Q=QuestPilot
PARTY_PRESENT=true;COMBAT=false;IN_INSTANCE=false;RAID=false
function GetNormalizedRealmName()return "TestRealm"end
function GetRealmName()return "Test Realm"end
function UnitFullName(unit)
    if unit=="player" then return CLIENT_NAME,"TestRealm" end
    if unit=="party1" and PARTY_PRESENT then return REMOTE_NAME,"Test Realm" end
end
UnitName=UnitFullName
function UnitGUID(unit)
    if unit=="player" then return CLIENT_GUID end
    if unit=="party1" and PARTY_PRESENT then return REMOTE_GUID end
end
function UnitIsConnected()return true end
function IsInRaid()return RAID end
function IsInInstance()return IN_INSTANCE,"none"end
function InCombatLockdown()return COMBAT end
function IsModifierKeyDown()return false end
C_ChatInfo={RegisterAddonMessagePrefix=function(prefix)REGISTERED=prefix;return true end,
    SendAddonMessage=function(prefix,message,channel,target)SEND_PACKET(CLIENT_NAME,prefix,message,channel,target);return 0 end}
local k=Q.Knowledge.New();k:Connect(nil);k:Index()
LIVE={level=33,classID=7,raceID=2,faction="Horde",locale="ruRU",completed={},historyKnown=true,offered={},items={},
    position={mapID=1413,x=.5,y=.5},quests={}}
for _,id in ipairs({880001,880002,880003}) do
    k.cache[id]={id=id,name="Local quest "..id,minLevel=1,locations={{mapID=1413,x=CLIENT_NAME=="Leader" and .3 or .7,y=.4}},
        turninLocations={{mapID=1458,x=.5,y=.6}}}
    LIVE.quests[id]={id=id,title=k.cache[id].name,ready=false,objectives={{text="Local objective",type="item",finished=false}}}
end
Q.state=Q.State.New({},"sync-client");Q.state.char.activityMode="leveling"
Q.knowledge=k;Q.snapshot=LIVE;Q.plan={actions={},problems={},warnings={}};Q.classJourneys={};Q.classSnapshot=LIVE
Q.game=Q.GameAdapter.New(Q.state)
Q.game.Snapshot=function()local s=Q.Util.Copy(LIVE);s.inInstance=IN_INSTANCE;return s end
Q.game.Enrich=function()end
Q.RequestPlan=function()end
C_QuestLog={IsOnQuest=function(id)return LIVE.quests[id]~=nil end,IsQuestFlaggedCompleted=function(id)return LIVE.completed[id]==true end}
PATHS={};Q.PathBridge.Stop=function()return true end
Q.PathBridge.Navigate=function(_,task)PATHS[#PATHS+1]=Q.Util.Copy(task);return true end
Q.Map.Open=function()error("Sync must not move or open the world map")end
WorldMapFrame=CreateFrame("Frame",nil,UIParent);WorldMapFrame:Show()
Q.UI:Build();Q.PartySync:Initialize()
function SELECT_QUEST(id)assert(Q.MapSelection:Click(id,"LeftButton"))end
function TICK()Q.PartySync:Tick();Q.PartySyncUI:Notice()end
function RECEIVE(prefix,message,channel,sender)Q:Event("CHAT_MSG_ADDON",prefix,message,channel,sender)end
