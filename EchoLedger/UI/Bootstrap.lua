EchoLedgerModule("Bootstrap", function(UI,shared)
local driver=shared.driver
local modes=shared.modes
local say=shared.say
local blank=shared.blank
local reset=shared.reset
local place=shared.place
local visibility=shared.visibility
local buildStats=shared.buildStats
local buildMeter=shared.buildMeter

do
    local zone,grouped
    function UI.resetContext(initial,event)
        local cfg=(UI.saved or shared.db).meter
        local group=(GetNumPartyMembers and GetNumPartyMembers() or 0)>0 or (GetNumRaidMembers and GetNumRaidMembers() or 0)>0
        local clear=not initial and cfg.resetGroup and grouped==false and group
        grouped=group
        if initial or event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" then
            local name,kind,difficulty
            if GetInstanceInfo then name,kind,difficulty=GetInstanceInfo() end
            if not kind and IsInInstance then local inside;inside,kind=IsInInstance() end
            if kind then
                local id=kind.."/"..(name or "").."/"..(difficulty or 0)
                if not initial and zone~=id then
                    clear=clear or kind=="party" and cfg.resetDungeon or kind=="raid" and cfg.resetRaid
                        or (kind=="pvp" or kind=="arena") and cfg.resetPvP
                end
                zone=id
            end
        end
        if clear then
            -- Reset the real store immediately, even when the editor is previewing a draft.
            reset(true,true)
        end
    end
end
-- A character preference controls a client-wide CVar. Return it at logout
-- (including stock-mode reloads). Never write over a later manual adjustment.
do
    function UI.weatherDensity()
        if not GetCVar then return nil end
        local ok,value=pcall(GetCVar,"weatherDensity")
        if ok then return tonumber(value) end
    end
    function UI.weatherHidden()
        return EchoLedgerArchive().hidePrecipitation==true
    end
    function UI.setWeather(hidden,leaving)
        local log=EchoLedgerArchive()
        local current=UI.weatherDensity()
        if not current or not SetCVar then
            if not leaving then say("Weather control is unavailable on this client.") end
            return
        end
        local previous=tonumber(log.previousWeatherDensity)
        if hidden and (current>0 or not log.hidePrecipitation) then previous=current end
        local target=hidden and 0 or (previous or 3)
        if not hidden and current>0 then target=current end
        if target<0 or target>3 then target=3 end
        if current~=target and (not pcall(SetCVar,"weatherDensity",tostring(target)) or UI.weatherDensity()~=target) then
            if not leaving then say("Weather change rejected. Density is "..tostring(UI.weatherDensity())..".") end
            return
        end
        if not leaving then
            log.previousWeatherDensity=hidden and previous or nil
            log.hidePrecipitation=hidden or nil
        end
    end
end
for _,event in ipairs({"PLAYER_LOGOUT","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PARTY_MEMBERS_CHANGED","RAID_ROSTER_UPDATE"}) do
    driver:RegisterEvent(event)
end
driver:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGOUT" then
        if shared.db and UI.weatherHidden() then UI.setWeather(false,true) end
        return
    end
    if shared.db then UI.resetContext(false,event);return end
    if event and event~="PLAYER_ENTERING_WORLD" then return end
    local log=EchoLedgerArchive()
    if type(log.meter)~="table" then log.meter={} end
    shared.db=log.meter
    if log.hidePrecipitation==true then UI.setWeather(true) end
    shared.db.saveCombat=shared.db.saveCombat==true
    -- Normalize existing saved totals without attaching a session to SavedVariables.
    local total=type(shared.db.total)=="table" and shared.db.total or blank()
    if shared.db.saveCombat or shared.db.total then shared.db.total=total end
    if type(total.rows)~="table" then total.rows={} end
    for i=1,4 do
        if type(total.rows[i])~="table" then total.rows[i]={} end
        for key,row in pairs(total.rows[i]) do
            if type(row)~="table" then total.rows[i][key]={name=tostring(key),n=tonumber(row) or 0,hits=0,extra=0}
            else
                if type(row.name)~="string" then row.name=tostring(key) end
                row.n=tonumber(row.n) or 0;row.hits=tonumber(row.hits) or 0;row.extra=tonumber(row.extra) or 0
            end
        end
    end
    if type(total.roles)~="table" then total.roles={} end
    total.seconds=tonumber(total.seconds) or 0;total.fights=tonumber(total.fights) or 0
    shared.db.page=math.min(9,math.max(1,math.floor(tonumber(shared.db.page) or 1)))
    shared.db.mode=math.min(#modes,math.max(1,math.floor(tonumber(shared.db.mode) or 1)))
    if shared.db.overall==nil then shared.db.overall=true end
    buildStats();buildMeter();UI.init();UI.resetContext(true);shared.statsUpdate();shared.refresh()
    UI.field.connect()
end)
driver:SetScript("OnUpdate",function(_,dt)
    if not shared.db then return end
    local sample=UI.perf
    local start=debugprofilestop and debugprofilestop()
    UI.tickPart="Motion"
    UI.tick(dt)
    shared.elapsed=shared.elapsed+dt;shared.statsClock=shared.statsClock+dt
    local f=EchoLedgerCurrentFight()
    if shared.statsClock>=(f and not f.stop and .1 or .4) then
        UI.tickPart=UI.tickPart=="Motion" and "Stats" or "Combined"
        shared.statsClock=0;shared.statsUpdate()
    end
    if shared.elapsed>=(shared.meter.sizing and .04 or f and not f.stop and .1 or .5) then
        UI.tickPart=UI.tickPart=="Motion" and "Meter" or "Combined"
        shared.elapsed=0;shared.refresh(true)
    end
    local cost=start and math.max(0,debugprofilestop()-start)
    if sample and cost then UI.frameTime(sample,dt,cost) end
    UI.stallTick(dt,cost)
end)
SLASH_ECHOLEDGERPANEL1="/ledger"
SlashCmdList.ECHOLEDGERPANEL=function(msg)
    if not shared.db then return end
    local cmd=msg:lower():match("^%s*(%S*)")
    if UI.astralCommand and UI.astralCommand(cmd) then return end
    if cmd=="switch" or cmd=="off" then EchoLedgerSwitch();return end
    if cmd=="button" then
        UI.openScript(msg);return
    end
    if cmd=="windows" then
        local mode=msg:lower():match("^%s*%S+%s+(%S+)")
        if mode~="custom" and mode~="native" then return say("Use /ledger windows native or /ledger windows custom.") end
        if (InCombatLockdown and InCombatLockdown()) or UI.saved then return say("Switch windows outside combat and the layout editor.") end
        UI.switchSheet(true)
        shared.db.customWindows=mode=="custom"
        UI.collectionsEnabled(shared.db.customWindows)
        if shared.db.customWindows then UI.hookCollections() end
        UI.updateExtras(true)
        say(shared.db.customWindows and "Echo Ledger windows enabled." or "Original game windows enabled.")
        return
    end
    if cmd=="skills" or cmd=="achievements" or cmd=="feats" or cmd=="statistics" then
        UI.records(cmd=="skills" and 1 or cmd=="statistics" and 3 or 2);return
    end
    if cmd=="echoes" or cmd=="collections" then UI.openCollections(msg:lower():match("^%s*%S+%s+(%S+)") or "");return end
    if cmd=="talents" or cmd=="talent" then UI.toggleTree("talents");return end
    if cmd=="passives" or cmd=="passive" then UI.toggleTree("passives");return end
    if cmd=="spellbook" or cmd=="book" then UI.toggleBook();return end
    if cmd=="character" then UI.togglePaper();return end
    if cmd=="report" or cmd=="reports" then UI.openReport();return end
    if cmd=="calls" then UI.openCalls();return end
    if cmd=="beta" then UI.betaToggle();return end
    if cmd=="hudcheck" then return UI.checkHUD() end
    if cmd=="life" then UI.openLife();return end
    if cmd=="bind" or cmd=="swap" then UI.quickBind();return end
    if cmd=="map" or cmd=="zonemap" then UI.zoneMap();return end
    if cmd=="dock" or cmd=="docking" then UI.openPage("Docking");return end
    if cmd=="targets" then UI.questTargets();return end
    if cmd=="memory" or cmd=="mem" then UI.memoryWindow();return end
    if cmd=="lag" or cmd=="lagg" then UI.stallReport(msg:lower():find("last"));return end
    if cmd=="perf" then
        if UI.perf then UI.endPerf()
        elseif msg:lower():find("last") then
            local last=EchoLedgerArchive().perfSample
            say(last and last.report or "No performance sample yet.")
        else UI.startPerf(false) end
        return
    end
    if cmd=="classui" then UI.openPage("Class UI");return end
    if cmd=="experimental" then UI.openPage("Experimental");return end
    if cmd=="snow" then
        local mode=msg:lower():match("^%s*%S+%s+(%S+)")
        if mode~="on" and mode~="off" then UI.openPage("Experimental");return end
        UI.setWeather(mode=="off")
        UI.sync()
        say("Weather density "..tostring(UI.weatherDensity())..". Snow and rain share this setting.")
        return
    end
    if cmd=="hudtools" then UI.openPage("HUD tools");return end
    if cmd=="class" then UI.openPage("Class tools");return end
    if cmd=="pet" then UI.openPage("Pet");return end
    if cmd=="petbar" then UI.openPage("Pet actions");return end
    if cmd=="forms" then UI.openPage("Forms");return end
    if cmd=="plates" then UI.openPage("Nameplates");return end
    if cmd=="" or cmd=="menu" then UI.toggle();return
    elseif cmd=="ui" or cmd=="edit" then UI.toggle("Style");return
    elseif cmd=="tools" or cmd=="tool" then UI.tools(msg:lower():match("^%s*%S+%s+(%w+)"));return
    elseif cmd=="presets" then UI.openPresets();return
    elseif cmd=="dungeons" or cmd=="dungeon" or cmd=="lfg" then UI.toggleDungeons();return
    elseif cmd=="finder" or cmd=="lfd" then UI.nativeFinder();return
    elseif cmd=="group" or cmd=="party" or cmd=="raid" then UI.toggleGroup();return
    elseif cmd=="sort" then UI.sortBags(false);return
    elseif cmd=="priority" or cmd=="prio" then UI.openPriority(msg:lower():find("buffs",1,true)~=nil and not msg:lower():find("debuffs",1,true));return
    elseif cmd=="buffprio" then UI.openPriority(true);return
    elseif cmd=="pins" then UI.openPins();return
    elseif cmd=="bags" then UI.toggleBags();return
    elseif cmd=="chat" then
        if UI.saved then say("Use the Chat tab during preview.");return end
        shared.db.hud.chat.enabled=not shared.db.hud.chat.enabled
        local ok,err=pcall(UI.chatLayout,shared.db.hud.chat)
        if not ok then UI.chatFailed(err) end
        return
    elseif cmd=="bars" then
        UI.enableBars(msg:lower():match("^%s*bars%s+reset%s*$"));return
    elseif cmd=="restore" or cmd=="clean" then UI.original(cmd=="clean");return
    elseif cmd=="lock" or cmd=="unlock" then UI.setLock(cmd=="unlock");return
    elseif cmd=="sound" then
        if InCombatLockdown() then say("Try /ledger sound again after combat.");return end
        if not Sound_GameSystem_RestartSoundSystem then say("Use the Sound menu to reselect System Default.");return end
        local ok=pcall(function()
            SetCVar("Sound_EnableAllSound","1")
            SetCVar("Sound_EnableSFX","1")
            SetCVar("Sound_OutputDriverIndex","0")
            Sound_GameSystem_RestartSoundSystem()
        end)
        say(ok and "Requested sound restart on System Default. Music and volume unchanged." or "Select System Default in the Sound menu and apply.")
        return
    elseif cmd=="home" then
        UI.remember()
        for _,f in ipairs({shared.stats,shared.meter}) do
            local c=f.cfg
            c.x=f==shared.stats and .15 or .84;c.y=f==shared.stats and .25 or .55
            c.scale=1;c.hidden=false;c.mini=false
            if f==shared.meter then c.width=346;c.height=250;f:SetWidth(c.width) end
            visibility(f);place(f)
        end
    elseif cmd=="stats" or cmd=="meter" then
        local f=cmd=="stats" and shared.stats or shared.meter
        f.cfg.hidden=not f.cfg.hidden;visibility(f)
    elseif cmd=="reset" then
        reset()
        if GetTime()<shared.resetUntil then say("Repeat /ledger reset within 4 seconds to clear the meter.") end
    else
        say("/ledger  /  tools  /  group  /  bars  /  chat  •  stats  •  meter  •  home  •  reset  •  sound")
        say("Use /ledger unlock or /ledger lock to control movement. Scroll the title to scale or the list to browse.")
    end
    shared.statsUpdate();shared.refresh()
end

end)
EchoLedgerModule=nil
