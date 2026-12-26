EchoLedgerModule("Runtime", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local timeLabel=shared.timeLabel
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local snapshot=shared.snapshot
local defaults=shared.defaults
local show=shared.show
local locked=shared.locked
local customBar=shared.customBar
local layoutDefaults=shared.layoutDefaults
local frame=shared.frame
local unitBuild=shared.unitBuild
local stripBuild=shared.stripBuild
local learnedTotems=shared.learnedTotems
local totemBuild=shared.totemBuild
local slotDrag=shared.slotDrag
local replacing=shared.replacing
local cleanPanel=shared.cleanPanel
local report=shared.report
local updateWidgets=shared.updateWidgets
local nativeGroups=shared.nativeGroups
local nativeLayout=shared.nativeLayout
local paintControls=shared.paintControls
local applyLayout=shared.applyLayout
local sections=shared.sections
local syncMoves=shared.syncMoves

local interval,phase=0,0
-- Opt-in, bounded diagnostics. Refreshing client accounting is deferred during combat.
do
    local panel
    local function kb(fn,arg)
        if not fn then return end
        local ok,value=pcall(fn,arg)
        if ok and type(value)=="number" then return math.floor(value+.5) end
    end
    local function sample(f)
        if locked() or UnitAffectingCombat and UnitAffectingCombat("player") then
            f.state:SetText(gold.."Combat   •   samples paused");return
        end
        local now=GetTime()
        if now<(f.nextRead or 0) then return end
        f.nextRead=now+30
        if not GetAddOnMemoryUsage or not UpdateAddOnMemoryUsage or not pcall(UpdateAddOnMemoryUsage) then
            f.state:SetText(gold.."Client memory counters unavailable");return
        end
        local total,ledger,items=0,nil,{}
        if GetNumAddOns and GetAddOnInfo then
            for i=1,GetNumAddOns() do
                local value=kb(GetAddOnMemoryUsage,i)
                if value and value>0 then
                    local name=GetAddOnInfo(i)
                    if name then
                        total=total+value
                        if name=="EchoLedger" then ledger=value
                        else
                            if not f.base[name] then f.base[name]=value end
                            items[#items+1]={name=name,kb=value,change=value-f.base[name]}
                        end
                    end
                end
            end
        end
        if not ledger then
            ledger=kb(GetAddOnMemoryUsage,"EchoLedger")
            if ledger then total=total+ledger end
        end
        if not ledger then f.state:SetText(gold.."Ledger counter unavailable");return end
        table.sort(items,function(a,b)
            if a.change==b.change then return a.kb>b.kb end
            return a.change>b.change
        end)
        local s=UI.stalls or {}
        local row={at=time and time(),elapsed=math.floor(now-f.start),ledger=ledger,total=total,
            fps=s.fps,ping=s.ping,top={}}
        for i=1,math.min(5,#items) do row.top[i]=items[i] end
        local log=EchoLedgerArchive()
        if not f.first then
            f.first=row
            log.previousMemory=log.memoryTrend
            log.memoryTrend={}
        end
        local series=log.memoryTrend
        if #series>=60 then table.remove(series,1) end
        series[#series+1]=row
        f.readings=f.readings+1;f.last=row
        local first=math.max(1,#series-29)
        local low,high=ledger,ledger
        for i=first,#series do
            low=math.min(low,series[i].ledger);high=math.max(high,series[i].ledger)
        end
        for i,bar in ipairs(f.chart) do
            local v=series[first+i-1]
            if v then bar:SetHeight(2+22*(v.ledger-low)/math.max(1,high-low)) end
            show(bar,v~=nil)
        end
        f.legend:SetText(("Ledger   %.2f – %.2f MiB"):format(low/1024,high/1024))
        local function line(i,name,value,delta)
            local r=f.rows[i]
            r.name:SetText(name);r.size:SetText(("%.2f"):format(value/1024))
            r.delta:SetText((delta>0 and gold or shared.mint)..("%+.2f"):format(delta/1024))
        end
        line(1,shared.mint.."Echo Ledger",ledger,ledger-f.first.ledger)
        line(2,"All reported addons",total,total-f.first.total)
        for i=1,5 do
            local v=row.top[i]
            if v then line(i+2,v.name,v.kb,v.change)
            else
                local r=f.rows[i+2];r.name:SetText("");r.size:SetText("");r.delta:SetText("")
            end
        end
        f.state:SetText(muted..timeLabel(row.elapsed).."   •   "..f.readings.." samples   •   every 30s")
    end
    function UI.memoryTick()
        local f=panel
        if not f or not f:IsShown() then return end
        local s=UI.stalls or {}
        local b=s.buckets and s.buckets[s.index]
        f.live:SetText(("%s FPS    %s ms ping    HUD peak %s ms"):format(s.fps and math.floor(s.fps+.5) or "—",
            s.ping or "—",b and ("%.2f"):format(b.peak) or "—"))
        if GetTime()>=(f.nextRead or 0) then sample(f) end
    end
    function UI.memoryWindow(force)
        if not force and panel and panel:IsShown() then panel:Hide();return end
        if not panel then
            local f=frame("EchoLedgerMemory");panel=f
            f:SetSize(356,350);f:SetFrameStrata("HIGH");f:SetPoint("CENTER",UIParent,"CENTER",0,100)
            f:EnableMouse(true);f:RegisterForDrag("LeftButton")
            f:SetScript("OnDragStart",function() f:StartMoving() end)
            f:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
            UI.chromeFill(f,"panel");UI.chromeBand(f,0,"header")
            text(f,10,6,191,nil,"GameFontNormal"):SetText(shared.mint.."ADDON MEMORY")
            local close=button(f,319,3,30,function() f:Hide() end)
            caption(close,"X","Close and stop sampling")
            f.live=text(f,10,36,336)
            f.state=text(f,10,56,336)
            local function fields(y)
                return {name=text(f,10,y,170),size=text(f,182,y,74,"RIGHT"),delta=text(f,258,y,87,"RIGHT")}
            end
            local h=fields(82)
            h.name:SetText(muted.."Addon");h.size:SetText(muted.."MiB");h.delta:SetText(muted.."Change")
            f.rows={}
            for i=1,7 do
                local y=102+(i-1)*21+(i>2 and 27 or 0)
                if i%2==1 then rect(f,6,y-1,344,20,.061,.099,.14) end
                f.rows[i]=fields(y)
            end
            text(f,10,149,334):SetText(muted.."Others by growth since first sample")
            f.legend=text(f,10,274,334)
            f.chart={}
            for i=1,30 do
                local bar=rect(f,0,0,9,2,.29,.80,.69,.9)
                bar:ClearAllPoints();bar:SetPoint("BOTTOMLEFT",12+(i-1)*11,32)
                f.chart[i]=bar
            end
            text(f,10,324,340):SetText(muted.."Change includes temporary allocations.")
            local reset=button(f,201,3,110,function()
                if locked() then return end
                f.first=nil;f.readings=0;f.base={};f.start=GetTime();f.nextRead=0
                UI.memoryTick()
            end)
            caption(reset,"New baseline","Restart comparison","Keeps the previous series. Combat records stay intact.")
            f.reset=reset
            if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerMemory") end
        end
        if not panel.base then panel.base={};panel.readings=0;panel.start=GetTime() end
        panel:Show();UI.memoryTick()
    end
end
local function maintainHud(aurasDone)
    UI.memoryTick()
    UI.runTick()
    if not aurasDone and replacing("Buffs") then UI.flowAuras() end
    if not locked() then
        if not UI.toolsBound and ProjectEbonholdToolbeltMenu then UI.bindTools() end
        if not UI.iconsChecked then UI.repairToolIcons() end
        UI.updateExtras(false);UI.followDocks()
        if UI.saved or UI.unlocked or shared.db.hud.auraStyle.position then UI.buffLayout() end
        if UI.betaHidden or not (UI.saved or UI.unlocked) and (shared.db.hud.original.Quests or customBar("bar1")
            or UI.menuActive or not UI.widgets.run.cfg.hidden or replacing("Buffs")) then nativeLayout(shared.db.hud) end
    end
end
function UI.questTargets()
        if UI.saved or locked() then say("Close settings and leave combat first.");return end
        local q=shared.db.hud.quests
        q.targets=not q.targets
        if not q.targets then q.width=math.max(230,q.width) end
        applyLayout();say(q.targets and "Quest targets and counts." or "Restored quest display.");return
end
function UI.tick(dt)
    local aurasDone=UI.aurasDirty
    if aurasDone then
        UI.aurasDirty=nil
        if replacing("Buffs") then UI.tickPart="Auras";UI.flowAuras() end
    end
    UI.vitalTick(dt);UI.panelTick(dt);UI.hoverTick(dt);UI.themeTick(dt)
    if UI.liveParts and UI.liveParts[1] then UI.classTick(GetTime()) end
    if UI.moving then
        UI.guideClock=(UI.guideClock or 0)+dt
        if UI.guideClock>=.025 then UI.guideClock=0;UI.snapPreview(UI.moving) end
    end
    interval=interval+dt
    -- Distribute the same ten-Hz work across frames. Slow clients catch
    -- up once, without replaying missed ticks after a stall.
    UI.actionElapsed=(UI.actionElapsed or 0)+dt
    if (UI.actionWake and UI.actionElapsed>=.025) or (interval>=.032 and phase==0) then
        UI.actionElapsed=0;UI.actionWake=nil
        if phase==0 then phase=1 end
        UI.tickPart="Actions";updateWidgets(1)
    end
    if interval>=.10 and UI.newPlate and phase==2 then phase=1 end
    if interval>=.065 and phase==1 then
        UI.newPlate=nil
        phase=2;UI.tickPart=UI.tickPart=="Actions" and "Combined" or "Nameplates";updateWidgets(2)
    end
    -- Prefer a frame with no action, plate or meter refresh for maintenance.
    UI.extraClock=(UI.extraClock or 0)+dt
    if UI.extraClock>=.45 and ((interval<.10 and UI.tickPart=="Motion") or UI.extraClock>=.53) then
        UI.tickPart=UI.tickPart=="Motion" and "Maintenance" or "Combined"
        UI.extraClock=0
        maintainHud(aurasDone)
    end
    if interval<.10 then UI.fadeIcons();return end
    UI.tickPart=UI.tickPart=="Motion" and "HUD" or "Combined"
    phase=0
    dt=interval;interval=0
    UI.passiveTips()
    if UI.lootDelay then
        UI.lootDelay=UI.lootDelay-dt
        if UI.lootDelay<=0 then UI.lootDelay=nil;UI.trackLoot() end
    end
    if UI.bagRetry then
        UI.bagRetry=UI.bagRetry-dt
        if UI.bagRetry<=0 then
            UI.bagRetry=nil;UI.bagAttempts=(UI.bagAttempts or 0)+1;UI.bagDirty=true
        end
    end
    if EchoLedgerInventory and EchoLedgerInventory:IsShown() and ExtractionService
        and EchoLedgerInventory.affixMap~=ExtractionService.affixByEnchant then UI.bagDirty=true end
    if UI.bagDirty then UI.refreshBags() end

    local ready,issue=pcall(UI.chatTick)
    if not ready then UI.chatFailed(issue) end
    local ok,err=pcall(paintControls,false)
    if not ok then report("Control style",err) end
    if not locked() then UI.flushRack() end
    if UI.unlocked and locked() then UI.setLock(false);return end
    if UI.saved and locked() then UI.combatSettings();return end
    if UI.queuedLayout and not locked() then UI.finishQueuedLayout() end

    if UI.recheck and not (UI.saved or UI.unlocked or locked()) then
        UI.recheck=UI.recheck-dt
        if UI.recheck<=0 then UI.recheck=nil;UI.pending=true end
    end
    if (UI.refreshBook or UI.pending) and not locked() then
        local bookChanged=UI.refreshBook
        UI.refreshBook=false;UI.pending=false;UI.classRefresh=nil
        if bookChanged then learnedTotems() end
        applyLayout()
        if bookChanged then UI.sync() end
        return
    end
    if UI.classRefresh and not locked() then
        UI.classRefresh=nil
        for _,key in ipairs({"formCommands","petCommands"}) do
            local f=UI.widgets[key]
            if f and not f.cfg.hidden then UI.layoutClass(f,f.cfg) end
        end
    end
    updateWidgets(3)
end
local function addLedgerShortcut()
    local menu,mode=GameMenuFrame,GameMenuButtonEditMode
    if not menu or EchoLedgerMenuButton then return end
    if not mode and not GameMenuButtonContinue then return end
    local b=CreateFrame("Button","EchoLedgerMenuButton",menu,"GameMenuButtonTemplate")
    b:SetText("Echo Ledger")
    local point,relative,anchor,x,y
    if mode then point,relative,anchor,x,y=mode:GetPoint(1) end
    -- Keep Ebonhold's Edit Mode in the logout chain without touching logout.
    if point and relative then
        b:SetPoint(point,relative,anchor,x,y)
        mode:ClearAllPoints()
        mode:SetPoint("TOP",b,"BOTTOM",0,-1)
    elseif GameMenuButtonContinue then
        b:SetPoint("TOP",GameMenuButtonContinue,"BOTTOM",0,-1)
    else
        b:Hide();return
    end
    menu:SetHeight(menu:GetHeight()+b:GetHeight()+1)
    b:SetScript("OnClick",function()
        HideUIPanel(menu)
        if not UI.saved then UI.toggle() end
    end)
end
do
local tools={
    waystones={"Waystones","Waystones","Spell_Arcane_PortalDalaran"},
    vault={"Vault","Bank","INV_Misc_Bag_10","bank"},
    guildbank={"GuildBank","Guild Bank","INV_Misc_Bag_EnchantedMageweave","guildBank"},
    mailbox={"Mailbox","Mailbox","INV_Letter_15","mail"},
    auction={"Auction","Auction","INV_Misc_Coin_01","auction"},
    callboard={"Callboard","Call Board","INV_Misc_Note_02","callboard"},
    affixanvil={"AffixAnvil","Affix Anvil","Trade_Engraving","anvil"},
    forge={"Forge","Forge","Trade_BlackSmithing","forge"},
    peddler={"Peddler","Vendor","INV_Misc_Coin_02","vendor"},
    eye={"Eye","Scavenger","Ability_Hunter_EagleEye","loot"}
}
local function available(spec,row)
    local service=ProjectEbonhold and ProjectEbonhold.ToolbeltService
    local state=service and service.GetState and service.GetState()
    if not row or row.locked or (spec[4] and not (state and state.owned and state.owned[spec[4]])) then
        say(spec[2].." is unavailable on this character.");return false
    end
    return true
end
local function basename(path)
    return tostring(path or ""):lower():gsub("%.blp$",""):gsub("^.*[\\/]","")
end
local function toolIcon(spec,row)
    local path=row and row.icon and row.icon.GetTexture and row.icon:GetTexture()
    local want=basename(path)
    local fallback=spec[3]:lower()
    local match,spare
    for i=1,GetNumMacroIcons() do
        local name=basename(GetMacroIconInfo(i))
        if name~="" and not name:find("questionmark",1,true) then
            if name==want then return i end
            if name==fallback then match=i end
            if name=="inv_misc_gear_01" or name=="trade_engineering" or name=="inv_misc_bag_10" then spare=i end
        end
    end
    return match or spare
end
local function toolSpec(body)
    local key=body and body:match("^/ledger tool (%w+)%s*$")
    return key and tools[key]
end
function UI.toolActionIcon(slot)
    if not GetActionInfo or not GetMacroInfo then return end
    local kind,id=GetActionInfo(slot)
    if kind~="macro" or not id then return end
    local _,_,body=GetMacroInfo(id)
    local spec=toolSpec(body)
    if spec then
        local row=_G["ProjectEbonholdToolbeltMenu"..spec[1]]
        local path=row and row.icon and row.icon.GetTexture and row.icon:GetTexture()
        if path and not basename(path):find("questionmark",1,true) then return path end
        return "Interface\\Icons\\"..spec[3]
    end
end
function UI.repairToolIcons()
    if not (EditMacro and GetNumMacros and GetMacroInfo and GetNumMacroIcons and GetMacroIconInfo) then return end
    if GetNumMacroIcons()==0 or locked() then return end
    UI.iconsChecked=true
    local _,n=GetNumMacros()
    for i=1,n do
        local index=(MAX_ACCOUNT_MACROS or 36)+i
        local name,path,body=GetMacroInfo(index)
        local spec=toolSpec(body)
        if spec and name==spec[2] and (not path or basename(path):find("questionmark",1,true)) then
            local icon=toolIcon(spec,_G["ProjectEbonholdToolbeltMenu"..spec[1]])
            if icon then pcall(EditMacro,index,name,icon,body) end
        end
    end
end
local function pickup(key,spec,row)
    if locked() or UI.saved or UI.unlocked then say("Lock the HUD and drag outside combat.");return end
    if not available(spec,row) then return end
    if GetCursorInfo and GetCursorInfo() then say("Clear your cursor first.");return end
    local body="/ledger tool "..key
    local account,character=GetNumMacros()
    local cap=MAX_ACCOUNT_MACROS or 36
    for i=1,cap+character do
        if i<=account or i>cap then
            local _,_,existing=GetMacroInfo(i)
            if existing==body then PickupMacro(i);return end
        end
    end
    if character>=(MAX_CHARACTER_MACROS or 18) then say("Free a character macro slot first.");return end
    local icon=toolIcon(spec,row) or 1
    local ok,index=pcall(CreateMacro,spec[2],icon,body,1)
    if ok and index and index>0 then PickupMacro(index)
    else say("Could not create a character macro for "..spec[2]..".") end
end
function UI.bindTools()
    if locked() or UI.toolsBound then return end
    local count=0
    for key,spec in pairs(tools) do
        local row=_G["ProjectEbonholdToolbeltMenu"..spec[1]]
        if row and row.GetScript and row.RegisterForDrag then
            count=count+1
            if not row:GetScript("OnDragStart") then
                row:RegisterForDrag("LeftButton")
                row:SetScript("OnDragStart",function() pickup(key,spec,row) end)
                if row.HookScript then row:HookScript("OnEnter",function(self)
                    if not self.locked and GameTooltip:IsOwned(self) then
                        GameTooltip:AddLine("Drag to an action bar  /  Character macro",.35,.9,.77)
                        GameTooltip:Show()
                    end
                end) end
            end
        end
    end
    UI.toolsBound=count==10
end
function UI.tools(key)
    if locked() and key then say("Use Toolbelt actions outside combat.");return end
    UI.bindTools()
    local menu=ProjectEbonholdToolbeltMenu
    if not menu then say("Ebonhold Toolbelt is not loaded.");return end
    if not key then
        if locked() and menu.IsProtected and menu:IsProtected() then say("Toolbelt is protected in combat.");return end
        menu:Show();return
    end
    local spec=tools[key]
    if not spec then return end
    local row=_G["ProjectEbonholdToolbeltMenu"..spec[1]]
    if not available(spec,row) then return end
    if key=="waystones" then
        menu:Show()
        if ProjectEbonholdToolbeltWaystones then ProjectEbonholdToolbeltWaystones:Show() end
    elseif row.Click then row:Click("LeftButton") end
end
end
function UI.init()
    UI.bindAuraLayout()
    UI.bindTools()
    UI.className,UI.class=UnitClass("player")
    UI.classSpec=UI.classDefaults[UI.class] or {1,6603,{0,0,0,0,0,0}}
    shared.rogue=UI.class=="ROGUE";shared.shaman=UI.class=="SHAMAN"
    if not shared.shaman then
        for i=#UI.modules[4],2,-1 do
            if UI.modules[4][i]=="Totems" then table.remove(UI.modules[4],i) end
        end
        for i=#UI.lookTargets,1,-1 do
            if UI.lookTargets[i][3]=="Totems" then table.remove(UI.lookTargets,i) end
        end
    end
    if shared.shaman then
        learnedTotems()
        table.insert(sections,6,"Totems")
        for i=1,6 do totemBuild(i) end
    end
    if shared.db.hud and shared.db.hud.original and shared.db.hud.replace==nil then
        local all=true
        for _,g in ipairs(nativeGroups) do if not shared.db.hud.original[g[1]] then all=false;break end end
        shared.db.hud.replace=all
    end
    if shared.db.hud and shared.db.hud.chat and shared.db.hud.chat.hideOld==nil then
        shared.db.hud.chat.outline=true
        if shared.db.hud.replace then shared.db.hud.chat.enabled=true end
    end
    if shared.db.hud and shared.db.hud.chat and not shared.db.hud.chat.inputDocked then
        local c=shared.db.hud.chat
        c.inputDocked=true;c.hideOld=true
        if c.height==164 or not c.height then c.height=202 end
    end
    if shared.db.hud and shared.db.hud.shortcuts and not shared.db.hud.textMenuInitialized then
        shared.db.hud.shortcuts.style=3
    end
    if shared.db.hud and shared.db.hud.replace and not shared.db.hud.run then shared.db.hud.original.Torment=true end
    defaults(shared.db,layoutDefaults())
    if not shared.db.manualPlacementInitialized then
        shared.db.hud.freePlacement=true;shared.db.hud.linkEdges=false;shared.db.hud.shortcuts.align=false
        shared.db.manualPlacementInitialized=true
    end
    UI.hookCollections()
    if not shared.db.classWatchInitialized then
        -- Only migrate the old unedited Shaman fallback on other classes.
        if not shared.rogue and not shared.shaman and table.concat(shared.db.hud.watch,",")==table.concat(UI.classDefaults.SHAMAN[3],",") then
            shared.db.hud.watch=UI.classWatch()
        end
        shared.db.classWatchInitialized=true
    end
    if not shared.db.runDockInitialized then
        shared.db.hud.run.dock=true
        shared.db.runDockInitialized=true
    end
    shared.db.favoriteItems=shared.db.favoriteItems or {}
    shared.db.bagHistory=shared.db.bagHistory or {seq=0,rank={}}
    UI.watchRun()
    UI.trackLoot()
    if shared.db.hud.replace and shared.db.hud.original["Main bar"] and shared.db.hud.original["Extra bars"] and not shared.db.hud.repairedRows then
        shared.db.hud.repairedRows=true
        for i=1,5 do
            local c=shared.db.hud.deck["bar"..i]
            c.hidden=false;c.showEmpty=true
            if c.y>=1 or c.y<0 or c.x<=0 or c.x>=1 then c.flow=true end
        end
    end
    if not shared.db.originalUI then shared.db.originalUI=snapshot(shared.db) end
    for _,key in ipairs({"player","target","focus","pet"}) do unitBuild(key) end
    cleanPanel("progress");cleanPanel("quests");UI.buildLife()
    UI.buildGroups()
    UI.buildClass()
    UI.nextKey()
    UI.worldBuild("map");UI.worldBuild("run")
    for _,key in ipairs({"alerts","plates"}) do stripBuild(key,10) end
    for i=1,6 do
        local key="bar"..i
        stripBuild(key,12)
        local f=UI.widgets[key];f.bar=i
        for index,b in ipairs(f.slots) do
            slotDrag(f,b,index)
            b.basePlate=fill(b,.025,.04,.06,.96)
            b.shine=b:CreateTexture(nil,"ARTWORK")
            b.shine:SetPoint("TOPLEFT",2,-2);b.shine:SetPoint("TOPRIGHT",-2,-2)
            b.shine:SetHeight(1);b.shine:SetTexture(1,1,1,.28)
            b.keyLabel=text(b,0,0,36,"RIGHT")
            b.countLabel=text(b,0,0,32,"RIGHT")
            b.countLabel:ClearAllPoints();b.countLabel:SetPoint("BOTTOMRIGHT",-1,1)
            b.line=rect(b,0,0,1,3,.32,.88,.75);b.line:SetDrawLayer("ARTWORK")
            b.line:ClearAllPoints();b.line:SetPoint("BOTTOMLEFT")
        end
    end
    applyLayout()
    if not locked() then addLedgerShortcut() end
    shared.eventFrame=CreateFrame("Frame")
    shared.eventFrame:RegisterEvent("SPELLS_CHANGED")
    local artEvents={ACTIONBAR_SLOT_CHANGED=true,ACTIONBAR_PAGE_CHANGED=true,UPDATE_MACROS=true,
        UPDATE_SHAPESHIFT_FORM=true,UPDATE_BONUS_ACTIONBAR=true,MODIFIER_STATE_CHANGED=true}
    for event in pairs(artEvents) do pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,event) end
    pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"ACTIONBAR_UPDATE_COOLDOWN")
    pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"UPDATE_SHAPESHIFT_FORMS")
    pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"UNIT_PET")
    UI.recheck=1.5
    shared.eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD");pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"DISPLAY_SIZE_CHANGED")
    pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"UI_SCALE_CHANGED")
    shared.eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
    for _,event in ipairs({"PLAYER_XP_UPDATE","UPDATE_EXHAUSTION","UPDATE_FACTION","PLAYER_LEVEL_UP"}) do shared.eventFrame:RegisterEvent(event) end
    shared.eventFrame:RegisterEvent("QUEST_WATCH_UPDATE")
    shared.eventFrame:RegisterEvent("BAG_UPDATE")
    pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"UPDATE_INVENTORY_DURABILITY")
    pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"PLAYER_EQUIPMENT_CHANGED")
    shared.eventFrame:RegisterEvent("UNIT_AURA")
    shared.eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
    shared.eventFrame:RegisterEvent("MERCHANT_SHOW");shared.eventFrame:RegisterEvent("MERCHANT_CLOSED")
    shared.eventFrame:RegisterEvent("ITEM_LOCK_CHANGED")
    shared.eventFrame:RegisterEvent("PLAYER_MONEY")
    pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"GET_ITEM_INFO_RECEIVED")
    shared.eventFrame:RegisterEvent("UPDATE_BINDINGS")
    shared.eventFrame:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
    shared.eventFrame:RegisterEvent("FRIENDLIST_UPDATE");shared.eventFrame:RegisterEvent("GUILD_ROSTER_UPDATE")
    pcall(UI.social)
    if IsInGuild and IsInGuild() and GuildRoster then pcall(GuildRoster) end
    shared.eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    shared.eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    if C_NamePlate then
        pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"NAME_PLATE_UNIT_ADDED")
        pcall(shared.eventFrame.RegisterEvent,shared.eventFrame,"NAME_PLATE_UNIT_REMOVED")
    end
    local bagContexts={BANKFRAME_OPENED=true,BANKFRAME_CLOSED=true,MAIL_SHOW=true,MAIL_CLOSED=true,
        AUCTION_HOUSE_SHOW=true,AUCTION_HOUSE_CLOSED=true,TRADE_SHOW=true,TRADE_CLOSED=true}
    for event in pairs(bagContexts) do shared.eventFrame:RegisterEvent(event) end
    local function layoutEvent(_,event,token,success)
        if event=="BAG_UPDATE" or event=="PLAYER_ENTERING_WORLD" then UI.spaceDirty=true end
        local inventory=EchoLedgerInventory
        if inventory and inventory:IsShown() then
            if bagContexts[event] or event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
                if inventory.itemMenu then inventory.itemMenu:Hide() end
                UI.bagDirty=true
            elseif event=="BAG_UPDATE" or event=="ITEM_LOCK_CHANGED" then
                if inventory.itemMenu then inventory.itemMenu:Hide() end
            end
        end
        if event=="SPELLS_CHANGED" or event=="UPDATE_SHAPESHIFT_FORMS" or event=="UNIT_PET" and token=="player"
            or shared.shaman and event=="ACTIONBAR_SLOT_CHANGED" and (not token or token==0 or type(token)=="number" and token>=133 and token<=144) then
            UI.classActionsChanged(event=="SPELLS_CHANGED")
        end
        if event=="PLAYER_ENTERING_WORLD" then UI.bindAuraLayout();UI.hookCollections() end
        if event=="MODIFIER_STATE_CHANGED" and (token=="LSHIFT" or token=="RSHIFT") then UI.dropModifier() end
        if artEvents[event] or event=="UPDATE_BINDINGS" or event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
            UI.artVersion=(UI.artVersion or 0)+1;UI.actionWake=true
            if artEvents[event] then return end
        elseif event=="BAG_UPDATE" then
            UI.countVersion=(UI.countVersion or 0)+1
        elseif event=="ACTIONBAR_UPDATE_COOLDOWN" then
            UI.actionWake=true;return
        end
        if event=="PLAYER_REGEN_ENABLED" then
            UI.finishQueuedLayout()
            UI.flushRack()
            if UI.combatDraft then shared.render() end
            if UI.restorePending then UI.restorePending=nil;UI.original(false)
            elseif UI.betaRestore then UI.betaToggle() end
            if not EchoLedgerMenuButton then addLedgerShortcut() end
            if not UI.unlocked then syncMoves(false) end
        end
        if event=="PLAYER_ENTERING_WORLD" then UI.miniBossRefresh(true);UI.watchRun(true);UI.releasePlate();shared.tokens={};shared.auraDirty={};UI.scanPlates=0 end
        if event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" or event=="PLAYER_ENTERING_WORLD" then UI.recheck=.5;return end
        if event=="FRIENDLIST_UPDATE" and UI.widgets.group then UI.widgets.group.friends=nil end
        if event=="FRIENDLIST_UPDATE" or event=="GUILD_ROSTER_UPDATE" then pcall(UI.social);return end
        if event=="UPDATE_BINDINGS" then UI.keyVersion=(UI.keyVersion or 0)+1;UI.rebindBags=true;UI.extraClock=.45;return end
        local auraPanel=UI.priorityPanel
        if auraPanel then
            if event=="SPELLS_CHANGED" then auraPanel.book=nil end
            if auraPanel:IsShown() and (event=="PLAYER_TARGET_CHANGED" or event=="UNIT_AURA" and (token=="player" or token=="target")) then
                auraPanel.dirty=true
            end
        end
        if event=="PLAYER_TARGET_CHANGED" then UI.checkBossTarget() end
        if event=="PLAYER_TARGET_CHANGED" or (event=="UNIT_AURA" and token=="target") then
            UI.widgets.target.side.due=nil
        end
        if event=="UNIT_AURA" then
            local party=UI.widgets.party
            local index=token=="player" and 1 or tonumber(token and token:match("^party(%d)$"))
            if index and party then
                local row=party.cells[token=="player" and 1 or index+1]
                if row then row.nextAura=0 end
            end
            if token=="player" or token=="vehicle" then
                UI.aurasDirty=true;UI.playerAuraChanged=true;UI.classAuraDirty=true;UI.widgets.classHUD.buffDue=0;return
            end
        end
        if event=="UNIT_AURA" and token and shared.tokens[token] then shared.auraDirty[token]=true;return end
        if event=="MERCHANT_SHOW" or event=="MERCHANT_CLOSED" then
            UI.merchant=event=="MERCHANT_SHOW";UI.invalidateBinding()
            if UI.merchant then UI.watchVendorBags() end
            UI.refreshBags();return
        end
        if event=="SPELLS_CHANGED" or event=="PLAYER_TALENT_UPDATE" or event=="UNIT_PET" and token=="player" then UI.invalidateReferences() end
        if EchoLedgerCharacterSheet and EchoLedgerCharacterSheet:IsShown() and
            (event=="PLAYER_EQUIPMENT_CHANGED" or event=="UPDATE_INVENTORY_DURABILITY" or (event=="GET_ITEM_INFO_RECEIVED" and EchoLedgerCharacterSheet.waiting)
             or event=="PLAYER_LEVEL_UP" or event=="SPELLS_CHANGED") then EchoLedgerCharacterSheet.dirty=true end
        if event=="PLAYER_EQUIPMENT_CHANGED" then
            UI.invalidateBinding()
            if EchoLedgerInventory and EchoLedgerInventory:IsShown() then UI.bagDirty=true end
            return
        end
        if event=="PLAYER_MONEY" then UI.refreshBagMoney();return end
        if event=="GET_ITEM_INFO_RECEIVED" then
            if success~=false and UI.pendingItems and UI.pendingItems[tonumber(token)] then UI.bagDirty=true end
            return
        end
        if event=="BAG_UPDATE" or event=="ITEM_LOCK_CHANGED" then
            if event=="BAG_UPDATE" then UI.invalidateBinding(token) end
            UI.lootAttempts=0;UI.lootDelay=.15
            UI.bagAttempts=0;UI.bagRetry=nil
            if UI.merchant and event=="BAG_UPDATE" then UI.refreshBags() else UI.bagDirty=true end
            return
        end
        if event=="PLAYER_XP_UPDATE" or event=="UPDATE_EXHAUSTION" or event=="UPDATE_FACTION" or event=="PLAYER_LEVEL_UP" then
            UI.widgets.progress.due=0;return
        end
        if event=="QUEST_LOG_UPDATE" or event=="QUEST_WATCH_UPDATE" or event=="UNIT_QUEST_LOG_CHANGED" then
            UI.widgets.quests.due=0
            local layer=UI.widgets.map and UI.widgets.map.bossLayer
            if layer and layer:IsShown() then layer.tasks=nil;layer.changed=true end
            return
        end
        if event=="UPDATE_SHAPESHIFT_FORMS" or event=="UNIT_PET" and token=="player" then
            UI.classRefresh=true;return
        end
        if event=="SPELLS_CHANGED" then
            UI.closeCalls()
            UI.affixChanged()
            shared.meter.rendered=nil
            UI.widgets.classHUD.abilityDue=0
            if shared.shaman then UI.refreshBook=true end
            return
        end
        if event=="NAME_PLATE_UNIT_ADDED" and token then
            shared.tokens[token]=true;shared.auraDirty[token]=true
            if phase==2 then UI.newPlate=true end
            return
        end
        if event=="NAME_PLATE_UNIT_REMOVED" and token then shared.tokens[token]=nil;shared.auraDirty[token]=nil;UI.releasePlate(token);return end
        if event=="PLAYER_REGEN_DISABLED" then UI.closeRack();UI.refreshCalls() end
        if event=="PLAYER_REGEN_DISABLED" and UI.bindingMode then UI.endBinding(false) end
        if event=="PLAYER_REGEN_DISABLED" and not UI.saved and not UI.perf and not EchoLedgerArchive().perfSample then
            UI.startPerf(true)
        end
        if event=="PLAYER_REGEN_DISABLED" and UI.unlocked then UI.setLock(false)
        elseif event=="PLAYER_REGEN_DISABLED" and UI.saved then UI.combatSettings()
        elseif event=="PLAYER_REGEN_ENABLED" and UI.pending then UI.pending=false;applyLayout() end
    end
    shared.eventFrame:SetScript("OnEvent",EchoLedgerTimedHandler and EchoLedgerTimedHandler(layoutEvent) or layoutEvent)
end

end)
