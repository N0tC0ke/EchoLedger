from test_layout import vm
vm.execute("""
local t={}
local tabs={{141},{201,221,187,301},{303}}
function GetNumTalents(tab)return #tabs[tab] end
function GetTalentTabInfo(tab)
 local points=0
 for _,id in ipairs(tabs[tab])do points=points+(t[id] or 0) end
 return ({"Assassination","Combat","Subtlety"})[tab],nil,points
end
function GetTalentInfo(tab,i)
 local id=tabs[tab][i]
 local def=EchoLedgerTalents[id] or {"ROGUE",1,1,1}
 return "Talent",nil,def[2],def[3],t[id] or 0,def[4]
end
function GetTalentLink(tab,i)return "|Htalent:"..tabs[tab][i]..":1|h" end
local messages={}
function DEFAULT_CHAT_FRAME:AddMessage(s)table.insert(messages,s)end
SlashCmdList.RIPCURRENT("")
assert(messages[2]:find("Improved Sinister Strike"))
local function card(id)
 local c={inUse=true,_spellId=id}
 function c:IsVisible()return true end
 function c:GetFrameLevel()return 5 end
 return c
end
local create=CreateFrame
function CreateFrame(kind,name,parent)
 local f=create(kind,name,parent)
 function f:SetFrameLevel(l)self.level=l end
 parent.badge=f
 return f
end
local a,b,c=card(1033074),card(1033036),card(1036037)
panel.GetChildren=function()return c,{},b,a end
panel.IsShown=function()return true end
panel.perksHidden=false
tick(1.2)
assert(a.badge and b.badge and c.badge,messages[#messages])
assert(b.badge.top and not a.badge.top and not c.badge.top)
t={[201]=2,[221]=5,[187]=3,[301]=1}
tick(1.2)
assert(a.badge.top and a.badge.value==98 and not a.badge.edges[1].hidden)
assert(not b.badge.top and b.badge.edges[1].hidden)
SlashCmdList.RIPCURRENT("")
assert(messages[#messages-2]:find("Endurance"))
a._spellId=1033042
tick(.2)
assert(a.badge.value==97)
EchoLedgerFights.procTotals["Counter-strike"]=6
load.nodes[31345]=1
tick(1.2)
assert(a.badge.value==99 and b.badge.value==91)
a._spellId=1033074
a._maxStacks=1
owned.perks={{spellId=1033074,stack=1}}
tick(1.2);tick(.2)
assert(a.badge.value==0 and a.badge.text.caption=="MAX")
b.specBadge={specName="Combat"}
b._spellId=1033010
ProjectEbonhold.Perks={currentSpecDraw={chosen=0}}
tick(.2)
assert(b.badge.top and b.badge.value==100)
ProjectEbonhold.Perks=nil
b.specBadge=nil
t[303]=1
tick(1.2)
assert(c.badge.top and c.badge.value==96)
SlashCmdList.RIPCURRENT("off");tick(.2);assert(c.badge.hidden)
SlashCmdList.RIPCURRENT("on");tick(.2);assert(not c.badge.hidden)
panel.perksHidden=true;tick(.2);assert(c.badge.hidden)
""")
print('Ripcurrent card pooling, priorities, talent changes, spec lock, cap and toggles passed.')

