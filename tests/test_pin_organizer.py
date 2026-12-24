from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local ids={111,111,112,113}
function GetContainerNumSlots(b)return b==0 and #ids or 0 end
function GetContainerItemLink(b,i)return ids[i] and "item:"..ids[i] end
function GetContainerItemInfo(b,i)return "icon",1,false,1,nil,nil,GetContainerItemLink(b,i) end
function GetItemInfo(l)
 local names={["item:111"]="Axe",["item:112"]="Blade",["item:113"]="Meal"}
 if l=="item:113" then return names[l],l,1,1,nil,"Consumable","Food & Drink" end
 return names[l] or l,l,2,12,nil,"Weapon","Sword",1,"INVTYPE_WEAPON"
end
function IsShiftKeyDown()return false end
EchoLedgerFights.meter.hud.inventory.separate=false
EchoLedgerFights.meter.hud.inventory.food=true
EchoLedgerFights.meter.favoriteTypes={["Consumable/Food & Drink"]=true,["Weapon/Sword"]=true}
cmd("pins")
local bag=EchoLedgerInventory
local slots=bag.itemFrame.items
local p=bag.pins
assert(bag.pinning and not p.hidden and p.rows[1].name.caption:find("x2"))
click(p.groups[2]);assert(p.rows[3].hidden)
click(p.rows[1].item)
assert(slots[1].favorite and slots[2].favorite and slots[1].hidden)
click(p.states[2]);assert(p.rows[2].hidden and p.rows[1].identity==111)
assert(not slots[3].favorite and not slots[4].favorite)
click(p.states[3]);assert(p.rows[1].identity==112)
p.search:SetText("blade");p.search.scripts.OnTextChanged()
assert(p.rows[1].identity==112 and p.rows[2].hidden)
click(p.rows[1].item);assert(not p.empty.hidden and slots[3].favorite)
p.search:SetText("");p.search.scripts.OnTextChanged()
click(p.states[1]);click(p.rows[2].item);click(p.done)
assert(p.hidden and p.cover.hidden and not bag.pinning)
click(bag.tabs[2]);assert(slots[1].hidden and slots[2].hidden and not slots[3].hidden)
click(bag.tabs[1]);assert(slots[1].hidden and slots[2].hidden and not slots[3].hidden)
click(bag.tabs[7]);assert(not slots[1].hidden and slots[3].hidden)
click(bag.tabs[6]);assert(not slots[1].hidden and not slots[3].hidden)
click(bag.tabs[8]);assert(not p.hidden)
ids[1]=115;ids[2]=115
click(p.rows[1].item)
assert(not EchoLedgerFights.meter.favoriteItems[115])
assert(EchoLedgerFights.meter.favoriteItems[111])
""")
print("Exact item favorites, legacy auto-pin suppression, stale slots and hidden favorites passed")
