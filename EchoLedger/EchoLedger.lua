-- Wait for per-character SavedVariables before installing any HUD hooks.
-- In comparison mode only the switch, slash command and binding stay active.
BINDING_HEADER_ECHOLEDGERTARGET="Echo Ledger"
BINDING_NAME_ECHOLEDGERSWITCH="Switch EchoLedger / stock UI (reload)"
function EchoLedgerSwitch()
    if InCombatLockdown and InCombatLockdown() then
        DEFAULT_CHAT_FRAME:AddMessage("EchoLedger • Switch after combat.")
        return
    end
    if not ReloadUI then return end
    if EchoLedgerBeforeSwitch and not EchoLedgerBeforeSwitch() then return end
    EchoLedgerFights=EchoLedgerFights or {}
    EchoLedgerFights.stockMode=not EchoLedgerFights.stockMode or nil
    ReloadUI()
end
if CreateFrame then
    local addon=... or "EchoLedger"
    local loader=CreateFrame("Frame")
    local queue={}
    function EchoLedgerOnReady(fn) queue[#queue+1]=fn end
    loader:RegisterEvent("ADDON_LOADED")
    loader:SetScript("OnEvent",function(self,_,name)
        if name~=addon then return end
        self:UnregisterEvent("ADDON_LOADED")
        self:SetScript("OnEvent",nil)
        EchoLedgerOnReady=nil
        if EchoLedgerFights and EchoLedgerFights.stockMode then
            SLASH_ECHOLEDGERPANEL1="/ledger"
            SlashCmdList.ECHOLEDGERPANEL=function(msg)
                local command=msg:lower():match("^%s*(%S*)")
                if command=="on" or command=="switch" then EchoLedgerSwitch()
                else DEFAULT_CHAT_FRAME:AddMessage("Stock UI • /ledger on to restore EchoLedger.") end
            end
            EchoLedgerOpenQuickBind=function() SlashCmdList.ECHOLEDGERPANEL("") end
            self:RegisterEvent("PLAYER_ENTERING_WORLD")
            self:SetScript("OnEvent",function(f)
                f:UnregisterEvent("PLAYER_ENTERING_WORLD")
                SlashCmdList.ECHOLEDGERPANEL("")
            end)
        else
            for _,fn in ipairs(queue) do fn() end
        end
        queue=nil
    end)
end

local function startSync()
-- Multiple classes share localized tree names and grid coordinates.
function EchoLedgerTalentID(class,tree,row,col,link)
    local id=tonumber((link or ""):match("talent:(%d+)"))
    if id then return id end
    if class and tree and row and col then
        return EchoLedgerPositions[class..":"..tree..":"..row..":"..col]
    end
end
-- Read learned ranks, never the separate preview-rank field.
local function scan(talentsOnly)
    local _, class = UnitClass("player")
    local t, p, numT, numP, frames, unread = {}, {}, 0, 0, 0, 0
    local group = GetActiveTalentGroup and GetActiveTalentGroup() or 1
    if GetNumTalentTabs() ~= 3 then error("Open your talents and try again.") end
    for tab=1,3 do
        local tree, _, points = GetTalentTabInfo(tab, false, false, group)
        local found = 0
        local count = GetNumTalents(tab)
        if not count or count == 0 then error("Talent data is not ready.") end
        for i=1,count do
            local name, _, row, col, rank, max = GetTalentInfo(tab, i, false, false, group)
            if not rank then error("Incomplete talent data.") end
            if rank > 0 then
                local link = GetTalentLink and GetTalentLink(tab,i,false,false,group) or ""
                local id = EchoLedgerTalentID(class,tree,row,col,link)
                local def = EchoLedgerTalents[id]
                if not def or def[1]~=class or row~=def[2] or col~=def[3] or max~=def[4] or rank>max or t[id] then
                    error("Talent catalog mismatch for "..tostring(name))
                end
                found=found+rank
                numT=numT+rank
                t[id]=rank
            end
        end
        if type(points)=="number" and found~=points then error("Apply or cancel pending talent changes first.") end
    end
    if talentsOnly then return class,t,group end
    for id,limit in pairs(EchoLedgerNodes) do
        local f=_G["skillTreeNode"..id]
        if f then
            frames=frames+1
            local rank
            if f.state=="locked" then rank=0
            elseif f.stackBadge and f.stackBadge.count and f.stackBadge:IsShown() then
                rank=tonumber(f.stackBadge.count:GetText())
            elseif f.rankText and f.rankText.GetText then
                rank=tonumber(((f.rankText:GetText() or ""):match("^(%d+)")))
            end
            if rank==nil and f.state=="active" and limit==1 then rank=1 end
            if rank and rank>=0 and rank<=limit and rank%1==0 then
                if rank>0 then p[id]=rank;numP=numP+1 end
            else unread=unread+1 end
        end
    end
    local function pack(map)
        local out={}
        for id,r in pairs(map) do out[#out+1]=id..":"..r end
        table.sort(out)
        return table.concat(out,",")
    end
    local data=table.concat({"EL1",class,UnitLevel("player"),pack(t),pack(p),frames,unread,"END"},"|")
    EchoLedgerSnapshot=data
    DEFAULT_CHAT_FRAME:AddMessage("Echo Ledger • "..numT.." talent points, "..numP.." ranked passives. "..frames.." node frames, "..unread.." unread. Type /reload to save.")
    if numP==0 then DEFAULT_CHAT_FRAME:AddMessage("No passive ranks detected. Open the Soul Ash tree and run /echosync again.") end
end
EchoLedgerReadTalents=function() return scan(true) end
SLASH_ECHOLEDGERSYNC1="/echosync"
SlashCmdList.ECHOLEDGERSYNC=function()
    local ok,err=pcall(scan)
    if not ok then DEFAULT_CHAT_FRAME:AddMessage("Echo Ledger • "..tostring(err)) end
end

end
if EchoLedgerOnReady then EchoLedgerOnReady(startSync) else startSync() end
