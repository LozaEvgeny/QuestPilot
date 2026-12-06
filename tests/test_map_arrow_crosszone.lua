local _,Q=...
local M=Q.Map
local function vector(x,y) return {GetXY=function() return x,y end} end
local function near(a,b)
    -- South can be represented as either pi or -pi (including signed zero).
    assert(math.abs(math.sin(a)-math.sin(b))<.000001 and math.abs(math.cos(a)-math.cos(b))<.000001,
        tostring(a) .. " != " .. tostring(b))
end

local function fixture(fn)
    local oldAPI,oldVector,oldSecret,oldFacing=C_Map,CreateVector2D,issecretvalue,GetPlayerFacing
    local oldGame,oldTask,oldUI,oldReason=Q.game,Q.CurrentTask,Q.UI,M.arrowReason
    local player={mapID=1420,x=.620,y=.648}
    local target={action="accept",id=95216,location={mapID=1421,x=.445,y=.430}}
    -- Synthetic, non-overlapping zone rectangles; native vectors are north/west.
    local origins={[1420]={2000,3000},[1421]={0,5000}}
    C_Map={GetMapInfo=function(id) return {mapID=id,name=tostring(id)} end,
        GetMapWorldSize=function() return 1000,1000 end,
        GetWorldPosFromMapPos=function(id,position)
            local x,y=position:GetXY(); local origin=origins[id]
            return 0,vector(origin[1]-y*1000,origin[2]-x*1000)
        end,
        GetMapPosFromWorldPos=function(instance,world,id)
            local n,w=world:GetXY(); local origin=origins[id]
            return id,vector((origin[2]-w)/1000,(origin[1]-n)/1000)
        end}
    CreateVector2D=vector; GetPlayerFacing=function() return 0 end
    Q.game={Position=function() return player end}; Q.CurrentTask=function() return target end
    local arrow,label,status=CreateFrame("Texture"),CreateFrame("FontString"),CreateFrame("FontString")
    arrow.SetRotation=function(self,value) self.rotation=value end
    Q.UI={arrow=arrow,arrowStatus=status}
    local ok,err=pcall(fn,arrow,label,status,player,target,origins)
    C_Map,CreateVector2D,issecretvalue,GetPlayerFacing=oldAPI,oldVector,oldSecret,oldFacing
    Q.game,Q.CurrentTask,Q.UI,M.arrowReason=oldGame,oldTask,oldUI,oldReason
    assert(ok,err)
end

Test("cross-zone arrow uses north west world axes and player facing in all four directions",function()
    fixture(function(arrow,label,status,player,target,origins)
        for _,case in ipairs({{2000,0,0},{0,-2000,-math.pi/2},{-2000,0,math.pi},{0,2000,math.pi/2}}) do
            origins[1421]={2000-player.y*1000+case[1]+target.location.y*1000,
                3000-player.x*1000+case[2]+target.location.x*1000}
            Eq(M.Project(target.location,player.mapID),nil)
            Eq(M.Project(player,target.location.mapID),nil)
            for _,facing in ipairs({0,.7,math.pi}) do
                GetPlayerFacing=function() return facing end
                M:Arrow(arrow,label); Eq(arrow:IsShown(),true); Eq(status:IsShown(),false)
                Eq(M.arrowReason,"pointing"); near(arrow.rotation,case[3]-facing)
                Eq(label.text,"~2000 yd")
            end
        end
    end)
end)

Test("Tirisfal to Silverpine arrow follows movement and zone crossing without off-map pins",function()
    fixture(function(arrow,label,status,player,target)
        local original=Q.Util.JSON(target)
        M:Arrow(arrow,label)
        local first=arrow.rotation; local distance=math.sqrt(2175^2+1782^2)
        near(first,(math.atan2 or _G.atan2)(2175,-1782)); Eq(label.text,"~" .. math.floor(distance) .. " yd")
        Eq(M.Project(target.location,1420),nil)
        player.x=.4; player.y=.8; M:Arrow(arrow,label); assert(arrow.rotation~=first)
        player.mapID=1421; player.x=.445; player.y=.4
        M:Arrow(arrow,label); near(arrow.rotation,math.pi); assert(label.text:find("yd",1,true))
        player.y=.430; M:Arrow(arrow,label); Eq(label.text,Q.L.nearPoint)
        Eq(Q.Util.JSON(target),original)
    end)
end)

