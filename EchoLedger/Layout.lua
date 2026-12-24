local function startGuard()
-- ProjectEbonhold's quest-item buttons protect their parent in combat.
-- Its renderer already queues secure button work, but still sets the root
-- height on every render. Defer just that operation on this one instance.
do
    local guard=CreateFrame("Frame")
    local attached,pending,lastBlocked
    local deferred,blocked=0,0
    local function attach()
        if InCombatLockdown() then return end
        local qt=ProjectEbonhold and ProjectEbonhold.QuestTracker
        local root=EbonholdQuestTracker
        if not root or root==attached or not qt or type(qt.GetFrame)~="function"
            or qt.GetFrame()~=root or type(qt.MarkDirty)~="function" then return end
        local setHeight=root.SetHeight
        if type(setHeight)~="function" then return end
        root.SetHeight=function(self,height)
            if self==root and InCombatLockdown() then
                pending=true
                deferred=deferred+1
                return
            end
            return setHeight(self,height)
        end
        attached=root
    end
    guard:RegisterEvent("PLAYER_ENTERING_WORLD")
    guard:RegisterEvent("PLAYER_REGEN_ENABLED")
    guard:RegisterEvent("QUEST_LOG_UPDATE")
    guard:RegisterEvent("ADDON_ACTION_BLOCKED")
    guard:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    guard:SetScript("OnEvent",function(_,event,addon,action)
        if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
            blocked=blocked+1
            lastBlocked=tostring(addon or "?").." • "..tostring(action or "?")
            return
        end
        attach()
        if event=="PLAYER_ENTERING_WORLD" and not attached then
            -- The game's event handler may create the frame later in this dispatch.
            guard:SetScript("OnUpdate",function(self)
                self:SetScript("OnUpdate",nil)
                attach()
            end)
        end
        if pending and not InCombatLockdown() then
            pending=nil
            -- Use current quest state, including quests completed during combat.
            local qt=ProjectEbonhold and ProjectEbonhold.QuestTracker
            if qt and type(qt.MarkDirty)=="function" then qt.MarkDirty() end
        end
    end)
    SLASH_ECHOLEDGERACTIONS1="/echoactions"
    SlashCmdList.ECHOLEDGERACTIONS=function()
        local state=attached and attached==EbonholdQuestTracker and "active" or "waiting for tracker"
        DEFAULT_CHAT_FRAME:AddMessage("Quest resize guard • "..state.." • "..deferred.." deferred • "..blocked.." blocked actions since reload")
        if lastBlocked then DEFAULT_CHAT_FRAME:AddMessage("Last block • "..lastBlocked) end
    end
end
end
if EchoLedgerOnReady then EchoLedgerOnReady(startGuard) else startGuard() end
-- Native panels. Only our own frames are positioned or resized.
local UI={fonts={},widgets={},hudRoots={}}
local shared={}
local registered={}
function EchoLedgerModule(name,start)
    assert(not registered[name],"Duplicate Echo Ledger UI module "..name)
    registered[name]=true
    local function initialize() start(UI,shared) end
    if EchoLedgerOnReady then EchoLedgerOnReady(initialize) else initialize() end
end
