from pathlib import Path
import os
import mpyq
from lupa.lua51 import LuaRuntime

game = Path(os.environ.get("EBONHOLD_DIR", Path.home() / "AppData/Local/ebonhold")) / "Data/patch-4.MPQ"
archive = mpyq.MPQArchive(str(game),listfile=False)
tracker = archive.read_file(r"Interface\AddOns\ProjectEbonhold\modules\questTracker\quest_tracker.lua").decode("utf-8-sig")
guard = Path("EchoLedger/Layout.lua").read_text(encoding="utf-8-sig").split("-- Native panels")[0]
vm=LuaRuntime()
vm.execute("""
ProjectEbonhold={L={},T=function(x)return x end}
StaticPopupDialogs={}; SlashCmdList={}; frames={}; UIParent={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,msg)last=msg end}
function GetNumQuestWatches()return 0 end
function GetNumQuestLogEntries()return 0 end
function InCombatLockdown()return combat end
local base={}
for k in string.gmatch("SetPoint SetSize SetWidth SetTexture SetTexCoord SetAlpha SetFont SetText SetShadowOffset SetShadowColor SetTextColor SetNormalTexture SetPushedTexture SetHighlightTexture ClearAllPoints","%S+") do base[k]=function()end end
function CreateFrame(kind,name,parent)
 local f=setmetatable({scripts={},events={},shown=true},{__index=base})
 if name then _G[name]=f end
 frames[#frames+1]=f
 return f
end
function base:SetScript(k,v)self.scripts[k]=v end
function base:RegisterEvent(k)self.events[k]=true end
function base:CreateTexture()return self end
base.GetHighlightTexture=base.CreateTexture;base.GetNormalTexture=base.CreateTexture
base.GetPushedTexture=base.CreateTexture;base.CreateFontString=base.CreateTexture
function base:IsShown()return self.shown end
function base:Show()self.shown=true end
function base:Hide()self.shown=false end
function base:GetHeight()return self.height end
attempts=0
function base:SetHeight(v)
 if self==EbonholdQuestTracker and combat then attempts=attempts+1;return end
 self.height=v
end
function event(k,...)
 for _,f in ipairs(frames)do if f.events[k] then f.scripts.OnEvent(f,k,...)end end
end
function tick()
 for _,f in ipairs(frames)do if f.scripts.OnUpdate then f.scripts.OnUpdate(f,.2)end end
end
""")
vm.execute(tracker)
vm.execute("""
event("PLAYER_ENTERING_WORLD")
local t=EbonholdQuestTracker
assert(t.height==16)
combat=true
event("QUEST_LOG_UPDATE");tick()
assert(attempts==1,"original did not attempt combat resize")
combat=false;event("PLAYER_REGEN_ENABLED");tick()
""")
vm.execute(guard)
vm.execute("""
event("PLAYER_ENTERING_WORLD");tick()
local t=EbonholdQuestTracker
local fn=t.SetHeight
combat=true
for i=1,20 do
 t.header.height=20+i
 event("QUEST_LOG_UPDATE");tick()
end
assert(attempts==1 and t.height==16 and t.SetHeight==fn)
local unrelated=CreateFrame("Frame");unrelated:SetHeight(99);assert(unrelated.height==99)
combat=false;event("PLAYER_REGEN_ENABLED");tick()
assert(t.height==40)
SlashCmdList.ECHOLEDGERACTIONS();assert(last:find("20 deferred") and last:find("0 blocked"))
event("ADDON_ACTION_BLOCKED","Other","Something()")
SlashCmdList.ECHOLEDGERACTIONS();assert(last:find("Other"))
""")
print("Installed quest renderer reproduced the blocked call. 20 combat updates deferred, latest height restored and unrelated frames unaffected.")

