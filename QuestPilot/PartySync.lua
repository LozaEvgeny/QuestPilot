local _,Q=...
local U,S=Q.Util,{}
local PREFIX="QPSync1"
local codes={following=1,missing=2,done=3,busy=4,combat=5,paused=6,failed=7,idle=8}
local statuses={};for name,code in pairs(codes) do statuses[code]=name end
local function number(text)
    if type(text)~="string" or #text>10 or not text:match("^%d+$") then return end
    local n=tonumber(text);if n and n>=0 and n<2147483647 then return n end
end
local function realm(value)
    return U.Safe(value) and type(value)=="string" and value:gsub("[ %-]",""):lower() or nil
end
local function localRealm() return realm(U.Call(_G.GetNormalizedRealmName) or U.Call(_G.GetRealmName)) end
local function identity(unit)
    local name,r=U.Call(_G.UnitFullName,unit)
    if not name then name,r=U.Call(_G.UnitName,unit) end
    local guid=U.Call(_G.UnitGUID,unit)
    if not U.Safe(name) or type(name)~="string" or #name<1 or #name>96 or name:find("[%z\1-\32|%-]")
        or not U.Safe(guid) or type(guid)~="string" or #guid<1 or #guid>80 then return end
    local normalized=realm(r and r~="" and r or U.Call(_G.GetNormalizedRealmName) or U.Call(_G.GetRealmName))
    if not normalized or normalized=="" then return end
    local destination=name.."-"..(r and r~="" and r:gsub("[ %-]","") or U.Call(_G.GetNormalizedRealmName) or U.Call(_G.GetRealmName)):gsub("[ %-]","")
    return {guid=guid,name=name,realm=normalized,destination=destination,unit=unit,online=U.Call(_G.UnitIsConnected,unit)~=false}
end

function S.New()
    return setmetatable({role="off",status="off",peers={},outbox={},rates={},sequence=0,lastSend=-100,lastRoster=-100}, {__index=S})
end
Q.PartySync=S.New()

function S:Initialize()
    if self.registered then return true end
    local api=_G.C_ChatInfo or {}
    local fn=api.RegisterAddonMessagePrefix or _G.RegisterAddonMessagePrefix
    if type(fn)~="function" or type(api.SendAddonMessage or _G.SendAddonMessage)~="function" then return false end
    local ok,result=pcall(fn,PREFIX)
    self.registered=ok and result~=false
    return self.registered
end

