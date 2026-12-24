from test_panels import vm

vm.execute("""
local events,driver
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent then driver=f
 elseif f.scripts.OnEvent then events=f end
end
local create,labels=CreateFrame,{}
DebuffButton1=create("Button","DebuffButton1")
DebuffButton1:SetSize(30,30)
function DebuffButton1:IsVisible()return true end
function CreateFrame(kind,name,parent,...)
 local f=create(kind,name,parent,...)
 if parent==DebuffButton1 then
  local font=f.CreateFontString
  function f:CreateFontString(...)
   local t=font(self,...);table.insert(labels,t);return t
  end
 end
 return f
end
local stacks=2
function UnitDebuff(u,i)
 if u=="player" and i==1 and stacks then return "Stun",nil,"art",stacks,nil,1,GetTime()+.8 end
end
SlashCmdList.ECHOLEDGERPANEL("clean")
assert(labels[1].caption=="1" and not labels[1].hidden and labels[2].caption=="2")
local function change(n)
 stacks=n
 events.scripts.OnEvent(nil,"UNIT_AURA","player")
 driver.scripts.OnUpdate(driver,.11)
end
change(3);assert(labels[2].caption=="3")
change(nil);assert(labels[1].hidden and labels[2].caption=="")
""")
