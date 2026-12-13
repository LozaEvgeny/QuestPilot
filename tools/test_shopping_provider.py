"""Read-only integration check against a separately installed Auctionator.

Usage: python tools/test_shopping_provider.py PATH_TO_AUCTIONATOR
Loads only its search codec and import/API functions into an isolated Lua test
runtime with in-memory lists. No saved variables, game client or network access.
Provider code is not redistributed.
"""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
provider = Path(sys.argv[1]).resolve(strict=True)
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute((ROOT / "tests/harness.lua").read_text("utf-8"))
namespace = lua.table()
load = lua.eval("function(s,n,q) return assert(loadstring(s,n))('QuestPilot',q) end")
for name in (ROOT / "QuestPilot/QuestPilot.toc").read_text("utf-8").splitlines():
    if name and not name.startswith("#"):
        load((ROOT / "QuestPilot" / name).read_text("utf-8"), name, namespace)
lua.execute(r'''
function strsplit(delimiter,value,limit)
 local result={};local start=1
 while not limit or #result<limit-1 do
  local first,last=value:find(delimiter,start,true)
  if not first then break end
  result[#result+1]=value:sub(start,first-1);start=last+1
 end
 result[#result+1]=value:sub(start);return unpack(result)
end
function strjoin(delimiter,...) return table.concat({...},delimiter) end
gsub=string.gsub
AUCTIONATOR_L_IMPORTED="Imported";AUCTIONATOR_L_TEMPORARY_LOWER_CASE="temporary"
TEST_LISTS={};TEST_WRITES=0
Auctionator={Search={},Constants={AdvancedSearchDivider=";"},API={v1={}},
 Shopping={Lists={},Events={},ListManager={}},Debug={Message=function() end},EventBus={}}
local a=Auctionator
function a.API.ComposeError() error("provider codec rejected input") end
function a.EventBus:RegisterSource() return self end
function a.EventBus:Fire() return self end
function a.EventBus:UnregisterSource() return self end
function a.Shopping.ListManager:GetIndexForName(n) return TEST_LISTS[n] and n end
function a.Shopping.ListManager:Create(n)
 TEST_LISTS[n]={items={},ClearItems=function(self) self.items={} end,
 AppendItems=function(self,items) for _,v in ipairs(items) do self.items[#self.items+1]=v end end,
 GetAllItems=function(self) return self.items end}
 TEST_WRITES=TEST_WRITES+1
end
function a.Shopping.ListManager:GetByName(n) return TEST_LISTS[n] end
''')
for relative in (
    "Source/Search/Advanced.lua",
    "Source/Shopping/ImportExport.lua",
    "Source/API/v1/ShoppingLists.lua",
):
    path = (provider / relative).resolve(strict=True)
    assert provider in path.parents and path.stat().st_size < 500_000
    lua.execute(path.read_text("utf-8-sig"), name=relative)
lua.execute(r'''
local Q=QuestPilot;Q:Initialize()
local names={[2319]="Жесткая кожа",[4233]="Обработанная средняя шкура",[2321]="Тонкая нить",[900501]="Тестовый мундир"}
C_Item={GetItemInfo=function(id) return names[id] end,GetItemCount=function(id) return id==2319 and 3 or 0 end}
C_TradeSkillUI={GetRecipeSchematic=function() return {outputItemID=900501,quantityMin=1,reagentSlotSchematics={
 {quantityRequired=10,reagents={{itemID=2319}}},
 {quantityRequired=3,reagents={{itemID=4233}}},
 {quantityRequired=3,reagents={{itemID=2321}}},
 {quantityRequired=2,reagents={{itemID=2319}}}
}} end}
local row={id=900501,spellID=900502,merchantCraft=true,name=names[900501]}
local a=Auctionator
local native,status=Q.MerchantCraftCatalog.Shopping(row,2,true)
Eq(status,"ready");Eq(TEST_WRITES,0)
Auctionator=nil
local fallback=Q.MerchantCraftCatalog.Shopping(row,2,true)
Eq(fallback.import,native.import)
Auctionator=a
a.Shopping.Lists.BatchImportFromString(native.import)
Eq(TEST_WRITES,1)
local listName=native.import:match("^(.-)%^")
local items=TEST_LISTS[listName].items;Eq(#items,2)
local first=a.Search.SplitAdvancedSearch(items[1]);local second=a.Search.SplitAdvancedSearch(items[2])
Eq(first.searchString,names[2319]);Eq(first.quantity,21);Eq(first.isExact,true)
Eq(second.searchString,names[4233]);Eq(second.quantity,6);Eq(second.isExact,true)
Eq(first.minPrice,nil);Eq(first.maxPrice,nil);Eq(first.minLevel,nil);Eq(first.maxLevel,nil);Eq(first.tier,nil)
Eq(a.Shopping.Lists.GetBatchExportString(listName),native.import)
''')
print("PASS actual Auctionator import/export and search parser: RU exact names, quantities 21/6, vendor exclusion, API/fallback equivalence; no live writes")
