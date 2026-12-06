local _,Q=...

Test("preparation reads real durability talents mana and hub with unknown API fallbacks",function()
    local names={"IsResting","MerchantFrame","UnitPowerMax","GetUnspentTalentPoints","UnitCharacterPoints","GetInventoryItemDurability","issecretvalue"}
    local old={}; for _,name in ipairs(names) do old[name]=_G[name] end
    local ok,err=pcall(function()
        IsResting=function() return true end; MerchantFrame=nil
        UnitPowerMax=function(unit,kind) Eq(kind,0); return 500 end
        GetUnspentTalentPoints=function() return 2 end
        GetInventoryItemDurability=function(slot) if slot==1 then return 3,10 end; if slot==2 then return 70,100 end end
        local game=Q.GameAdapter.New(Q.State.New({},"prep"))
        local status=game:Preparation(); Eq(status.talents,2); Eq(status.durability,30); Eq(status.hub,true); Eq(status.mana,true)
        GetUnspentTalentPoints=nil; UnitCharacterPoints=function() return 1 end
        Eq(game:Preparation().talents,1)
        IsResting=nil; UnitPowerMax=nil; UnitCharacterPoints=nil; GetInventoryItemDurability=nil
        status=game:Preparation(); Eq(status.talents,nil); Eq(status.durability,nil); assert(not status.hub); Eq(status.mana,false)
        local secret={}; issecretvalue=function(v) return v==secret end
        IsResting=function() return secret end; UnitPowerMax=function() return secret end
        GetUnspentTalentPoints=function() return secret end; GetInventoryItemDurability=function() return secret,100 end
        status=game:Preparation(); Eq(status.talents,nil); Eq(status.durability,nil); Eq(status.mana,false)
    end)
    for _,name in ipairs(names) do _G[name]=old[name] end
    assert(ok,err)
end)

Test("reminders prioritize real talents repair and level check then dismiss without route changes",function()
    local memory={trainerLevel=12}
    local status={hub=true,mana=true,talents=1,durability=20}
    local function row() return Q.Guide.Preparation(status,memory,12) end
    Eq(row().key,"talents"); memory.dismissed.talents=true
    Eq(row().key,"repair"); memory.dismissed.repair=true
    Eq(row().key,"trainer"); memory.dismissed.trainer=true
    Eq(row().key,"water"); memory.dismissed.water=true; Eq(row(),nil)
    status.hub=false; Eq(row(),nil); status.hub=true; Eq(row().key,"water")
    status.talents=2; Eq(row().key,"talents")
    status.talents=0; status.durability=100; memory.dismissed.water=true; Eq(row(),nil)
    status.durability=5; status.hub=false; Eq(row().key,"repair")
end)

Test("non mana classes unknown data field travel never get a water reminder",function()
    Eq(Q.Guide.Preparation({hub=true,mana=false},{},10),nil)
    Eq(Q.Guide.Preparation({hub=false,mana=true},{},10),nil)
    Eq(Q.Guide.Preparation({},{},10),nil)
    local memory={trainerLevel=12}
    Eq(Q.Guide.Preparation({hub=true},memory,11),nil)
end)