function S:Members()
    local rows={}
    if U.Call(_G.IsInRaid)==true then return rows end
    for i=1,4 do local row=identity("party"..i);if row then rows[#rows+1]=row end end
    return rows
end

function S:Member(guid)
    for _,row in ipairs(self:Members()) do if row.guid==guid then return row end end
end

function S:Sender(sender)
    if not U.Safe(sender) or type(sender)~="string" or #sender>180 or sender:find("[%z\1-\32|]") then return end
    local name,r=sender:match("^([^%-]+)%-(.+)$")
    if not name then name=sender;r=localRealm() end
    r=realm(r)
    local found
    for _,row in ipairs(self:Members()) do
        if row.name==name and row.realm==r then if found then return end;found=row end
    end
    return found -- names without a realm can match only this realm
end

function S:Scope()
    if not Q.state or not Q.snapshot or Q.Activity:Get()~="leveling" or U.Call(_G.IsInRaid)==true then return false end
    local c=Q.state.char
    return not (Q.snapshot.inInstance or U.Call(_G.IsInInstance)==true or c.activeGuide or c.waypoint
        or c.journey and c.journey.kind~="quest")
end

function S:Session()
    -- Monotonic correlation counter, not a secret or an authentication token.
    -- Authorization comes from the live party GUID and the user's chosen peer.
    local n=Q.state.char.partySyncEpoch
    n=U.ID(n) and n or 0
    if n>=2147483645 then return end
    Q.state.char.partySyncEpoch=n+1
    return n+1
end

function S:Packet(kind,fs,ls,seq,value)
    return table.concat({"1",kind,fs,ls,seq,value,Q.version},"|")
end

function S:Queue(peer,kind,fs,ls,seq,value)
    if not peer or not self:Member(peer.guid) then return end
    self.outbox[peer.guid]={peer=peer,kind=kind,message=self:Packet(kind,fs,ls,seq,value),attempts=0,at=U.Now()}
end

function S:Flush()
    if U.Now()-self.lastSend<1 then return end
    for _,guid in ipairs(U.Keys(self.outbox)) do
        local row=self.outbox[guid];local peer=self:Member(guid)
        if not peer or not peer.online or U.Now()-row.at>15 then self.outbox[guid]=nil
        else
            local fn=(_G.C_ChatInfo or {}).SendAddonMessage or _G.SendAddonMessage
            self.lastSend=U.Now();row.attempts=row.attempts+1
            local ok,a,b=pcall(fn,PREFIX,row.message,"WHISPER",peer.destination)
            local result=b~=nil and b or a
            local success=(_G.Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success) or 0
            if ok and (result==nil or result==true or result==success) then self.outbox[guid]=nil
            elseif row.attempts>=3 then self.outbox[guid]=nil;self.status="send_error" end
            return -- bounded to one tiny message per second, including retries
        end
    end
end

function S:Stop(reason)
    local role,leader,fs=self.role,self.leader,self.session
    self.outbox={}
    if role=="follow" and leader then self:Queue(leader,"LEAVE",fs,0,0,0)
    elseif role=="lead" then
        for guid,peer in pairs(self.peers) do self:Queue(self:Member(guid),"OFF",peer.session,self.session,self.sequence+1,0) end
    end
    self.role="off";self.status=reason or "off";self.leader=nil;self.session=nil;self.leaderSession=nil
    self.received=nil;self.lastSequence=nil;self.quest=nil;self.peers={};self.rates={};self.lastAck=nil;self.applying=false
    self:Flush()
end

function S:SetLead()
    if U.Call(_G.InCombatLockdown) then self.status="combat";return false end
    if #self:Members()==0 then self.status="nogroup";return false end
    if not self:Initialize() then self.status="unavailable";return false end
    self:Stop();self.session=self:Session();if not self.session then return false end
    self.role="lead";self.sequence=1;self.status="leader";self.quest=0
    local task=Q:CurrentTask()
    if self:Scope() and task and U.ID(task.id) and Q.snapshot.quests[task.id] then self.quest=task.id end
    return true
end

function S:SetFollow(guid)
    if U.Call(_G.InCombatLockdown) then self.status="combat";return false end
    local peer=self:Member(guid)
    if not peer or not peer.online then self.status="nogroup";return false end
    if not self:Initialize() then self.status="unavailable";return false end
    self:Stop();self.session=self:Session();if not self.session then return false end
    self.role="follow";self.leader=peer;self.status="waiting";self.lastSequence=0
    self.followAt=U.Now();self.lastReceivedAt=nil
    self:Request();return true
end

function S:Request()
    if self.role~="follow" or not self.leader then return end
    self.requestAt=U.Now()
    self:Queue(self.leader,"JOIN",self.session,0,0,0);self:Flush()
end

function S:Share(peer)
    local id=self:Scope() and self.quest or 0
    if not U.ID(id) or not Q.snapshot.quests[id] then id=0 end
    self:Queue(peer,"STATE",self.peers[peer.guid].session,self.session,self.sequence,id)
end

function S:Selected(intent)
    if self.applying or self.role=="off" then return end
    if self.role=="follow" then self:Stop("manual");return end
    self.quest=intent and intent.kind=="quest" and self:Scope() and intent.id or 0
    self.sequence=self.sequence+1
    for guid in pairs(self.peers) do local peer=self:Member(guid);if peer then self:Share(peer) end end
    self:Flush()
end

function S:Ack(status)
    self.status=status
    local row=self.received
    if not row or not self.leader or not codes[status] then return end
    local key=table.concat({row.ls,row.seq,status},":")
    if self.lastAck==key and U.Now()-(self.lastAckAt or -100)<10 then return end
    self.lastAck=key;self.lastAckAt=U.Now()
    self:Queue(self.leader,"ACK",self.session,row.ls,row.seq,codes[status])
end

function S:Apply()
    local row=self.received
    if self.role~="follow" or not row or not self.leader or not self:Member(self.leader.guid) then return end
    if not self:Scope() then self:Ack("busy");return end
    if U.Call(_G.InCombatLockdown) then self:Ack("combat");return end
    if U.Call(_G.UnitIsDeadOrGhost,"player") then self:Ack("busy");return end
    if row.id==0 then self:Ack("idle");return end
    local api=_G.C_QuestLog or {}
    local snapshot=Q.game:Snapshot(row.id)
    if snapshot.inInstance then self:Ack("busy");return end
    local log=snapshot.quests[row.id]
    if not log then
        self:Ack((U.Call(api.IsQuestFlaggedCompleted,row.id)==true or snapshot.completed[row.id]==true) and "done" or "missing")
        return
    end
    if log.failed then self:Ack("failed");return end
    local p=Q.state.char.preferences
    if p.excluded[row.id] or p.deferred[row.id] then self:Ack("paused");return end
    local journey=Q.state.char.journey
    if journey and journey.kind=="quest" and journey.id==row.id then self:Ack("following");return end
    self.applying=true
    local ok,followed=pcall(Q.Journeys.FollowJournalQuest,row.id,true,true)
    self.applying=false
    self:Ack(ok and followed and "following" or "failed")
end

function S:Receive(prefix,text,channel,sender)
    if prefix~=PREFIX or channel~="WHISPER" or self.role=="off" or not U.Safe(text) or type(text)~="string" or #text>180 then return end
    local peer=self:Sender(sender);if not peer or not peer.online then return end
    if self.role=="follow" and (not self.leader or self.leader.guid~=peer.guid) then return end
    local rate=self.rates[peer.guid]
    if not rate or U.Now()-rate.at>=2 then rate={at=U.Now(),count=0};self.rates[peer.guid]=rate end
    rate.count=rate.count+1;if rate.count>8 then return end
    local kind,fs,ls,seq,value,build=text:match("^1|([A-Z]+)|(%d+)|(%d+)|(%d+)|(%d+)|([%w%.%-]+)$")
    fs,ls,seq,value=number(fs),number(ls),number(seq),number(value)
    if not fs or fs==0 or not ls or not seq or not value or not build or #build>32 then return end
    if kind=="JOIN" and self.role=="lead" and ls==0 and seq==0 and value==0 then
        local old=self.peers[peer.guid]
        if old and fs<old.session then return end
        self.peers[peer.guid]=old and old.session==fs and old or {session=fs,status="waiting"}
        if build~=Q.version then self.peers[peer.guid].status="mismatch" end
        if build==Q.version then self:Share(peer)
        else self:Queue(peer,"STATE",fs,self.session,self.sequence,0) end
    elseif kind=="LEAVE" and self.role=="lead" and ls==0 and seq==0 and value==0 then
        if self.peers[peer.guid] and self.peers[peer.guid].session==fs then self.peers[peer.guid]=nil;self.outbox[peer.guid]=nil end
    elseif kind=="ACK" and self.role=="lead" and build==Q.version and ls==self.session and seq==self.sequence and statuses[value] then
        local sub=self.peers[peer.guid];if sub and sub.session==fs then sub.status=statuses[value];sub.ackAt=U.Now() end
    elseif (kind=="STATE" or kind=="OFF") and self.role=="follow" and fs==self.session and ls>0 and seq>0 then
        if build~=Q.version then self.status="mismatch";self.received=nil;return end
        if self.leaderSession and ls<self.leaderSession then return end
        if self.leaderSession~=ls then self.lastSequence=0;self.received=nil;self.leaderSession=ls end
        if seq<self.lastSequence or seq==self.lastSequence and self.received and self.received.id~=value then return end
        if kind=="OFF" then if value==0 then self:Stop("leader_off") end;return end
        self.lastReceivedAt=U.Now()
        self.lastSequence=seq;self.received={id=value,ls=ls,seq=seq,at=U.Now()}
        self:Apply()
    end
    self:Flush()
end

function S:Tick()
    if self.role~="off" and U.Now()-self.lastRoster>=1 then
        self.lastRoster=U.Now()
        if #self:Members()==0 or self.role=="follow" and not self:Member(self.leader.guid) then self:Stop("leader_left");return end
        for guid in pairs(self.peers) do if not self:Member(guid) then self.peers[guid]=nil;self.outbox[guid]=nil end end
        for guid in pairs(self.rates) do if not self:Member(guid) then self.rates[guid]=nil end end
        if self.role=="lead" and self.quest~=0 and (not self:Scope() or not Q.snapshot.quests[self.quest]) then self:Selected(nil) end
        if self.role=="follow" then
            -- Re-request live state periodically, including after reload of the
            -- leader. Old combat messages expire instead of becoming commands.
            local online=self:Member(self.leader.guid).online
            if not online then self.status="offline"
            elseif self.status=="offline" then self.status="waiting";self:Request()
            elseif U.Now()-(self.requestAt or -100)>=15 then self:Request() end
            local age=U.Now()-(self.lastReceivedAt or self.followAt or U.Now())
            if online and ((self.status=="waiting" and age>12) or ((self.status=="following" or self.status=="idle") and age>35)) then self.status="no_reply" end
            if self.received and self.status=="combat" and U.Now()-self.received.at<=30 then self:Apply() end
        end
    end
    self:Flush()
end
