from test_modules import vm

vm.execute("""
local function click(b) b.scripts.OnClick(b,"LeftButton") end
SlashCmdList.ECHOLEDGERPANEL("")
local e=EchoLedgerOptions
local h=e.home
assert(#h.cards==6)
local visited={}
for i,name in ipairs({"Style","Player","Meter","Class UI","Minimap","Chat"}) do
    click(h.cards[i])
    assert(e.heading.caption:find(name,1,true) and not e.nav[name].hidden)
    local height=78+2
    for _,g in ipairs(e.groups) do height=height+g.h+1 end
    for key,b in pairs(e.nav) do
        if not b.hidden then
            assert(not visited[key])
            visited[key]=true
            height=height+b.h+1
        end
    end
    assert(height<=453)
    click(e.main)
end
for name,b in pairs(h.links) do
    assert(visited[name] and not b.hidden)
    click(b)
    assert(e.heading.caption:find(name,1,true))
    click(e.main)
end
local q=h.search
for name in pairs(visited) do
    q:SetText(name);q.scripts.OnTextChanged(q)
    assert(h.quick.hidden and h.links["HUD tools"].hidden and h.results[1].target==name,name)
end
q:SetText("keybind");q.scripts.OnTextChanged(q)
assert(h.results[1].target=="Action bars")
q.scripts.OnEscapePressed(q)
assert(not h.quick.hidden and not h.links["HUD tools"].hidden and h.results[1].hidden)
click(h.links["Action bars"])
local list=e.list
assert(list.scrollChild==list.body and list.offset==0 and list.limit>250 and not list.rail.hidden)
local items=e.items
local wheel=list.scripts.OnMouseWheel
local count=#frames
for i=1,100 do wheel(list,-1) end
assert(list.scrollY==list.limit and e.items==items and #frames==count)
assert(e.rows[#items].top+24<=list.scrollY+list.h)
for i=1,100 do wheel(list,1) end
assert(list.scrollY==0 and not e.rows[1].scripts.OnMouseWheel)
local f=e.filter
f:SetText("keys and scripts");f.scripts.OnTextChanged(f)
assert(f.found and items[f.found].group=="Keys and scripts" and list.offset>0)
local before=f.found
f.scripts.OnEnterPressed(f)
assert(f.found>before and not e.rows[f.found].found.hidden)
local offset=list.offset
click(e.looks);assert(list.offset==0)
click(e.looks);assert(list.offset==offset)
click(e.nav.Nameplates)
assert(list.offset==0 and #e.items>60)
list:findLabel("Power name")
assert(list.offset>1000)
local rail=list.rail
function rail:GetTop() return 300 end
function rail:GetEffectiveScale() return 1 end
local old=GetCursorPosition
function GetCursorPosition() return 0,300 end
rail.scripts.OnMouseDown(rail,"LeftButton")
assert(list.offset==0)
function GetCursorPosition() return 0,300-list.h end
rail.scripts.OnUpdate(rail)
assert(list.offset==list.limit)
rail.scripts.OnMouseUp(rail);assert(not rail.scripts.OnUpdate)
GetCursorPosition=old
click(e.nav.Performance)
assert(list.limit==0 and list.rail.hidden and list.offset==0)
click(e.main);assert(list.hidden and list.rail.hidden)
click(e.cancel)
""")
