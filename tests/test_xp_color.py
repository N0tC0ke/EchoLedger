from test_panels import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local h=EchoLedgerFights.meter.hud
h.progress.hidden=false;h.progress.xpTint=14;h.progress.repTint=3
h.progress.secondary=1;h.progress.labels=true;h.progress.rowHeight=22
function UnitXP()return 200 end
function UnitXPMax()return 500 end
function GetWatchedFactionInfo()return "City",1,100,500,200 end
local p=EchoLedger_progress
for _,t in ipairs(p.bars) do
 function t:SetTexture(r,g,b)if type(r)=="number" then self.flat={r,g,b} end end
 function t:SetVertexColor(r,g,b)self.vertex={r,g,b} end
 function t:SetGradientAlpha(_,_,_,_,_,r,g,b)self.gradient={r,g,b} end
end
for style=1,5 do
 h.texture=style
 cmd("clean")
 local key=style==1 and "flat" or style==3 and "gradient" or "vertex"
 local xp=p.bars[1][key]
 local rep=p.bars[2][key]
 assert(xp and xp[1]==.52 and xp[2]==.38 and xp[3]==1,style)
 assert(rep and rep[1]==.45 and rep[2]==.75 and rep[3]==1,style)
 assert(p.lines[1].caption:find("40%%") and not p.lines[1].hidden)
end
""")