Test("cross-zone arrow stays unavailable across world instances and named dungeon floors",function()
    fixture(function(arrow,label,status)
        local convert=C_Map.GetWorldPosFromMapPos
        C_Map.GetWorldPosFromMapPos=function(id,pos)
            local _,world=convert(id,pos); return id==1420 and 0 or 1,world
        end
        M:Arrow(arrow,label); Eq(arrow:IsShown(),false); Eq(M.arrowReason,"different_map")
        Eq(status:IsShown(),true)
        C_Map.GetWorldPosFromMapPos=convert; C_Map.GetMapGroupID=function() return 123 end
        M:Arrow(arrow,label); Eq(arrow:IsShown(),false); Eq(M.arrowReason,"different_map")
        C_Map.GetMapGroupID=nil
        M:Arrow(arrow,label); Eq(arrow:IsShown(),true); Eq(status:IsShown(),false)
    end)
end)

Test("cross-zone arrow rejects invalid hidden missing and failing world conversions",function()
    fixture(function(arrow,label,status)
        local secret={}; issecretvalue=function(v) return v==secret end
        local convert=C_Map.GetWorldPosFromMapPos
        local invalid={
            function() return nil end,
            function() error("API unavailable") end,
            function() return secret,vector(1,2) end,
            function() return -1,vector(1,2) end,
            function() return .5,vector(1,2) end,
            function() return 0,secret end,
            function() return 0,{} end,
            function() return 0,vector(secret,2) end,
            function() return 0,vector(1,secret) end,
            function() return 0,vector(0/0,2) end,
            function() return 0,vector(1,math.huge) end,
            function() return 0,vector(-1e308,1e308) end,
        }
        for _,bad in ipairs(invalid) do
            for _,badMap in ipairs({1420,1421}) do
                C_Map.GetWorldPosFromMapPos=function(id,pos)
                    if id==badMap then return bad() end
                    return convert(id,pos)
                end
                M:Arrow(arrow,label); Eq(arrow:IsShown(),false); Eq(status:IsShown(),true)
                Eq(M.arrowReason,"different_map")
            end
        end
        C_Map.GetWorldPosFromMapPos=nil; M:Arrow(arrow,label); Eq(arrow:IsShown(),false)
        C_Map.GetWorldPosFromMapPos=convert
        C_Map.GetMapGroupID=function() return secret end
        M:Arrow(arrow,label); Eq(arrow:IsShown(),false)
        C_Map.GetMapGroupID=nil; CreateVector2D=function() return secret end
        M:Arrow(arrow,label); Eq(arrow:IsShown(),false)
        CreateVector2D=vector; GetPlayerFacing=function() return secret end
        M:Arrow(arrow,label); Eq(arrow:IsShown(),false); Eq(M.arrowReason,"facing_unknown")
    end)
end)

Test("cross-zone corpse arrow retains death guidance and restores the quest after resurrection",function()
    fixture(function(arrow,label,status,player,target)
        local corpse={action="corpse",status="release",location=target.location}
        Q.game.DeathNavigation=function() return corpse end
        M:Arrow(arrow,label); Eq(arrow:IsShown(),false); Eq(M.arrowReason,"release")
        corpse.status=nil; M:Arrow(arrow,label); Eq(arrow:IsShown(),true)
        assert(label.text:find(Q.L.corpse,1,true))
        Q.game.DeathNavigation=function() return nil end
        M:Arrow(arrow,label); Eq(arrow:IsShown(),true); assert(not label.text:find(Q.L.corpse,1,true))
        target.viaHearth=true; M:Arrow(arrow,label); Eq(arrow:IsShown(),false); Eq(M.arrowReason,"hearth")
    end)
end)
