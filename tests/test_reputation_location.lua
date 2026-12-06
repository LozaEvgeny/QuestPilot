local _,Q=...
Test("scalar reputation objectives do not crash navigation when entering Desolace",function()
    local k=Q.Knowledge.New()
    k.cache[1367]={id=1367,targets={[4]={93,3000}}}
    local points,ambiguous=k:Locations(1367,"objective",{quests={},position={mapID=1443,x=.3,y=.6}},{targets={}})
    Eq(#points,0);Eq(ambiguous,false)
end)
