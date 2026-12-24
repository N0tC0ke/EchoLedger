"""Experimental weather changes are per character and reversible."""
from hud_loader import load_layout
from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local e=EchoLedgerOptions
local function click(b)b.scripts.OnClick(b,"LeftButton") end
local density,writes,blocked=2,0,false
local oldGet,oldSet=GetCVar,SetCVar
function GetCVar(k)
    if k=="weatherDensity" then return tostring(density) end
    if oldGet then return oldGet(k) end
end
function SetCVar(k,v)
    if k~="weatherDensity" then if oldSet then oldSet(k,v) end;return end
    writes=writes+1
    if not blocked then density=tonumber(v) end
end
cmd("experimental")
assert(e.heading.caption:find("Experimental") and not e.nav.Experimental.hidden)
assert(e.items[1].switch and not e.items[1].on and writes==0)
click(e.rows[1].value)
assert(density==0 and e.items[1].on and EchoLedgerFights.previousWeatherDensity==2)
click(e.cancel)
assert(EchoLedgerFights.hidePrecipitation and density==0)
cmd("snow off");assert(writes==1)
cmd("snow on");assert(density==2 and not EchoLedgerFights.hidePrecipitation)
blocked=true;cmd("snow off")
assert(density==2 and not EchoLedgerFights.hidePrecipitation)
blocked=false;cmd("snow off")
density=1
cmd("snow on");assert(density==1)
cmd("snow off")
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnEvent and f.scripts.OnUpdate then driver=f end
end
driver.scripts.OnEvent(driver,"PLAYER_LOGOUT")
assert(density==1 and EchoLedgerFights.hidePrecipitation)
cmd("snow on")
density=0;cmd("snow off");cmd("snow on")
assert(density==0)
GetCVar=nil
cmd("snow off");assert(not EchoLedgerFights.hidePrecipitation)
""")

# Simulate a fresh UI load with a saved preference.
vm.execute("""
EchoLedgerFights.hidePrecipitation=true
weatherValue=3
function GetCVar(k) if k=="weatherDensity" then return tostring(weatherValue) end end
function SetCVar(k,v) if k=="weatherDensity" then weatherValue=tonumber(v) end end
""")
load_layout(vm)
vm.execute("""
local driver=frames[#frames]
driver.scripts.OnEvent(driver,"PLAYER_ENTERING_WORLD")
assert(weatherValue==0)
driver.scripts.OnEvent(driver,"PLAYER_LOGOUT")
assert(weatherValue==3 and EchoLedgerFights.hidePrecipitation)
""")
