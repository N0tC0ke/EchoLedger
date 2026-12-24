EchoLedgerModule("NativeHUD", function(UI,shared)
local locked=shared.locked
local customBar=shared.customBar
local replacing=shared.replacing
local report=shared.report

local nativeGroups={
    {"Player","PlayerFrame DragonUIUnitframeFrame"},
    {"Target","TargetFrame ComboFrame DragonUIComboPointBar"},
    {"Focus and pet","FocusFrame PetFrame"},
    {"Minimap","MinimapCluster DragonUI_MinimapDecorationsBackdrop DragonUI_MinimapIconCollector"},
    {"Buffs","BuffFrame TemporaryEnchantFrame EbonholdEditModeDebuffs"},
    {"Cast and power","CastingBarFrame DragonUI_PersonalResourceFrame"},
    {"Totems","MultiCastActionBarFrame DragonUI_TotemBar DragonUI_TotemAnchor"},
    {"Main bar","MainMenuBar DragonUI_MainActionBar DragonUI_MainActionBarArt BonusActionBarFrame"},
    {"Extra bars","MultiBarBottomLeft MultiBarBottomRight MultiBarRight MultiBarLeft DragonUI_ExtraBar1Container"},
    {"XP and rep","DragonUI_XPBar MainMenuExpBar ReputationWatchBar"},
    {"Bags and menu","DragonUI_MicroButtonBar DragonUI_BagButtonBar EbonholdEditModeMicroMenu EbonholdEditModeBags"},
    {"Quests","WatchFrame QuestWatchFrame ObjectiveTrackerFrame EbonholdQuestTracker"},
    {"Pet and stance","ShapeshiftBarFrame PetActionBarFrame DragonUI_PetBar DragonUI_StanceBar"},
    {"Trial HUD","ProjectEbonholdTrialHUD"},
    {"Torment","ProjectEbonholdPlayerRunFrame"}
}
local parked,parking={},nil
local barOwners={MainMenuBar=1,DragonUI_MainActionBar=1,DragonUI_MainActionBarArt=1,BonusActionBarFrame=1,
    MultiBarBottomLeft=2,MultiBarBottomRight=3,MultiBarRight=4,MultiBarLeft=5,DragonUI_ExtraBar1Container=6}
-- Only park known chrome. Queue eyes, loot prompts, quest pins and battlefield
-- controls have their own click actions and must stay attached to the live map.
function UI.parkMapButtons(hide,c)
    local function park(name)
        local b=_G[name]
        if b and b~=UIParent and b.GetParent and b.SetParent then hide[b]=name end
    end
    if c.cleanButtons then
        for name in ("GameTimeFrame MiniMapMailFrame MiniMapTracking MinimapZoomIn MinimapZoomOut MiniMapWorldMapButton MiniMapInstanceDifficulty DragonUI_MinimapSettingsButton"):gmatch("%S+") do park(name) end
    end
    if c.hideIcons then
        park("DragonUI_MinimapIconCollector")
        for b,name in pairs(UI.mapState.icons or {}) do hide[b]=name end
    end
end
-- Session-only. Share the normal parking ledger so restoring honors Clean
-- view and individual replacements, including frames already parked.
-- Only detach controls whose actual parent chain is being parked.
-- Never call Show on an inactive widget, or change the player's HUD flags.
do
    local lifted={}
    local function blocked(parent,hide)
        for depth=1,20 do
            if not parent or parent==UIParent or parent==WorldFrame then return false end
            if parent==parking or hide[parent] then return true end
            parent=parent.GetParent and parent:GetParent()
        end
        return false
    end
    local function keep(f,hide,input)
        if not f or f==UIParent or not f.GetParent or not f.SetParent then return end
        hide[f]=nil
        local parent=f:GetParent()
        if parent and blocked(parent,hide) and pcall(f.SetParent,f,UIParent) then
            lifted[f]={parent=parked[f] or parent,input=input}
        end
    end
    function UI.restoreBetaHosts(inputsOnly,hide)
        if not next(lifted) or locked() then return end
        for f,state in pairs(lifted) do
            -- Clean view may still be parking this host after Beta is off.
            if (not inputsOnly or state.input) and not (hide and blocked(state.parent,hide)) then
                if f:GetParent()~=UIParent or pcall(f.SetParent,f,state.parent) then lifted[f]=nil end
            end
        end
    end
    function UI.keepBetaHosts(hide)
        for f in pairs(UI.hudRoots) do hide[f]=nil end
        for f in pairs(UI.hudRoots) do keep(f,hide) end
        for _,id in ipairs(UI.betaShared) do keep(_G[id],hide) end
        for i=1,(NUM_CHAT_WINDOWS or 10) do
            local chat=_G["ChatFrame"..i]
            keep(chat and chat.editBox or _G["ChatFrame"..i.."EditBox"],hide,true)
        end
        keep(ChatFrameEditBox,hide,true)
        if UI.mapState then
            local m=UI.widgets.map
            if Minimap and m and Minimap.GetParent and Minimap:GetParent()~=m then
                pcall(UI.mountMap,m)
            end
            keep(Minimap,hide)
            keep(MiniMapLFGFrame,hide)
        end
    end
    function UI.betaStatus()
        local result={native=0,ledger=0,issues={}}
        if not UI.betaHidden then return result end
        local none={}
        for f,name in pairs(UI.betaTargets or {}) do
            result.native=result.native+1
            if f.IsVisible and f:IsVisible() and not blocked(f:GetParent(),none) then
                result.issues[#result.issues+1]="Visible: "..name
            end
        end
        for f,name in pairs(UI.hudRoots) do
            if f:IsShown() then
                result.ledger=result.ledger+1
                if f.GetParent and blocked(f:GetParent(),UI.betaTargets or {}) then
                    result.issues[#result.issues+1]="Blocked: "..tostring(name)
                end
            end
        end
        for _,id in ipairs(UI.betaShared) do
            local f=_G[id]
            if f and f.GetParent and blocked(f:GetParent(),none) then
                result.issues[#result.issues+1]="Blocked: "..id
            end
        end
        table.sort(result.issues)
        return result
    end
end
function UI.betaFrames(hide)
    if not UI.betaNames then
        -- Auras and the chat input use real client controls. Keep the
        -- choice prompts and menus needed to progress a run interactive.
        UI.detailsParts={"baseframe","rowframe"}
        UI.betaShared={"BuffFrame","DragonUI_Buff","ConsolidatedBuffs","TemporaryEnchantFrame",
            "EbonholdEditModeDebuffs","ProjectEbonholdPerkFrame","PerkHideButton","PerkChooseButton",
            "EbonholdLootCardsAnchor","EbonholdLootCardsBag","ProjectEbonholdEmpowermentFrame",
            "ProjectEbonholdToolbeltMenu","ProjectEbonholdWaystonePicker","EchoLedgerHealFeed",
            "EchoLedgerCallEditor","EchoLedgerTotemPicker","EchoLedgerCombatReport"}
        -- Some styles place individual aura buttons outside their usual row.
        for _,prefix in ipairs({"BuffButton","DebuffButton","TempEnchant"}) do
            for i=1,prefix=="TempEnchant" and 3 or 40 do
                UI.betaShared[#UI.betaShared+1]=prefix..i
            end
        end
        local names={}
        local function collect(list)
            for name in list:gmatch("%S+") do names[#names+1]=name end
        end
        -- Ledger restyles the actual aura buttons. Their parents need to
        -- stay visible for clicks, cancellation and weapon enchant timers.
        for _,group in ipairs(nativeGroups) do
            if group[1]~="Buffs" then collect(group[2]) end
        end
        collect([[
            TargetFrameToT FocusFrameToT RuneFrame TotemFrame PossessBarFrame
            PetCastingBarFrame VehicleMenuBar VehicleSeatIndicator MainMenuBarArtFrame
            MainMenuBarBackpackButton KeyRingButton MainMenuBarMaxLevelBar
            CharacterMicroButton SpellbookMicroButton TalentMicroButton AchievementMicroButton
            QuestLogMicroButton SocialsMicroButton PVPMicroButton LFDMicroButton
            MainMenuMicroButton HelpMicroButton GuildMicroButton CollectionsMicroButton
            PartyMemberBackground CompactRaidFrameManager CompactRaidFrameContainer
            RaidPulloutBackground RaidWarningFrame RaidBossEmoteFrame WorldStateAlwaysUpFrame
            WorldStateCaptureBar1 WorldStateCaptureBar2 WorldStateCaptureBar3
            ZoneTextFrame SubZoneTextFrame UIErrorsFrame CombatTextFrame
            QuestTimerFrame EbonholdSuperTrackPin DurabilityFrame EquipmentFlyoutFrame
            MinimapBackdrop MinimapZoneTextButton TimeManagerClockButton GameTimeFrame
            MiniMapMailFrame MiniMapTracking MinimapZoomIn MinimapZoomOut
            MiniMapWorldMapButton MiniMapInstanceDifficulty MiniMapBattlefieldFrame
            ChatFrameMenuButton GeneralDockManager QuickJoinToastButton
            TalkingHeadFrame ExtraActionBarFrame FriendsMicroButton VoiceChatTalkers
            CompactPartyFrame CompactRaidFrameManagerContainerResizeFrame
            EchoJournalMicroButton ToolbeltMicroButton SkillTreeMicroButton
            CollectionsMicroButtonAlert EchoJournalMicroButtonAlert SkillTreeMicroButtonAlert
            TutorialFrameAlertButton EbonholdTalentPointsAlert
            ActionBarUpButton ActionBarDownButton MainMenuBarPageNumber
            EbonholdEditModeActionBar1 EbonholdEditModeXPBar
            DragonUI_StanceHolder DragonUI_PossessBar DragonUI_VehicleBar
            DragonUI_VehicleBarBackground DragonUI_VehicleExitButton
            DragonUIPlayerCastbarContainer DragonUITargetCastbarContainer DragonUIFocusCastbarContainer
            DragonUIGCDBar DragonUI_LowHPAlertFlash
            DragonUI_PlayerGhost DragonUIPerformanceBar DragonUI_BagsToggle
            DragonUI_MinimapSettingsButton MiniMapTrackingButton MinimapNorthTag
            MinimapBorderTop MinimapToggleButton MiniMapVoiceChatFrame
            MainMenuBarPerformanceBar MainMenuBarPerformanceBarFrame
            MainMenuBarOverlayFrame ExhaustionTick MultiCastFlyoutFrame
            MultiCastActionPage1 MultiCastActionPage2 MultiCastActionPage3
            MiniMapRecordingButton VehicleMenuBarActionButtonFrame VehicleMenuBarArtFrame
            VehicleMenuBarHealthBar VehicleMenuBarPowerBar VehicleMenuBarPitchSlider
            MultiCastSummonSpellButton MultiCastRecallSpellButton
            PlayerFrameGroupIndicator PartyMemberFrame1PetFrame PartyMemberFrame2PetFrame
            PartyMemberFrame3PetFrame PartyMemberFrame4PetFrame
        ]])
        for _,prefix in ipairs({"ActionButton","BonusActionButton","MultiBarBottomLeftButton",
            "MultiBarBottomRightButton","MultiBarRightButton","MultiBarLeftButton",
            "DragonUI_ExtraBarButton","MultiCastActionButton","ShapeshiftButton","PetActionButton"}) do
            for i=1,12 do collect(prefix..i) end
        end
        for i=1,4 do collect("PartyMemberFrame"..i.." CharacterBag"..(i-1).."Slot MultiCastSlotButton"..i) end
        for i=1,2 do collect("PossessButton"..i) end
        for i=1,6 do collect("VehicleMenuBarActionButton"..i) end
        for i=1,5 do collect("Boss"..i.."TargetFrame ArenaEnemyFrame"..i) end
        for i=1,(NUM_CHAT_WINDOWS or 10) do
            for _,suffix in ipairs({"","Tab","ButtonFrame","Background","UpButton","DownButton","BottomButton","Minimized"}) do collect("ChatFrame"..i..suffix) end
        end
        UI.betaNames=names
    end
    for _,name in ipairs(UI.betaNames) do
        local f=_G[name]
        if f and f~=UIParent and f~=WorldFrame and f.GetParent and f.SetParent then hide[f]=name end
    end
    -- Ebonhold ships Details with separate top-level row and base frames.
    -- Leave its data collection, visibility flags and saved profile alone.
    local windows=_detalhes and _detalhes.tabela_instancias
    if type(windows)=="table" then
        for i,window in ipairs(windows) do
            for _,key in ipairs(UI.detailsParts) do
                local f=window[key]
                if f and f~=UIParent and f~=WorldFrame and f.GetParent and f.SetParent then
                    hide[f]="Details "..i.." "..key
                end
            end
        end
    end
    if not UI.mapState and MiniMapLFGFrame and MiniMapLFGFrame.GetParent and MiniMapLFGFrame.SetParent then
        hide[MiniMapLFGFrame]="MiniMapLFGFrame"
    end
    if not UI.mapState and Minimap and Minimap.GetParent and Minimap.SetParent
        and Minimap:GetParent()~=MinimapCluster then hide[Minimap]="Minimap" end
    UI.keepBetaHosts(hide)
    UI.betaTargets=hide
end
local function nativeLayout(h)
    if locked() then UI.pending=true;return end
    local hide={}
    for _,group in ipairs(nativeGroups) do
        local name=group[1]
        local replaceFrame=(name=="Totems" and UI.usingRack() and UI.rackReady) or (name=="Bags and menu" and UI.menuActive) or name=="Player" or name=="Target" or name=="Focus and pet" or name=="Cast and power" or name=="XP and rep" or name=="Quests"
        local bars=name=="Main bar" or name=="Extra bars"
        if (bars and h.barsOnly) or (h.original[name] and (not h.replace or replaceFrame or bars)) then
            for name in group[2]:gmatch("%S+") do
                local f=_G[name]
                if bars and UI.barFallback and UI.barFallback[barOwners[name]] then f=nil end
                if name=="MainMenuBar" and DragonUI_MainActionBar then f=nil end
                if name=="DragonUI_ExtraBar1Container" and not DragonUI_ExtraBarButton1 then f=nil end
                if h.replace and (name=="ComboFrame" or name=="DragonUIComboPointBar")
                    and not ((shared.rogue or UI.class=="DRUID") and GetComboPoints and UI.widgets.classHUD and not UI.widgets.classHUD.cfg.hidden) then f=nil end
                if f and f~=UIParent and f.GetParent and f.SetParent then hide[f]=name end
            end
        end
    end
    -- The module can recreate its tracker after a zone change. Its current
    -- root may differ from the original named frame.
    if UI.betaHidden or h.original.Quests then
        local qt=ProjectEbonhold and ProjectEbonhold.QuestTracker
        if qt and type(qt.GetFrame)=="function" then
            local ok,root=pcall(qt.GetFrame)
            if ok and root and root~=UIParent and root~=WorldFrame and root~=UI.widgets.quests
                and root.GetParent and root.SetParent then hide[root]="Quest tracker" end
        end
    end
    -- Keep stock controls as a fallback whenever even one secure command
    -- proxy cannot be built. Pet and stance bars are independent.
    if h.replace and h.original["Pet and stance"] then
        for _,key in ipairs(UI.commandKeys) do
            local panel=UI.widgets[key]
            if panel and panel.commandsReady then
                for _,name in ipairs(UI.commandRoots[key]) do
                    local root=_G[name]
                    if root and root.GetParent and root.SetParent then hide[root]=name end
                end
            end
        end
    end
    if h.replace and UI.class=="DEATHKNIGHT" and GetRuneCooldown and RuneFrame and RuneFrame.GetParent
        and RuneFrame.SetParent and UI.widgets.classHUD and not UI.widgets.classHUD.cfg.hidden then hide[RuneFrame]="Runes" end
    if UI.widgets.party and UI.widgets.party.activeHits and h.party.replace then
        for i=1,4 do
            local name="PartyMemberFrame"..i
            local f=_G[name]
            if f and f.GetParent and f.SetParent then hide[f]=name end
        end
    end
    -- Some layouts detach the actual buttons from the hidden DragonUI bar.
    -- Only park the escaped buttons, leaving the normal paging hierarchy intact.
    if customBar("bar1") and not UI.barFallback[1] then
        for _,prefix in ipairs({"ActionButton","BonusActionButton"}) do
            for i=1,12 do
                local name=prefix..i
                local f=_G[name]
                if f and f.GetParent and f.SetParent then
                    local parent=f:GetParent()
                    if parked[f] or (parent and not hide[parent] and f:IsVisible()) then hide[f]=name end
                end
            end
        end
    end
    if UI.menuTargets then
        for f,name in pairs(UI.menuTargets) do
            if f.GetParent and f.SetParent and (parked[f] or not hide[f:GetParent()]) then hide[f]=name end
        end
    end
    if replacing("Buffs") and not h.auraStyle.arrow and BuffFrame and BuffFrame.GetPoint and (not BuffFrame.GetNumPoints or BuffFrame:GetNumPoints()>0) then
        local _,anchor=BuffFrame:GetPoint(1)
        local arrow=anchor and anchor.toggleButton
        if arrow and arrow.toggle~=false and arrow.GetParent and arrow.SetParent then hide[arrow]="Buff toggle" end
    end
    if UI.mapState then
        UI.parkMapButtons(hide,h.map)
        for _,name in ipairs({"MinimapCluster","DragonUI_MinimapDecorationsBackdrop","MinimapBackdrop","MinimapZoneTextButton","TimeManagerClockButton"}) do
            local frame=_G[name]
            if frame and frame.GetParent and frame.SetParent then hide[frame]=name end
        end
        local module=DragonUI and DragonUI.MinimapModule
        if module and module.borderFrame then hide[module.borderFrame]="Map border" end
    end
    local src=ProjectEbonholdPlayerRunFrame
    UI.runReady=src and src.hardmodeTierText and src.GetParent and src.SetParent
        and UI.widgets.run and not UI.widgets.run.cfg.hidden and true or false
    if UI.runReady and src then hide[src]="Run panel" end
    if UI.betaHidden then UI.betaFrames(hide) else UI.betaTargets=nil end
    UI.syncInstanceTracker()
    for f,parent in pairs(parked) do
        if not hide[f] then
            if f:GetParent()~=parking or pcall(f.SetParent,f,parent) then parked[f]=nil
            else report("Original UI","Could not restore a frame. Use /reload.") end
        end
    end
    for f,name in pairs(hide) do
        if not parking then parking=CreateFrame("Frame",nil,UIParent);parking:Hide() end
        local parent=f:GetParent()
        -- Avoid detaching secure buttons from an already hidden bar.
        -- Detached controls are picked up again by the maintenance pass.
        if parent and parent~=parking and not hide[parent] then
            local ok,err=pcall(f.SetParent,f,parking)
            if ok then parked[f]=parent else report(name,err) end
        end
    end
    if not UI.betaHidden then UI.restoreBetaHosts(false,hide) end
end

shared.nativeGroups=nativeGroups
shared.parked=parked
shared.nativeLayout=nativeLayout
end)
