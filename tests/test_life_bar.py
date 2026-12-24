from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local function option(name)
 for _,v in ipairs(e.items) do if v.label==name then return v end end
 error(name)
end
cmd("clean")
local h=EchoLedgerFights.meter.hud
local px,py=h.player.x,h.player.y
assert(h.life.hidden)
local function rect(f,l,t,w,height)
 function f:GetLeft()return l end
 function f:GetBottom()return UIParent:GetHeight()-t-height end
 function f:GetWidth()return w end
 function f:GetHeight()return height end
 function f:GetEffectiveScale()return UIParent:GetEffectiveScale() end
 function f:IsVisible()return true end
end
rect(EchoLedger_chat,0,842,550,200)
for i=1,3 do rect(_G["EchoLedger_bar"..i],730,1024-44*(i-1),448,41) end
for i=1,6 do rect(_G["EchoLedger_totem"..i],i<=4 and 550+(i-1)*36 or 740,1030,34,34) end
cmd("life")
local f=EchoLedger_life
assert(f.vertical and not f.reverse and not f.cfg.hidden)
assert(f.cfg.thickness==32 and f.cfg.length==129)
click(e.preview)
assert(math.abs(f.health.h-f.span*.675)<.01)
option("Direction").fn(1)
assert(f.vertical and f.reverse)
option("Direction").fn(1)
option("Fit gap").fn()
assert(not f.vertical and not f.reverse and f.cfg.length==174)
assert(math.abs(f.health.w-f.span*.675)<.01)
assert(f.cfg.y*UIParent:GetHeight()+f.cfg.thickness<=1013.01)
option("Direction").fn(1)
assert(not f.vertical and f.reverse)
click(e.cancel)
assert(EchoLedgerFights.meter.hud.life.hidden)
cmd("life");option("Direction").fn(1);click(e.apply)
h=EchoLedgerFights.meter.hud
assert(h.life.direction==2 and not h.life.hidden)
assert(h.player.x==px and h.player.y==py)
""")
print("Life bar directions, gap fitting, draft and save passed")
