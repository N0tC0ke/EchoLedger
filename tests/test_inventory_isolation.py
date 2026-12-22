from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local function click(b,button)b.scripts.OnClick(b,button or "LeftButton") end
ToolbeltMicroButton=ToolbeltMicroButton or CreateFrame("Button")
cmd("clean")
local h=EchoLedgerFights.meter.hud
local c=h.inventory
local bag=EchoLedgerInventory
if bag:IsShown() then cmd("bags") end
local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
local edge=sw-86
c.width=598;c.height=425;c.scale=95
c.x=(edge-598*.95/2)/sw;c.y=1-425*.95/sh
cmd("bags")
function bag:GetEffectiveScale()return self.scale end
function bag:IsVisible()return self:IsShown() end
function bag:GetLeft()return c.x*sw/self.scale-self.w/2 end
function bag:GetBottom()return (1-c.y)*sh/self.scale-self.h end
function bag:GetCenter()return self:GetLeft()+self.w/2,self:GetBottom()+self.h/2 end
local function geometry(f,left,bottom,w,height)
 f:Show();f:SetSize(w,height)
 function f:GetEffectiveScale() return self.scale end
 function f:IsVisible() return self:IsShown() end
 function f:GetLeft() return left/self.scale end
 function f:GetBottom() return bottom/self.scale end
end
local tools=assert(EchoLedgerMenuTile9)
local a,b=EchoLedger_bar4,EchoLedger_bar5
geometry(a,edge+44,27,36,380)
geometry(b,edge+3,27,36,380)
tools:SetScale(.85);geometry(tools,edge+4,0,85,25)
local function state()
 local v={}
 for _,f in ipairs({a,b,tools}) do
  for _,n in ipairs({f.w,f.h,f.scale,f.cfg.x,f.cfg.y,f.cfg.scale}) do v[#v+1]=tostring(n) end
 end
 return table.concat(v,"/")
end
local initial=state()
local function stable()
 assert(math.abs((bag:GetLeft()+bag.w)*bag.scale-edge)<.01)
 assert(math.abs(bag:GetBottom())<.01 and state()==initial)
end
click(bag.zoomIn);assert(c.scale==100);stable()
click(bag.zoomOut);assert(c.scale==95);stable()
click(bag.reset,"RightButton");click(EchoLedgerScaleSlider.plus);stable()
click(EchoLedgerScaleSlider.minus);stable()
local maxWidth
function bag:SetMaxResize(w,h)maxWidth=w end
bag.edges.RIGHT.scripts.OnMouseDown(nil,"LeftButton")
assert(math.abs(maxWidth-bag.w)<.01)
bag.edges.RIGHT.scripts.OnMouseUp(nil,"LeftButton")
stable()
""")
print("Inventory zoom, slider and edge resize isolated from both side bars and Tools")
