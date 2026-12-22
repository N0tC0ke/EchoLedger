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
-- Native panels. Only our own frames are positioned or resized.
do
local driver=CreateFrame("Frame")
local db,stats,meter,refresh,statsUpdate
local UI={fonts={},widgets={}}
local scroll,elapsed,statsClock,resetUntil=0,0,0,0
local modes={"Damage","Healing","Taken","Procs","Threat"}
local colors={{.10,.53,.74},{.07,.59,.42},{.76,.29,.19},{.46,.33,.79},{.78,.53,.12}}
local mint="|cff76ebce"
local gold="|cffffce7d"
local muted="|cff9cafc5"
local function say(s) DEFAULT_CHAT_FRAME:AddMessage(mint.."Echo Ledger|r  "..s) end
local function number(n)
    if n==nil then return "–" end
    if n>=1000000 then return ("%.2fm"):format(n/1000000) end
    if n>=10000 then return ("%.1fk"):format(n/1000) end
    return tostring(math.floor(n+.5))
end
local function pct(n) return n and ("%.1f%%"):format(n) or "–" end
local function timeLabel(n) return ("%d:%02d"):format(math.floor(n/60),math.floor(n%60)) end
local function blank() return {seconds=0,rows={{},{},{},{}},roles={},fights=0} end
local function add(t,key,label,value,hits,extra,kind,icon)
    local r=t[key]
    if not r then
        r={name=label,n=0,hits=0,extra=0,kind=kind,icon=icon}
        t[key]=r
    end
    r.n=r.n+value;r.hits=r.hits+(hits or 0);r.extra=r.extra+(extra or 0)
end
local function merge(dst,src,sign,mode)
    if not src then return end
    dst.seconds=dst.seconds+sign*src.seconds
    dst.fights=dst.fights+sign*src.fights
    for i=1,12 do dst.roles[i]=(dst.roles[i] or 0)+(src.roles[i] or 0)*sign end
    if mode==5 then return end
    for i=mode or 1,mode or 4 do
        local rows=dst.rows[i]
        for key,r in pairs(src.rows[i]) do
            add(rows,key,r.name,sign*r.n,sign*r.hits,sign*r.extra,r.kind,r.icon)
        end
    end
end
local function capture(f,mode)
    local s=blank()
    s.fights=1;s.seconds=math.max(0,(f.stop or GetTime())-f.start)
    for i=1,12 do s.roles[i]=f.roles[i] end
    if not mode or mode==1 then
        for k,v in pairs(f.skills) do
            local icon=v[1]:match("%.([%w_%-]+)$")
            add(s.rows[1],k,k:sub(2),v[2],v[3],v[4],k:sub(1,1)=="P" and "Pet / totem" or "Skill",icon and "Interface\\Icons\\"..icon)
        end
        for id,v in pairs(f.echoes) do
            if v[2]>0 then
                local name,_,icon=GetSpellInfo(id)
                add(s.rows[1],"E"..id,name or ("Echo "..id),v[2],v[3],v[6],"Echo",icon)
            end
        end
    end
    if not mode or mode==2 or mode==3 then
        for k,v in pairs(f.support) do
            local heal=k:sub(1,1)=="H"
            if not mode or mode==(heal and 2 or 3) then
                add(s.rows[heal and 2 or 3],k,k:sub(2),v[2],v[3],v[4],heal and "Healing" or "Incoming")
            end
        end
    end
    if not mode or mode==4 then
        for name,n in pairs(f.procs) do add(s.rows[4],name,name,n,n,0,"Event") end
    end
    return s
end
local baseline
local function segment(f,mode)
    local s=capture(f,mode)
    if baseline then
        merge(s,baseline,-1,mode);s.fights=1
    end
    return s
end
function EchoLedgerRecordMeter(f)
    if not db then return end
    local s=segment(f)
    baseline=nil;local saved=UI.saved or db;saved.last=s;merge(saved.total,s,1)
    elapsed=1
end
local function readSegment(mode)
    local f=EchoLedgerCurrentFight()
    local live=f and not f.stop
    local s=live and segment(f,mode) or nil
    if db.overall then
        if not live then return db.total,false end
        -- Ranking combines historical rows lazily. Threat only needs roles.
        if mode and mode<5 then
            s.seconds=s.seconds+db.total.seconds
            return s,true,db.total
        end
        merge(s,db.total,1,mode)
    end
    return s or db.last or blank(),live
end
local function reset(quick)
    if UI.saved then say("Close the layout preview before resetting combat data.");return end
    if not quick and GetTime()>=resetUntil then
        resetUntil=GetTime()+4;refresh();return
    end
    local f=EchoLedgerCurrentFight()
    baseline=f and not f.stop and capture(f) or nil
    if baseline then baseline.damage=f.damage;baseline.procs=f.procCount end
    db.total=blank();db.last=nil;scroll=0;resetUntil=0
    meter.history=nil;meter.rendered=nil;stats.combatTotals=nil
    say("Meter cleared. Fight history kept.");refresh()
end
local function rect(f,x,y,w,h,r,g,b,a)
    local t=f:CreateTexture(nil,"BACKGROUND")
    t:SetPoint("TOPLEFT",x,-y);t:SetSize(w,h);t:SetTexture(r,g,b,a or 1)
    return t
end
local function fill(f,r,g,b,a)
    local t=f:CreateTexture(nil,"BACKGROUND")
    t:SetAllPoints(f);t:SetTexture(r,g,b,a or 1);return t
end
local fontRoot="Interface\\AddOns\\EchoLedger\\"
local function text(f,x,y,w,align,font)
    local t=f:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    -- Inherit the game font if local Consolas files are unavailable.
    UI.fonts[t]=font or "GameFontHighlightSmall"
    if t.SetFont then
        local bold=font=="GameFontNormal"
        local ok,loaded=pcall(t.SetFont,t,fontRoot..(bold and "consolab.ttf" or "consola.ttf"),13,"")
        if not ok or not loaded then t:SetFontObject(font or "GameFontHighlightSmall") end
    end
    t:SetPoint("TOPLEFT",x,-y);t:SetSize(w,18);t:SetJustifyH(align or "LEFT")
    if t.SetWordWrap then t:SetWordWrap(false) end
    return t
end
-- Keep button hover visual. Only request game help on deliberate Shift-hover.
function UI.buttonHelp()
    return IsShiftKeyDown and IsShiftKeyDown()
end
-- Keep only the current help target. Modifier changes never invoke native clicks.
function UI.clearHelp(b,keepOwner)
    if not keepOwner and UI.helpOwner==b then UI.helpOwner=nil;UI.helpDraw=nil end
    if GameTooltip:IsOwned(b) or (b.helpSource and GameTooltip:IsOwned(b.helpSource)) then GameTooltip:Hide() end
    b.helpSource=nil
end
function UI.leaveButton(b)
    UI.hover(b,false);UI.clearHelp(b)
end
function UI.helpEnter(b,draw)
    UI.helpOwner=b;UI.helpDraw=draw
    UI.helpShown=not not UI.buttonHelp()
    if UI.helpShown then draw(b) end
end
function UI.helpModifier()
    local b=UI.helpOwner
    if not b then return end
    if (b.IsVisible and not b:IsVisible()) or (b.IsMouseOver and not b:IsMouseOver()) then
        UI.clearHelp(b);return
    end
    local down=not not UI.buttonHelp()
    if down==UI.helpShown then return end
    UI.helpShown=down
    if down then UI.helpDraw(b) else UI.clearHelp(b,true) end
end
local function showButtonTip(b)
    if not b.tip or not UI.buttonHelp() then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    GameTooltip:SetText(b.tip)
    if b.hint then GameTooltip:AddLine(b.hint,.72,.82,.92,true) end
    GameTooltip:Show()
end
UI.buttons={}
function UI.paintLabel(b)
    local label=b.caption
    local color=UI.buttonColor
    if color and label~="" and not b.keepColor then
        label=color..label:gsub("^|c%x%x%x%x%x%x%x%x","").."|r"
    end
    b.label:SetText(label)
end
local function caption(b,label,tip,hint)
    if b.caption==label and b.tip==tip and b.hint==hint then return end
    b.caption=label;b.tip=tip;b.hint=hint
    UI.buttons[b]=true
    UI.paintLabel(b)
    if GameTooltip:IsOwned(b) then showButtonTip(b) end
end
-- A single short-lived list for hover transitions, with no idle button scripts.
do
    local active={}
    local function draw(b,value)
        b.hoverValue=value
        b.hoverWash:SetAlpha(value)
        b.hoverLine:SetAlpha(b.hoverIdle+(1-b.hoverIdle)*value)
    end
    function UI.hover(b,over,immediate)
        if not b.hoverLine then return end
        local target=over and (not b.IsEnabled or b:IsEnabled()==true or b:IsEnabled()==1) and 1 or 0
        local h=db and db.hud
        local ms=h and h.animations and h.hoverFade or 0
        if immediate or ms==0 or target==b.hoverValue then
            active[b]=nil;draw(b,target);return
        end
        b.hoverFrom=b.hoverValue;b.hoverGoal=target;b.hoverTime=0
        b.hoverDuration=ms*.001*(over and 1 or 1.35)
        active[b]=true
    end
    function UI.hoverTick(dt)
        if not next(active) then return end
        for b in pairs(active) do
            b.hoverTime=b.hoverTime+dt
            local t=math.min(1,b.hoverTime/b.hoverDuration)
            if t==1 then draw(b,b.hoverGoal);active[b]=nil
            else draw(b,b.hoverFrom+(b.hoverGoal-b.hoverFrom)*t*t*(3-2*t)) end
        end
    end
    function UI.highlight(b,line,wash)
        b.hoverIdle=line and .37 or 0
        if not line then
            line=b:CreateTexture(nil,"OVERLAY")
            line:SetPoint("BOTTOMLEFT",1,0);line:SetPoint("BOTTOMRIGHT",-1,0)
            line:SetHeight(1);line:SetTexture(.43,.82,1,.95)
        end
        if not wash then
            wash=b:CreateTexture(nil,"OVERLAY")
            wash:SetAllPoints(b);wash:SetTexture(.28,.78,.94,.13)
        end
        b.hoverLine=line;b.hoverWash=wash
        draw(b,0)
        if b.HookScript then
            b:HookScript("OnHide",function(self) UI.hover(self,false,true);if UI.helpOwner==self then UI.clearHelp(self) end end)
        end
    end
end
local function button(f,x,y,w,action,right,plain)
    local b=CreateFrame("Button",nil,f)
    b:SetSize(w,22)
    if right then b:SetPoint("TOPRIGHT",-x,-y) else b:SetPoint("TOPLEFT",x,-y) end
    b.label=text(b,0,2,w,"CENTER","GameFontNormal")
    if not plain then UI.highlight(b) end
    b:SetScript("OnEnter",function(self) UI.hover(self,true);UI.helpEnter(self,showButtonTip) end)
    b:SetScript("OnLeave",UI.leaveButton)
    b:SetScript("OnClick",action)
    return b
end
local function pos(f)
    local s=f:GetScale()
    local x,y=f:GetCenter()
    if x then
        f.cfg.x=x*s/UIParent:GetWidth()
        f.cfg.y=1-(y+f:GetHeight()/2)*s/UIParent:GetHeight()
    end
end
local function place(f)
    local c=f.cfg
    f:SetScale(c.scale or 1)
    f:ClearAllPoints()
    f:SetPoint("TOP",UIParent,"TOPLEFT",c.x*UIParent:GetWidth()/f:GetScale(),-c.y*UIParent:GetHeight()/f:GetScale())
end
local function zoom(f,value)
    UI.remember()
    f.cfg.scale=math.max(f==meter and .5 or .7,math.min(1.6,math.floor(value*100+.5)/100))
    place(f)
    if f==meter then refresh() end
    UI.sync()
end
local function visibility(f)
    if f.cfg.hidden then
        f:Hide();f.rendered=nil;f.history=nil;f.combatTotals=nil
    else f:Show() end
    if f.cfg.mini then f.body:Hide() else f.body:Show() end
    for _,edge in pairs(f.edges or {}) do if f.cfg.mini then edge:Hide() else edge:Show() end end
    if f==meter and f.SetMinResize then f:SetMinResize(320,f.cfg.mini and 28 or 170) end
    f:SetHeight(f.cfg.mini and 28 or f.cfg.height)
    for _,tab in ipairs(f.tabs or {}) do
        if f.cfg.mini then tab:Hide() else tab:Show() end
    end
    if f.padlock then
        caption(f.padlock,UI.unlocked and gold.."Lock" or mint.."Unlock","Move all Echo Ledger panels","Unlock to drag panels. Combat locks them again.")
        if f.cfg.mini or UI.saved then f.padlock:Hide() else f.padlock:Show() end
    end
    caption(f.toggle,mint..(f.cfg.mini and "+" or "-"),f.cfg.mini and "Expand" or "Minimize")
end
local function panel(name,key,w,h,x,y)
    local c=db[key] or {width=w,height=h,x=x,y=y}
    db[key]=c
    local f=CreateFrame("Frame",name,UIParent)
    f.cfg=c;f:SetFrameStrata("MEDIUM");f:SetSize(c.width,c.height)
    f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true)
    f.bg=fill(f,.035,.055,.085,.94)
    f.head=CreateFrame("Frame",nil,f);f.head:SetPoint("TOPLEFT");f.head:SetPoint("TOPRIGHT");f.head:SetHeight(28)
    f.head.bg=fill(f.head,.075,.113,.164);f.stripe=rect(f.head,0,0,3,28,.32,.88,.75)
    f.head:EnableMouse(true);f.head:RegisterForDrag("LeftButton");f.head:EnableMouseWheel(true)
    UI.bindSelect(f,key);UI.bindSelect(f.head,key)
    f.head:SetScript("OnDragStart",function() UI.startMove(f) end)
    f.head:SetScript("OnDragStop",function() UI.finishMove(f) end)
    f.head:SetScript("OnMouseWheel",function(_,d)
        zoom(f,(f.cfg.scale or 1)+d*.05)
    end)
    f.body=CreateFrame("Frame",nil,f)
    f.body:SetPoint("TOPLEFT",0,-28);f.body:SetPoint("BOTTOMRIGHT")
    f.toggle=button(f.head,4,3,24,function() UI.remember();f.cfg.mini=not f.cfg.mini;visibility(f);place(f);refresh();statsUpdate() end,true)
    if key=="stats" then f.padlock=button(f.head,105,3,54,function() UI.setLock(not UI.unlocked) end) end
    place(f);visibility(f)
    return f
end
local function glass(f,title)
    f.title=text(f.head,11,5,105,nil,"GameFontNormal");f.title:SetText(mint..title)
end
local pageNames
function UI.talentWindow()
    if ToggleTalentFrame then ToggleTalentFrame()
    elseif TalentMicroButton then TalentMicroButton:Click() end
end
function UI.gameWindow()
    if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame)
    elseif GameMenuFrame and ShowUIPanel then ShowUIPanel(GameMenuFrame)
    elseif ToggleGameMenu then ToggleGameMenu() end
end
local function buildStats()
    stats=panel("EchoLedgerStats","stats",274,182,.15,.25)

    glass(stats,"Character")
    stats.title:SetWidth(93)
    if stats.title.SetWordWrap then stats.title:SetWordWrap(false) end
    stats.energy=text(stats.head,106,5,48,"RIGHT")
    stats.page=button(stats.head,30,3,84,function()
        UI.remember();db.page=db.page%#pageNames()+1;statsUpdate();UI.sync()
    end,true)
    stats.talents=button(stats.body,0,0,124,UI.talentWindow)
    stats.talents:ClearAllPoints();stats.talents:SetPoint("BOTTOMLEFT",6,3)
    fill(stats.talents,.08,.17,.23,.96)
    caption(stats.talents,mint.."Talents","Open talents")
    stats.game=button(stats.body,0,0,124,UI.gameWindow)
    stats.game:ClearAllPoints();stats.game:SetPoint("BOTTOMRIGHT",-6,3)
    fill(stats.game,.08,.13,.19,.96)
    caption(stats.game,gold.."Game menu","Open the Escape menu")
    stats.tiles={}
    for i=1,2 do
        local y=5+(i-1)*24
        local back=rect(stats.body,6,y,262,21,.09,.13,.18)
        local bar=rect(stats.body,6,y,262,21,0,0,0)
        bar:SetDrawLayer("BORDER")
        stats.tiles[i]={text(stats.body,12,y+1,60,nil,"GameFontNormal"),
            text(stats.body,73,y+1,138,"RIGHT","GameFontNormal"),
            back=back,bar=bar,percent=text(stats.body,214,y+1,47,"RIGHT")}
    end
    for i=3,10 do
        local x=9+((i-1)%2)*133
        local y=55+math.floor((i-3)/2)*24
        local back=rect(stats.body,5,y-2,264,22,.075,.115,.16)
        stats.tiles[i]={text(stats.body,x,y,67),text(stats.body,x+69,y,54,"RIGHT"),back=back}
    end
end
local resources={
    [0]={"Mana",.08,.33,.72},[1]={"Rage",.65,.15,.12},[2]={"Focus",.65,.32,.09},
    [3]={"Energy",.62,.45,.04},[6]={"Runic",.02,.45,.61}
}
local generic={"Power",.37,.27,.68}
local function setLabel(label,value)
    if label.ledgerText~=value then label:SetText(value);label.ledgerText=value end
end
local function gauge(pair,name,current,maximum,r,g,b)
    local fraction=maximum>0 and math.min(1,math.max(0,current/maximum)) or 0
    setLabel(pair[1],name)
    setLabel(pair[2],current.." / "..maximum)
    setLabel(pair.percent,maximum>0 and (math.floor(100*fraction+.5).."%") or "–")
    if fraction>0 and (stats.cfg.vitals or stats.cfg.layout==4) then
        pair.bar:SetWidth((pair.span or 262)*fraction)
        UI.vitalPaint(stats.body,pair.bar,"stats",pair==stats.tiles[1] and 1 or 2,fraction,pair.span or 262,r,g,b)
        pair.bar:Show()
    else pair.bar:Hide();UI.hideVital(pair.bar) end
end
local function percent(fn,i) if fn then if i then return pct(fn(i)) end return pct(fn()) end return "–" end
pageNames=function()
    return {select(2,UnitClass("player"))=="ROGUE" and "Melee" or "Offense","Defense","Attributes",
        "Magic","Weapons","Recovery","Combat","Resists",UI.class=="SHAMAN" and "Totems" or "Class"}
end
local function statsLayout()
    local c=stats.cfg
    local cols=({2,1,4,2})[c.layout]
    local width=cols==4 and 540 or 274
    local vitals=c.vitals or c.layout==4
    local rows=c.layout==4 and 0 or 8/cols
    c.width=width;c.height=28+(vitals and 50 or 0)+rows*c.spacing+32
    stats:SetWidth(width)
    local function pin(t,x,y,w)
        t:ClearAllPoints();t:SetPoint("TOPLEFT",x,-y);t:SetWidth(w)
    end
    for i=1,2 do
        local pair=stats.tiles[i];local y=5+(i-1)*24
        pair.span=width-12
        pin(pair.back,6,y,pair.span);pin(pair.bar,6,y,1)
        pin(pair[2],73,y+1,width-(c.percent and 136 or 86))
        pin(pair.percent,width-60,y+1,47)
        for _,t in ipairs({pair[1],pair[2],pair.back,pair.bar,pair.percent}) do
            if vitals and (t~=pair.percent or c.percent) and (t~=pair.back or not UI.minimal(c)) then t:Show() else t:Hide() end
        end
    end
    for i=3,10 do
        local pair=stats.tiles[i]
        local w=(width-8)/cols
        local x=9+((i-3)%cols)*w
        local y=(vitals and 55 or 5)+math.floor((i-3)/cols)*c.spacing
        pin(pair[1],x,y,w-65);pin(pair[2],x+w-64,y,54)
        pin(pair.back,x-4,y-1,w-2);pair.back:SetHeight(c.spacing-1)
        if rows>0 then
            pair[1]:Show();pair[2]:Show()
            if c.stripes and not UI.minimal(c) and math.floor((i-3)/cols)%2==0 then pair.back:Show() else pair.back:Hide() end
        else pair[1]:Hide();pair[2]:Hide();pair.back:Hide() end
    end
end
local function optional(fn,...)
    if type(fn)~="function" then return nil end
    return (fn(...))
end
-- The character combat page only needs four totals, even after thousands
-- of fights. Never materialize the meter rows for a summary.
local function combatTotals(s)
    if not s then return 0,0,0,0 end
    local totals=stats.combatTotals
    if not totals or totals.source~=s or totals.fights~=s.fights then
        totals={source=s,fights=s.fights}
        for i=1,4 do
            local sum=0
            for _,r in pairs(s.rows[i]) do sum=sum+r.n end
            totals[i]=sum
        end
        stats.combatTotals=totals
    end
    return totals[1],totals[2],totals[3],totals[4]
end
local function combatStats(tile)
    local f=EchoLedgerCurrentFight()
    local live=f and not f.stop
    local saved=db.overall and db.total or (not live and db.last)
    local damage,heal,taken,procs=combatTotals(saved)
    local seconds=saved and saved.seconds or 0
    local function role(i)
        local before=live and baseline and baseline.roles[i] or 0
        return (saved and saved.roles[i] or 0)+(live and f.roles[i] or 0)-before
    end
    if live then
        damage=damage+f.damage-(baseline and baseline.damage or 0)
        heal=heal+f.roles[8]-(baseline and baseline.roles[8] or 0)
        taken=taken+f.roles[1]-(baseline and baseline.roles[1] or 0)
        procs=procs+f.procCount-(baseline and baseline.procs or 0)
        seconds=seconds+math.max(0,GetTime()-f.start)-(baseline and baseline.seconds or 0)
    end
    local duration=math.max(1,seconds)
    tile("DPS",number(damage/duration));tile("HPS",number(heal/duration))
    tile("Taken/s",number(taken/duration));tile("Procs",number(procs))
    tile("Dodges",number(role(5)));tile("Parries",number(role(6)))
    tile("Absorbed",number(role(4)));tile("Duration",timeLabel(seconds))
end
local function moreStats(tile)
    if db.page==4 then
        for i,k in ipairs({"Holy","Fire","Nature","Frost","Shadow","Arcane"}) do
            tile(k,number(optional(GetSpellBonusDamage,i+1)))
        end
        tile("S. crit",pct(optional(GetSpellCritChance,4)))
        tile("Healing",number(optional(GetSpellBonusHealing)))
    elseif db.page==5 then

        local main,off
        if UnitAttackSpeed then main,off=UnitAttackSpeed("player") end
        local function speed(n) return n and ("%.2fs"):format(n) or "–" end
        local lo,hi,ol,oh
        if UnitDamage then lo,hi,ol,oh=UnitDamage("player") end
        tile("Main",speed(main));tile("Offhand",speed(off))
        tile("MH avg",number(lo and hi and (lo+hi)/2 or nil));tile("OH avg",number(ol and oh and (ol+oh)/2 or nil))
        tile("Crit",pct(optional(GetCritChance)));tile("Haste",pct(optional(GetCombatRatingBonus,CR_HASTE_MELEE or 18)))
        tile("Hit",pct(optional(GetCombatRatingBonus,CR_HIT_MELEE or 6)));tile("Expert.",number(optional(GetExpertise)))
    elseif db.page==6 then
        local regen,casting
        if GetManaRegen and UnitPowerType("player")==0 then regen,casting=GetManaRegen() end
        tile("MP5",number(regen and regen*5));tile("Cast MP5",number(casting and casting*5))
        tile("HP lost",number(math.max(0,UnitHealthMax("player")-UnitHealth("player"))))
        tile("Pwr lost",number(math.max(0,UnitPowerMax("player")-UnitPower("player"))))
        tile("Spirit",number(select(2,UnitStat("player",5))))
        tile("Intellect",number(select(2,UnitStat("player",4))))
        tile("Healing",number(optional(GetSpellBonusHealing)))
        tile("Speed",pct(GetUnitSpeed and GetUnitSpeed("player")/7*100 or nil))
    elseif db.page==7 then
        combatStats(tile)
    elseif db.page==8 then
        for i,k in ipairs({"Holy","Fire","Nature","Frost","Shadow","Arcane"}) do tile(k,number(select(2,UnitResistance("player",i)))) end
        tile("Armor",number(select(2,UnitArmor("player"))));tile("Dodge",pct(optional(GetDodgeChance)))
    else
        if UI.class~="SHAMAN" then
            local pet=UnitExists("pet")
            local res=resources[UnitPowerType("player")] or generic
            tile(res[1],number(UnitPower("player")));tile("Max",number(UnitPowerMax("player")))
            tile("Form",UI.formName() or "–")
            if UI.class=="DEATHKNIGHT" and GetRuneCooldown then
                local n=0
                for i=1,6 do if select(3,GetRuneCooldown(i)) then n=n+1 end end
                tile("Runes",n.."/6")
            elseif UI.class=="WARLOCK" then tile("Shards",number(optional(GetItemCount,6265)))
            elseif UI.class=="HUNTER" then tile("Mood",({"Unhappy","Content","Happy"})[optional(GetPetHappiness)] or "–")
            else tile("Combo",(UI.class=="ROGUE" or UI.class=="DRUID") and number(optional(GetComboPoints,"player","target")) or "–") end
            tile("Pet HP",pet and number(UnitHealth("pet")) or "–")
            tile("Pet pwr",pet and number(UnitPower("pet")) or "–")
            tile("Pet max",pet and number(UnitHealthMax("pet")) or "–")
            tile("Pet lvl",pet and number(UnitLevel("pet")) or "–")
            return
        end
        local now,active=GetTime(),0
        for i,k in ipairs({"Fire","Earth","Water","Air"}) do
            local up,name,start,duration
            if GetTotemInfo then up,name,start,duration=GetTotemInfo(i) end
            local left=up and math.max(0,math.ceil(start+duration-now)) or 0
            if left>0 then active=active+1 end
            tile(k,left>0 and left.."s" or "–")
        end
        tile("Active",active.."/4");tile("Nature",number(optional(GetSpellBonusDamage,4)))
        tile("Healing",number(optional(GetSpellBonusHealing)));tile("Mana",number(UnitPower("player")))
    end
end

local function drawStats()
    local hp=UnitHealth("player")
    local power=UnitPower("player")
    local kind=UnitPowerType("player")
    local resource=resources[kind] or generic
    local level=UnitLevel("player")
    local identity=(level and level>0 and gold..level.."|r " or "")..mint..(UnitName("player") or "Player")
    setLabel(stats.title,stats.cfg.mini and mint.."HP "..number(hp) or identity)
    local rogue=select(2,UnitClass("player"))=="ROGUE"
    setLabel(stats.energy,stats.cfg.mini and gold..number(power) or "")
    local names=pageNames()
    caption(stats.page,gold..names[db.page],names[db.page],"Show "..names[db.page%#names+1])
    if stats.cfg.mini then return end
    local maxHP=UnitHealthMax("player")
    local testHP,testPower=UI.vitalDemo("stats")
    if testHP then hp=math.floor(testHP*maxHP);power=math.floor(testPower*UnitPowerMax("player")) end
    UI.previewTag(stats,testHP or stats.cfg.ghost)

    local health=UI.tint(db.hud.healthTint)
    local powerTint=UI.tint(db.hud.powerTint)
    gauge(stats.tiles[1],"Health",hp,maxHP,health and health[3]*.54 or .04,
        health and health[4]*.54 or .46,health and health[5]*.54 or .24)
    gauge(stats.tiles[2],resource[1],power,UnitPowerMax("player"),powerTint and powerTint[3]*.54 or resource[2],
        powerTint and powerTint[4]*.54 or resource[3],powerTint and powerTint[5]*.54 or resource[4])
    local n=2
    local function tile(name,v)
        n=n+1
        local slot=UI.slot(n-2,name)
        if not slot then return end
        local pair=stats.tiles[slot+2]
        pair.used=true;setLabel(pair[1],muted..name);setLabel(pair[2],v)
    end
    if db.page>3 then moreStats(tile);return end
    if db.page==1 then
        local base,pos,neg=UnitAttackPower("player")
        tile("Attack",number(base+pos+neg));tile("Crit",percent(GetCritChance))
        if rogue or UI.class=="WARRIOR" or UI.class=="DEATHKNIGHT" or UI.class=="HUNTER" or UI.class=="DRUID" and kind~=0 then
            if UI.class=="HUNTER" then
                local base,buff,debuff=0,0,0
                if UnitRangedAttackPower then base,buff,debuff=UnitRangedAttackPower("player") end
                tile("Ranged",number((base or 0)+(buff or 0)+(debuff or 0)))
                tile("R. crit",percent(GetRangedCritChance))
                tile("Pet HP",UnitExists("pet") and number(UnitHealth("pet")) or "–")
                tile("Agility",number(select(2,UnitStat("player",2))))
                tile("Haste",percent(GetCombatRatingBonus,CR_HASTE_RANGED or 19))
                tile("Hit",percent(GetCombatRatingBonus,CR_HIT_RANGED or 7));return
            end
            if rogue or UI.class=="DRUID" then tile("Combo",number(optional(GetComboPoints,"player","target")))
            else tile("Strength",number(select(2,UnitStat("player",1)))) end
            tile("Agility",number(select(2,UnitStat("player",2))))
            tile("Dodge",percent(GetDodgeChance));tile("Parry",percent(GetParryChance))
            tile("Haste",percent(GetCombatRatingBonus,CR_HASTE_MELEE or 18))
            tile("Hit",percent(GetCombatRatingBonus,CR_HIT_MELEE or 6))
            return
        end
        local schools=UI.schools[UI.class] or UI.schools.SHAMAN
        for _,id in ipairs(schools) do tile(UI.schoolNames[id],number(GetSpellBonusDamage(id))) end
        tile("Healing",number(GetSpellBonusHealing()))
        tile("S. haste",percent(GetCombatRatingBonus,CR_HASTE_SPELL or 20))
        tile("S. hit",percent(GetCombatRatingBonus,CR_HIT_SPELL or 8))
    elseif db.page==2 then
        tile("Armor",number(select(2,UnitArmor("player"))));tile("Dodge",percent(GetDodgeChance))
        tile("Parry",percent(GetParryChance));tile("Block",percent(GetBlockChance))
        tile("Fire res",number(select(2,UnitResistance("player",2))))
        tile("Frost res",number(select(2,UnitResistance("player",4))))
        tile("HP max",number(UnitHealthMax("player")));tile("Max pwr",number(UnitPowerMax("player")))
    else
        for i,k in ipairs({"Strength","Agility","Stamina","Intellect","Spirit"}) do tile(k,number(select(2,UnitStat("player",i)))) end
        tile("Level",number(UnitLevel("player")))
        local _,_,_,_,stacks=EchoLedgerHUDValues()
        tile("Echoes",number(stacks));tile("Talents",number(GetUnspentTalentPoints and GetUnspentTalentPoints(false,false,GetActiveTalentGroup and GetActiveTalentGroup() or 1)))
    end
end

statsUpdate=function()
    if not stats or stats.cfg.hidden then return end
    if type(db.page)~="number" or db.page<1 or db.page>9 or db.page%1~=0 then db.page=1 end
    drawStats()
    if stats.cfg.mini then return end
    for i=3,10 do
        local pair=stats.tiles[i]
        if not pair.used then setLabel(pair[1],"");setLabel(pair[2],"") end
        pair.used=nil
    end
end
local meterFallback={
    "Interface\\Icons\\INV_Misc_QuestionMark","Interface\\Icons\\Spell_Nature_HealingWaveGreater",
    "Interface\\Icons\\Ability_Warrior_DefensiveStance","Interface\\Icons\\Spell_Nature_Lightning"
}
local function clearMeterTip(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end
local function tooltip(row)
    local r=row.data
    if not r then return end
    GameTooltip:SetOwner(row,"ANCHOR_LEFT")
    GameTooltip:SetText(r.name)
    GameTooltip:AddLine((r.kind or "Source").."  •  "..r.hits.." events",.65,.83,1)
    GameTooltip:AddLine(("Total  %d"):format(r.n),1,1,1)
    if r.kind=="Healing" then
        local raw=r.n+r.extra
        GameTooltip:AddLine(("Raw healing  %d   Overheal  %d"):format(raw,r.extra),.75,.82,.9)
        GameTooltip:AddLine("Effective  "..pct(100*r.n/math.max(1,raw)).."   Average  "..number(r.n/math.max(1,r.hits)),.45,1,.75)
    elseif r.extra>0 then
        local label=r.kind=="Echo" and "Ticks" or "Critical hits"
        GameTooltip:AddLine(label.."  "..r.extra)
    end
    GameTooltip:Show()
end
local function arrangeRows(f)
    f.layoutVersion=(f.layoutVersion or 0)+1
    local compact=f.cfg.compact
    local step=compact and 15 or 23
    local height=compact and 14 or 21
    f.step=step
    for i,row in ipairs(f.rows) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT",7,-20-(i-1)*step)
        row:SetHeight(height)
        row.bar:ClearAllPoints()
        row.bar:SetPoint(f.cfg.barStyle==2 and "BOTTOMLEFT" or "LEFT",0,0)
        row.bar:SetHeight(f.cfg.barStyle==2 and 2 or f.cfg.barStyle==3 and math.floor(height*.55) or height)
        row.icon:SetSize(height-2,height-2)
        row.name:ClearAllPoints();row.name:SetPoint("LEFT",height+5,0)
    end
end
-- Native sizing keeps the opposite edge fixed even when the frame is scaled.
function UI.resizeEdges(f,begin,finish)
    f.edges={}
    local function edge(dir,a,x,y,b,u,v)
        local button=CreateFrame("Button",nil,f)
        f.edges[dir]=button
        button:SetFrameLevel(f:GetFrameLevel()+12)
        button:SetPoint(a,f,a,x,y)
        if b then
            button:SetPoint(b,f,b,u,v)
            if dir=="LEFT" or dir=="RIGHT" then button:SetWidth(6) else button:SetHeight(5) end
        else
            button:SetSize(11,11)
        end
        local light=fill(button,.32,.94,.81,.65);light:Hide()
        button:SetScript("OnEnter",function() light:Show() end)
        button:SetScript("OnLeave",function() light:Hide() end)
        button:SetScript("OnMouseDown",function(_,key)
            if key=="LeftButton" and not f.sizing and not f.moving and not UI.moving then begin(dir) end
        end)
        button:SetScript("OnMouseUp",function(_,key)
            if key=="LeftButton" and f.sizing then finish() end
        end)
        button:SetScript("OnHide",function()
            light:Hide()
            if f.sizing==dir then finish() end
        end)
    end
    edge("TOP","TOPLEFT",11,0,"TOPRIGHT",-11,0)
    edge("BOTTOM","BOTTOMLEFT",11,0,"BOTTOMRIGHT",-11,0)
    edge("LEFT","TOPLEFT",0,-11,"BOTTOMLEFT",0,11)
    edge("RIGHT","TOPRIGHT",0,-11,"BOTTOMRIGHT",0,11)
    for _,dir in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do edge(dir,dir,0,0) end
    f.grip=f.edges.BOTTOMRIGHT
    for i=0,2 do
        for j=0,2-i do
            local dot=rect(f.grip,7-i*3,7-j*3,2,2,.56,.81,.9,.95)
            dot:SetDrawLayer("ARTWORK")
        end
    end
end
do
-- 128px glyphs. One shared atlas, one quad per control.
local cells={cog=0,help=1,close=2,reset=3,minus=4,plus=5}
local fallback={cog="*",help="?",close="X",reset="R",minus="-",plus="+"}
local function symbol(b,kind)
    local base=kind=="help" and {1,.82,.39} or {.65,.82,.91}
    local over=(kind=="close" or kind=="reset") and {1,.44,.38} or {.43,1,.83}
    local cell=cells[kind]
    local x,y=cell%4,math.floor(cell/4)
    local t=b:CreateTexture(nil,"ARTWORK")
    local size=cell<2 and 21 or 18
    t:SetSize(size,size);t:SetPoint("CENTER")
    local loaded=t:SetTexture("Interface\\AddOns\\EchoLedger\\Controls")
    t:SetTexCoord(x/4,(x+1)/4,y/2,(y+1)/2)
    if loaded==false or (t.GetTexture and not t:GetTexture()) then
        t:Hide();caption(b,fallback[kind],b.tip,b.hint)
    end
    b.glyph=t
    local light=fill(b,.13,.31,.36,.48)
    UI.highlight(b,nil,light)
    local function tint(rgb)
        t:SetVertexColor(rgb[1],rgb[2],rgb[3],1)
    end
    tint(base)
    b:SetScript("OnEnter",function(self)
        tint(over);UI.hover(self,true);UI.helpEnter(self,showButtonTip)
    end)
    b:SetScript("OnLeave",function(self)
        tint(base);UI.leaveButton(self)
    end)
    b:SetScript("OnHide",function() tint(base);UI.hover(b,false,true);UI.clearHelp(b) end)
    return b
end
function UI.iconButton(parent,x,y,w,kind,fn,tip,hint)
    local b=button(parent,x,y,w,fn,true,true)
    caption(b,"",tip,hint)
    return symbol(b,kind)
end
function UI.cog(parent,x,y,section)
    return UI.iconButton(parent,x,y,24,"cog",function() UI.openPage(section) end,section.." settings","Open this module in Echo Ledger.")
end
local guidePages={
    {"Pins","Open Pins to filter items. Done returns to the bag.",
        {"Left-click","Toggle every copy of this item"},
        {"Right-click","Toggle its whole item type"},
        {"Shift + left-click","Clear the item exception"},
        {"Shift + right-click","Reset the type to its default"},
        {"Hover an item","See its type and pin status"},
        {"Fav","View pins hidden from Main"},
        {"New pickups","Inherit your saved pin rules"},
        {"Item exceptions","Take priority over type rules"}},
    {"Bags","Display order changes the view. Sort moves items.",
        {"Order button","Cycle display order"},
        {"Right-click order","Show newest pickups first"},
        {"Click Auto / Sort","Sort carried items now"},
        {"Right-click sort","Toggle sorting on open"},
        {"Slots","See actual bag positions"},
        {"Wheel over items","Change pages"},
        {"Wheel over header","Zoom the bag window"},
        {"Drag an edge","Resize the inventory"}},
    {"Meter","Quick reset clears totals and keeps fight history.",
        {"Right-click tab","Switch overall / one fight"},
        {"Hover a source","Inspect the breakdown"},
        {"Wheel over rows","Browse more sources"},
        {"Arrow beside gear","Reset all tabs immediately"},
        {"Click scale %","Return to 100%"},
        {"Compact / Standard","Change row density"},
        {"Drag an edge","Resize the meter"},
        {"Gear","Open meter settings"}},
    {"Layout","Use Apply to save your layout or Cancel to revert.",
        {"/ledger","Open the module menu"},
        {"Click a HUD panel","Edit it while in the editor"},
        {"Unlock / Lock","Move panels or resume clicks"},
        {"Alt + drag","Skip snapping on release"},
        {"Drag buff edges","Wrap icons inside the box"},
        {"/ledger tools","Drag utilities onto a bar"},
        {"/ledger group","Open the party and raid menu"},
        {"/ledger home","Recover meter and character"}},
    {"Scale","Open /ledger for the teal diagonal arrows.",
        {"Click the arrows","Open the scale slider"},
        {"Drag the slider","Preview the new size"},
        {"Scroll the arrows","Change by 5%"},
        {"Shift + scroll","Change by 1%"},
        {"Right-click arrows","Reset to 100%"},
        {"Right-click bag %","Open slider during play"},
        {"Right-click DPS %","Open slider during play"},
        {"Apply / Cancel","Save or discard editor changes"}}
}
local function makeGuide(owner)
    local g=CreateFrame("Frame",nil,owner)
    g:SetFrameStrata("DIALOG");g:SetFrameLevel(owner:GetFrameLevel()+50)
    g:SetSize(418,314);g:SetClampedToScreen(true);g:EnableMouse(true)
    fill(g,.019,.035,.057,.99)
    rect(g,0,0,418,2,.34,.86,.75)
    local function label(p,x,y,w,s)
        local t=text(p,x,y,w,"LEFT","GameFontNormal")
        UI.fonts[t]=nil;t:SetText(s or "");return t
    end
    label(g,14,10,360,mint.."ECHO LEDGER|r   /   Shortcuts")
    g.close=UI.iconButton(g,9,8,24,"close",function() g:Hide() end,"Close shortcuts")
    g.tabs={};g.rows={}
    for i,page in ipairs(guidePages) do
        local tab=button(g,12+(i-1)*79,39,76,function() g:selectPage(i) end,false,true)
        tab.bg=fill(tab,.06,.10,.14,1);UI.fonts[tab.label]=nil
        caption(tab,page[1],page[1].." shortcuts");g.tabs[i]=tab
    end
    g.note=label(g,14,69,392,"")
    for i=1,8 do
        local y=94+(i-1)*26
        if i%2==1 then rect(g,11,y,396,25,.045,.077,.11,1) end
        g.rows[i]={label(g,18,y+3,151),label(g,171,y+3,234)}
    end
    function g:selectPage(i)
        self.page=i
        local page=guidePages[i]
        self.note:SetText(muted..page[2])
        for j,t in ipairs(self.tabs) do
            t.bg:SetTexture(.06,i==j and .26 or .10,i==j and .27 or .14,1)
            caption(t,(i==j and mint or muted)..guidePages[j][1],guidePages[j][1].." shortcuts")
        end
        for j,pair in ipairs(self.rows) do
            local row=page[j+2]
            pair[1]:SetText(gold..row[1]);pair[2]:SetText(row[2])
        end
    end
    if owner.HookScript then owner:HookScript("OnHide",function() g:Hide() end) end
    return g
end
function UI.helpButton(owner,parent,x,y,page)
    local b
    b=UI.iconButton(parent,x,y,24,"help",function()
        if owner.guide and owner.guide:IsShown() then owner.guide:Hide();return end
        if UI.shortcutGuide then UI.shortcutGuide:Hide() end
        local g=owner.guide or makeGuide(owner)
        owner.guide=g;UI.shortcutGuide=g
        if owner.GetEffectiveScale and UIParent.GetEffectiveScale then
            local fit=math.min(1,UIParent:GetWidth()/426,UIParent:GetHeight()/322)
            g:SetScale(fit*UIParent:GetEffectiveScale()/owner:GetEffectiveScale())
        end
        g:ClearAllPoints();g:SetPoint("TOP",b,"BOTTOM",0,-4)
        g:selectPage(page);g:Show()
    end,"Shortcut guide","Click for pin, bag, meter and layout controls.")
    return b
end
end
local function buildMeter()
    meter=panel("EchoLedgerMeter","meter",346,250,.84,.55)
    local f=meter
    glass(f,"Combat")
    local b=f.body
    f.settings=UI.cog(b,0,0,"Meter")
    f.settings:ClearAllPoints();f.settings:SetPoint("BOTTOMRIGHT",-94,0)
    f.quickReset=UI.iconButton(b,0,0,24,"reset",function() reset(true) end,
        "Quick reset","One click clears all meter tabs. Archived fights are kept.")
    f.quickReset:ClearAllPoints();f.quickReset:SetPoint("BOTTOMRIGHT",-120,0)
    f.tabs={}
    for i,name in ipairs(modes) do
        local t=button(f.head,0,2,60,function(_,mouse)
            if mouse=="RightButton" then db.overall=not db.overall else db.mode=i end
            scroll=0;refresh()
        end)
        t:RegisterForClicks("LeftButtonUp","RightButtonUp")
        t:RegisterForDrag("LeftButton")
        t:SetScript("OnDragStart",function() UI.startMove(f) end)
        t:SetScript("OnDragStop",function() UI.finishMove(f) end)
        UI.bindSelect(t,"meter")
        f.tabs[i]=t
        t.selected=fill(t,.12,.34,.36,.78)
        t.line=rect(t,0,21,60,2,.38,.96,.80)
    end
    f.summary=text(b,9,0,300)
    local function tool(x,w,action,right,kind,tip,hint)
        local t=kind and UI.iconButton(b,0,0,w,kind,action,tip,hint) or button(b,0,0,w,action)
        t:ClearAllPoints()
        t:SetPoint(right and "BOTTOMRIGHT" or "BOTTOMLEFT",x,0)
        return t
    end
    f.down=tool(4,22,function() zoom(f,f:GetScale()-.05) end,false,"minus","Scale down","Reduce meter size by 5%")
    f.size=tool(26,42,function() zoom(f,1) end)
    UI.permanentScale(f.size,"meter","Meter",function() zoom(f,1) end)
    f.up=tool(68,22,function() zoom(f,f:GetScale()+.05) end,false,"plus","Scale up","Increase meter size by 5%")
    f.density=tool(-20,75,function()
        UI.remember();f.cfg.compact=not f.cfg.compact
        arrangeRows(f);refresh()
    end,true)
    f.footer=text(b,0,0,120,"CENTER")
    f.footer:ClearAllPoints();f.footer:SetPoint("BOTTOMLEFT",91,2)
    f.rows={}
    for i=1,29 do
        local row=CreateFrame("Frame",nil,b)
        fill(row,.075,.106,.145)
        row.bar=rect(row,0,0,1,21,.1,.4,.7);row.bar:SetDrawLayer("BORDER")
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetPoint("LEFT",2,0);row.icon:SetSize(19,19)
        row.name=text(row,26,1,120)
        local function numericColumn(offset,w)
            local col=text(row,0,1,w,"RIGHT")
            col:ClearAllPoints();col:SetPoint("RIGHT",-offset,0)
            return col
        end
        row.value=numericColumn(6,47)
        row.rate=numericColumn(60,53)
        row.amount=numericColumn(119,53)
        UI.bindSelect(row,"meter")
        row:EnableMouse(true);row:SetScript("OnEnter",tooltip)
        row:SetScript("OnLeave",clearMeterTip);row:SetScript("OnHide",clearMeterTip)
        f.rows[i]=row
    end
    if f.cfg.compact==nil then f.cfg.compact=true end
    arrangeRows(f)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel",function(_,d) scroll=math.max(0,scroll-d);refresh() end)
    f:SetResizable(true)
    if f.SetMinResize then f:SetMinResize(320,f.cfg.mini and 28 or 170);f:SetMaxResize(1000,800) end
    function f:finishResize()
        if not self.sizing then return end
        self.sizing=nil;self:StopMovingOrSizing()
        self.cfg.height=math.max(170,math.min(800,math.floor(self:GetHeight()+.5)))
        self.cfg.width=math.max(320,math.min(1000,math.floor(self:GetWidth()+.5)))
        self:SetSize(self.cfg.width,self.cfg.height);pos(self);place(self);refresh();UI.sync()
    end
    UI.resizeEdges(f,function(dir)
        if f.cfg.mini then return end
        UI.remember();UI.dragged=true;f.sizing=dir;f:StartSizing(dir)
    end,function() f:finishResize() end)
    visibility(f)
end
local rates={"DPS","HPS","DTPS","/min"}
local function rank(a,b) if a.n==b.n then return a.name<b.name end return a.n>b.n end
-- User actions always redraw. Periodic ticks can reuse the previous ranking
-- until the selected tab receives another event. Threat is sampled separately.
local revisions={"hits","healCount","takenCount","procCount"}
-- Overall results can contain hundreds of old sources. Sort that history
-- once per tab/fight and merge only enough rows to fill the scrolled view.
local function historyFor(saved,mode)
    local h=meter.history
    local old=saved.rows[mode]
    if h and h.saved==saved and h.fights==saved.fights and h.mode==mode and h.source==old then return h end
    h={saved=saved,fights=saved.fights,mode=mode,source=old,keys={},sum=0,over=0}
    for key,r in pairs(old) do
        if r.n>0 or mode==2 and r.extra>0 then
            h.keys[#h.keys+1]=key
            h.sum=h.sum+r.n
            if mode==2 then h.over=h.over+r.extra end
        end
    end
    table.sort(h.keys,function(a,b) return rank(old[a],old[b]) end)
    meter.history=h
    return h
end
local function rankedRows(rows,mode,saved,limit)
    local history=saved and historyFor(saved,mode)
    local old=saved and saved.rows[mode]
    local changed={}
    local total,over,count=0,0,0
    if history then total,over,count=history.sum,history.over,#history.keys end
    for key,r in pairs(rows) do
        total=total+r.n
        if mode==2 then over=over+r.extra end
        local prev=old and old[key]
        if prev then
            -- Only mutate the current capture. Saved rows must survive resets.
            if prev.n>0 or mode==2 and prev.extra>0 then count=count-1 end
            r.n=r.n+prev.n;r.hits=r.hits+prev.hits;r.extra=r.extra+prev.extra
        end
        if r.n>0 or mode==2 and r.extra>0 then changed[#changed+1]=r end
    end
    count=count+#changed
    if limit==0 then return changed,total,over,count end
    table.sort(changed,rank)
    if not history or #history.keys==0 then return changed,total,over,count end
    local list,i,j={},1,1
    while #list<limit do
        local key=history.keys[j]
        if key and rows[key] then j=j+1
        else
            local a,b=changed[i],key and old[key]
            if not a and not b then break end
            if a and (not b or rank(a,b)) then list[#list+1]=a;i=i+1
            else list[#list+1]=b;j=j+1 end
        end
    end
    return list,total,over,count
end
local function advanceMeter(f,view)
    local seconds=math.max(0,GetTime()-view.origin)
    local rate=(db.mode==4 and 60 or 1)/math.max(1,seconds)
    local summary=number(view.total*rate).." "..rates[db.mode]
    if f.cfg.mini then setLabel(f.title,mint..summary);return end
    setLabel(f.summary,mint..summary.."|r  "..view.detail.."  "..muted..timeLabel(seconds).."  |cff72e7aeLIVE")
    if f.cfg.rate then
        for i=1,view.visible do
            local row=f.rows[i]
            setLabel(row.rate,number(row.data.n*rate))
        end
    end
end
refresh=function(periodic)
    if not meter or meter.cfg.hidden then return end
    local f,mode=meter,db.mode
    local current=EchoLedgerCurrentFight()
    local active=current and not current.stop and current or nil
    local revision=active and mode~=5 and active[revisions[mode]]
    local view=f.rendered
    if periodic and view and not UI.saved and not f.sizing and view.mode==mode and view.overall==db.overall
        and view.width==f:GetWidth() and view.height==f:GetHeight() and view.mini==f.cfg.mini
        and view.totalSet==db.total and view.fights==db.total.fights and view.active==active
        and view.source==db.total.rows[mode] then
        if not active then return end
        if revision and revision==view.revision then advanceMeter(f,view);return end
    end
    local s,live,history=readSegment(mode)
    if UI.saved and UI.sample then s,live,history=UI.demo,false,nil end
    view=view or {}
    f.rendered=view
    view.mode=mode;view.overall=db.overall;view.active=active;view.revision=revision
    view.totalSet=db.total;view.fights=db.total.fights;view.mini=f.cfg.mini;view.source=db.total.rows[mode]
    view.width=f:GetWidth();view.height=f:GetHeight()
    local width=f:GetWidth()-14
    local count=math.min(f.cfg.maxRows,#f.rows,math.max(1,math.floor((f:GetHeight()-70)/f.step)))
    local list,total,over,numRows
    local rate=(mode==4 and 60 or 1)/math.max(1,s.seconds)
    local summary
    if mode==5 then
        list={}
        local r=s.roles
        local cur=live and EchoLedgerCurrentFight().roles
        local valid=cur and cur[13]>0
        summary=valid and ("Threat  "..pct(cur[14]/10)) or "No live threat"
        local function line(label,value) list[#list+1]={name=label,value=value} end
        line("Target status",valid and (cur[16]==1 and "Tanking" or "Off target") or "–")
        line("Raw threat",valid and number(cur[15]) or "–")
        line("Time tanking",pct((r[12] or 0)>0 and 100*(r[11] or 0)/r[12] or nil))
        line("Blocked",number(r[2]));line("Resisted",number(r[3]));line("Absorbed",number(r[4]))
        line("Dodges",number(r[5]));line("Parries",number(r[6]));line("Misses",number(r[7]))
        line("Healing received",number(r[10]))
        numRows=#list
    else
        if s==db.total then
            -- Post-combat scrolling, resizing and the next pull share one ranking.
            local h=historyFor(s,mode)
            if not h.ordered then
                h.ordered={}
                for i,key in ipairs(h.keys) do h.ordered[i]=s.rows[mode][key] end
            end
            list,total,over,numRows=h.ordered,h.sum,h.over,#h.keys
        else
            list,total,over,numRows=rankedRows(s.rows[mode],mode,history,f.cfg.mini and 0 or scroll+count)
        end
        view.total=total;view.origin=GetTime()-s.seconds
        summary=number(total*rate).." "..rates[mode]
    end
    if f.cfg.mini then
        f.title:SetWidth(f:GetWidth()-44);setLabel(f.title,mint..summary);f.title:Show()
        return
    end
    f.title:Hide()
    local period=db.overall and "Overall" or live and "Current fight" or "Last fight"
    caption(f.size,mint..math.floor(f:GetScale()*100+.5).."%","Scale meter","Right-click for slider. Left-click resets. Scroll to scale.")
    caption(f.density,(f.cfg.compact and mint.."Compact" or muted.."Standard"),
        f.cfg.compact and "Use taller rows" or "Show more sources","Click to switch row spacing")
    for i,t in ipairs(f.tabs) do
        local w=(width-22)/5
        if t.tabWidth~=w then
            t.tabWidth=w
            t:SetWidth(w);t.label:SetWidth(w);t.line:SetWidth(w);t:ClearAllPoints();t:SetPoint("TOPLEFT",7+(i-1)*w,-2)
        end
        caption(t,(i==mode and mint or muted)..modes[i],modes[i],period..". Right-click to switch period. Drag when unlocked.")
        if i==mode then
            t.selected:Show();t.line:Show()
        else
            t.selected:Hide();t.line:Hide()
        end
    end
    f.summary:SetWidth(width)
    local detail=mode==5 and "Target" or number(total).." total"
    if mode==2 then
        detail=number(total).." healed  "..number(over).." OH"
        if width>=450 and total+over>0 then detail=detail.."  "..pct(100*total/(total+over)).." effective" end
    end
    view.detail=detail
    setLabel(f.summary,(UI.saved and UI.sample and gold.."Sample|r " or "")..mint..summary.."|r  "..detail.."  "..muted..timeLabel(s.seconds)..(live and "  |cff72e7aeLIVE" or ""))
    scroll=math.min(scroll,math.max(0,numRows-count))
    view.visible=math.min(count,numRows-scroll)
    local color=UI.meterColor(mode)
    for i,row in ipairs(f.rows) do
        local r=i<=count and list[i+scroll]
        if r then
            if not row:IsShown() then row:Show() end
            setLabel(row.name,r.name)
            if not periodic or row.layoutMode~=mode or row.layoutWidth~=width or row.layoutVersion~=f.layoutVersion then
                row.layoutWidth=width;row.layoutMode=mode;row.layoutVersion=f.layoutVersion
                row:SetWidth(width);row.value:SetWidth(mode==5 and 90 or 47)
                if mode==5 then
                    row.name:SetWidth(width-125);row.name:ClearAllPoints();row.name:SetPoint("LEFT",7,0)
                    row.value:Show();row.value:ClearAllPoints();row.value:SetPoint("RIGHT",-6,0)
                    row.bar:Hide();row.icon:Hide();row.rate:Hide();row.amount:Hide()
                else UI.columns(row,width) end
            end
            if mode==5 then
                if row.data then clearMeterTip(row);row.data=nil end
                setLabel(row.value,gold..r.value)
            else
                row.data=r
                local c=f.cfg
                if c.bars then
                    local w=math.max(1,width*r.n/math.max(1,c.barBasis==2 and total or list[1].n))
                    if row.fillWidth~=w then row.fillWidth=w;row.bar:SetWidth(w) end
                    local alpha=(c.barAlpha or 78)/100
                    if not periodic or row.fillR~=color[1] or row.fillG~=color[2] or row.fillB~=color[3]
                        or row.fillAlpha~=alpha or row.finish~=db.hud.texture then
                        UI.paint(row.bar,color[1],color[2],color[3],alpha)
                        row.fillR,row.fillG,row.fillB=color[1],color[2],color[3]
                        row.fillAlpha,row.finish=alpha,db.hud.texture
                    end
                end
                if row.icon:IsShown() then
                    local icon=r.icon
                    if not icon and GetSpellTexture then
                        if row.lookupName~=r.name or not periodic or GetTime()>=row.lookupDue then
                            row.lookupName=r.name;row.lookupIcon=GetSpellTexture(r.name)
                            row.lookupDue=GetTime()+(row.lookupIcon and 30 or 1)
                        end
                        icon=row.lookupIcon
                    end
                    icon=icon or meterFallback[mode]
                    if icon~=row.art then row.icon:SetTexture(icon);row.art=icon end
                end
                setLabel(row.amount,number(r.n));setLabel(row.rate,number(r.n*rate))
                local efficiency=mode==2 and db.hud.healFX.efficiency
                setLabel(row.value,(efficiency and mint or gold)..pct(100*r.n/math.max(1,efficiency and r.n+r.extra or total)))
                if GameTooltip:IsOwned(row) then tooltip(row) end
            end
        elseif row:IsShown() then
            row.data=nil;row:Hide()
        end
    end
    local footer=numRows==0 and "No data yet" or ("%d–%d of %d"):format(scroll+1,math.min(scroll+count,numRows),numRows)
    local space=f:GetWidth()-238
    if numRows>0 and space>=255 and mode~=5 then footer=footer.."   "..UI.columnLabels(mode) end
    f.footer:SetWidth(space);setLabel(f.footer,muted..footer)
end
-- Customization start
do
local function copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=copy(v) end
    return out
end
local keys={"stats","meter","mode","page","overall","hud"}
local function snapshot(source)
    local result={}
    for _,k in ipairs(keys) do result[k]=copy(source[k]) end
    return result
end
local function loadView(v)
    for _,k in ipairs(keys) do db[k]=copy(v[k]) end
end
local function defaults(t,d)
    for k,v in pairs(d) do
        if t[k]==nil then t[k]=copy(v)
        elseif type(v)=="table" and type(t[k])=="table" then defaults(t[k],v) end
    end
end
local palette={
    {"Mint","|cff76ebce",.36,.91,.77},{"Glacier","|cff8bcdff",.45,.75,1},
    {"Amber","|cffffce7d",1,.77,.39},{"Orchid","|cffcfacff",.8,.61,1},
    {"Rose","|cffff97ac",1,.5,.61},{"Lime","|cffb2ed78",.65,.91,.36},
    {"Coral","|cffff856e",1,.38,.28},{"Tangerine","|cffffac57",1,.52,.11},
    {"Sun","|cffffe985",1,.86,.27},{"Jade","|cff50e497",.09,.77,.44},
    {"Lagoon","|cff40d6e5",.05,.73,.85},{"Cobalt","|cff769fff",.22,.46,1},
    {"Iris","|cffa492ff",.52,.38,1},{"Fuchsia","|cffff78de",1,.29,.78},
    {"Ruby","|cffff697d",.93,.12,.24},{"Sand","|cffe3c799",.88,.73,.49},
    {"Silver","|cffb4c6de",.65,.73,.84},{"Snow","|cfff5faff",.96,.98,1},
    {"Custom","|cff80deee",.5,.87,.93},
    {"Peach","|cffffbb94",1,.69,.52},{"Copper","|cffe59968",.90,.50,.29},
    {"Blush","|cffffb9d1",1,.65,.79},{"Berry","|cffea75a9",.85,.29,.55},
    {"Lavender","|cffd2c2ff",.77,.67,1},{"Periwinkle","|cff9faeff",.55,.61,1},
    {"Arctic","|cff9beaf9",.50,.87,.96},{"Seafoam","|cff82f5ca",.39,.93,.72},
    {"Pistachio","|cffcef19a",.78,.92,.52},{"Lemon","|cfffff49b",1,.94,.46}
}
do
local source=copy(palette)
local grades={{1,1,1},{1.15,1,.78},{.80,1,1.18},{1.13,.86,1.15},{.85,1.12,.93},{1,1,1}}
function UI.grade(h,r,g,b)
    local tint=grades[h.grade] or grades[1]
    local y=.2126*r+.7152*g+.0722*b
    local sat=h.grade==6 and 0 or h.saturation/100
    local function channel(v,i)
        local x=(y+(v-y)*sat)*tint[i]
        return math.max(0,math.min(1,((x-.5)*h.contrast/100+.5)*h.brightness/100))
    end
    return channel(r,1),channel(g,2),channel(b,3)
end
function UI.refreshColors(h)
    for i,p in ipairs(palette) do
        local raw=source[i]
        local r,g,b=raw[3],raw[4],raw[5]
        if i==19 then r,g,b=h.red/255,h.green/255,h.blue/255 end
        r,g,b=UI.grade(h,r,g,b)
        p[3],p[4],p[5]=r,g,b
        if i~=19 and h.grade==1 and h.saturation==100 and h.brightness==100 and h.contrast==100 then p[2]=raw[2]
        else
            local function hex(v) return math.floor((.22+.78*v)*255+.5) end
            p[2]=string.format("|cff%02x%02x%02x",hex(r),hex(g),hex(b))
        end
    end
    local ink=palette[(h.buttonText or 1)-1]
    local color=ink and ink[2]
    if color~=UI.buttonColor then
        UI.buttonColor=color
        for b in pairs(UI.buttons) do UI.paintLabel(b) end
    end
end
end
local themes={"Flat","Satin","Gradient","Prism","Aurora"}
local finishes={[4]="Interface\\AddOns\\EchoLedger\\Prism",[5]="Interface\\AddOns\\EchoLedger\\Aurora"}
function UI.tint(index) return palette[(index or 1)-1] end
local function paint(t,r,g,b,a)
    local style=db.hud and db.hud.texture or 1
    if style==1 or not t.SetVertexColor then
        t:SetTexture(r,g,b,a)
        if t.SetVertexColor then t:SetVertexColor(1,1,1,1) end
    elseif finishes[style] then
        if t:SetTexture(finishes[style])==false then t:SetTexture(1,1,1,1) end
        t:SetVertexColor(r,g,b,a)
    elseif style==3 and t.SetGradientAlpha then
        t:SetTexture(1,1,1,1);t:SetVertexColor(1,1,1,1)
        t:SetGradientAlpha("HORIZONTAL",r*.6,g*.6,b*.6,a,r,g,b,a)
    else
        t:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        t:SetVertexColor(r,g,b,a)
    end
end
local function show(f,yes) if yes then f:Show() else f:Hide() end end
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function locked() return InCombatLockdown and InCombatLockdown() end
local rogue,shaman
UI.schoolNames={"Physical","Holy","Fire","Nature","Frost","Shadow","Arcane"}
UI.schools={SHAMAN={3,4,5},MAGE={3,5,7},PRIEST={2,6,7},WARLOCK={6,3,7},PALADIN={2,3,6},DRUID={4,7,5}}
-- Class defaults use base ranks. Live timers resolve the learned rank by spell name.
UI.classDefaults={
    SHAMAN={2,403,{324,8050,17364,16166,16188,30823}},
    ROGUE={1,1752,{5277,13877,13750,14278,1033043,1036038}},
    HUNTER={6,3044,{3044,19503,19263,5384,781,19574}},
    WARLOCK={13,686,{172,348,17962,6789,5484,47241}},
    MAGE={11,133,{122,1953,2139,12051,45438,12042}},
    PRIEST={18,585,{17,139,586,8122,10060,47585}},
    DRUID={8,5176,{774,8936,22812,29166,1850,5217}},
    PALADIN={5,35395,{642,633,1022,1044,31884,853}},
    WARRIOR={16,100,{100,6552,871,12975,1719,23920}},
    DEATHKNIGHT={15,45477,{49576,47528,48792,48707,42650,49028}}
}
function UI.classWatch()
    return copy(UI.classSpec[3])
end
function UI.formName()
    local i=GetShapeshiftForm and GetShapeshiftForm()
    if i and i>0 and GetShapeshiftFormInfo then
        local _,name=GetShapeshiftFormInfo(i)
        if type(name)=="string" then return name end
    end
end
local labels={}
local barSlots={1,61,49,25,37,13}
local barNames={"Main","Bottom left","Bottom right","Right","Left","Extra"}
local barKeys={"ACTIONBUTTON","MULTIACTIONBAR1BUTTON","MULTIACTIONBAR2BUTTON","MULTIACTIONBAR3BUTTON","MULTIACTIONBAR4BUTTON"}
local function barGroup(key)
    return key=="bar1" and "Main bar" or "Extra bars"
end
local function customBar(key)
    local h=db.hud
    return h.barsOnly or (h.replace and h.original[barGroup(key)])
end
-- Visual layers never delay the value, prediction or actual fill.
UI.vitalLooks={
    {"Classic",1,1,0,55},{"Glass",2,2,0,36},{"Segments",3,3,10,42},
    {"Neon",4,4,0,68},{"Frost",2,5,5,55},{"Ember",4,3,8,72},
    {"Pulse",5,6,0,58},{"Minimal",1,1,0,35}
}
function UI.makeVital(index)
    local p=UI.vitalLooks[index]
    return {preset=index,finish=p[2],motion=p[3],segments=p[4],strength=p[5],speed=100,
        tint=1,brightness=index==8 and 65 or 100,warning=index~=8,threshold=0}
end
UI.vitalLayers={}
function UI.vitalPaint(owner,t,key,i,ratio,width,r,g,b)
    local config=db.hud.vitalFX[key][i]
    local limit=config.threshold>0 and config.threshold or (i==1 and db.hud.low or 20)
    local warn=config.warning and ratio>0 and ratio<=limit/100
    local tint=UI.tint(config.tint)
    if tint then r,g,b=tint[3]*.58,tint[4]*.58,tint[5]*.58 end
    if warn and i==1 then r,g,b=.71,.10,.14 elseif warn then r,g,b=.72,.34,.06 end
    local bright=config.brightness/100
    r,g,b=math.min(1,r*bright),math.min(1,g*bright),math.min(1,b*bright)
    paint(t,r,g,b,.98)
    if config.finish==1 and config.motion==1 and config.segments<2 then
        UI.hideVital(t);return
    end
    local fx=UI.vitalLayers[t]
    if not fx then
        fx={ticks={},source=t};UI.vitalLayers[t]=fx
        for _,id in ipairs({"trail","gloss","spark","light"}) do
            local layer=rect(owner,0,0,1,1,1,1,1,0)
            layer:SetDrawLayer("ARTWORK");layer:ClearAllPoints()
            layer:SetPoint("TOPLEFT",t,"TOPLEFT",0,0);fx[id]=layer
        end
        fx.spark:ClearAllPoints();fx.spark:SetPoint("RIGHT",t,"RIGHT")
    end
    local h=t:GetHeight()
    local w=width*ratio
    local now=GetTime()
    local guid=key=="stats" and "stats" or UnitGUID(key)
    local delta=fx.ratio and fx.guid==guid and ratio-fx.ratio or 0
    if fx.guid~=guid or fx.cfg~=config or fx.width~=width then fx.change=nil;delta=0 end
    if math.abs(delta)>.001 then
        fx.change=now;fx.loss=delta<0;fx.before=fx.ratio
    end
    fx.off=false;fx.guid=guid;fx.cfg=config;fx.width=width;fx.ratio=ratio;fx.warn=warn
    fx.height=h;fx.r=r;fx.g=g;fx.b=b
    local style=config.finish
    local gloss=style==2 or style==4 or style==5
    show(fx.gloss,gloss)
    if gloss then
        fx.gloss:SetSize(math.max(1,w),style==2 and h*.4 or style==4 and 2 or 1)
        fx.gloss:SetTexture(1,1,1,style==2 and .13 or .46)
    end
    show(fx.spark,style==4 or style==3 or style==5)
    fx.spark:SetSize(math.min(2,math.max(1,w)),h);fx.spark:SetTexture(.85,.98,1,.75)
    for n=1,math.max(#fx.ticks,config.segments-1) do
        local tick=fx.ticks[n]
        if not tick then
            tick=rect(owner,0,0,1,h,0,.01,.03,.7);tick:SetDrawLayer("ARTWORK");fx.ticks[n]=tick
        end
        local on=n<config.segments and n/config.segments<ratio
        show(tick,on)
        if on then
            tick:ClearAllPoints();tick:SetPoint("TOPLEFT",t,"TOPLEFT",math.floor(width*n/config.segments),0)
            tick:SetSize(style==3 and 2 or 1,h)
        end
    end
    fx.trail:Hide();fx.light:Hide()
    if config.motion>1 and config.strength>0 then UI.animateVital(fx,now) end
end
function UI.animateVital(fx,now)
    local c=fx.cfg
    local w,h=fx.width*fx.ratio,fx.height
    local motion=c.motion
    local speed=c.speed/100
    local age=fx.change and (now-fx.change)*speed or 2
    local intensity=c.strength/100
    local trail=fx.loss and age<.75 and (motion==2 or motion==5)
    show(fx.trail,trail)
    if trail then
        fx.trail:ClearAllPoints();fx.trail:SetPoint("TOPLEFT",fx.source,"TOPLEFT",w,0)
        fx.trail:SetSize(math.max(1,(fx.before*fx.width-w)*(1-age/.75)^2),h)
        fx.trail:SetTexture(1,.66,.42,intensity*(1-age/.75))
    end
    local alpha,offset,span=0,0,w
    if motion==4 or motion==5 then
        local phase=(now*speed/2.5)%1
        span=math.min(w,math.max(3,w*.09));offset=phase*(w-span)
        alpha=.35*math.sin(phase*math.pi)
    elseif motion==6 or (motion==2 and fx.warn) then
        alpha=(fx.warn and .32 or .17)*(.5+.5*math.sin(now*speed*4))
    elseif age<.5 then alpha=.45*(1-age*2) end
    show(fx.light,alpha>0)
    if alpha>0 then
        fx.light:ClearAllPoints();fx.light:SetPoint("TOPLEFT",fx.source,"TOPLEFT",offset,0)
        fx.light:SetSize(math.max(1,span),h)
        fx.light:SetTexture(1,fx.warn and .44 or 1,fx.warn and .22 or 1,alpha*intensity)
    end
end
function UI.vitalTick(dt)
    UI.vitalClock=(UI.vitalClock or 0)+dt
    if UI.vitalClock<.025 then return end
    UI.vitalClock=0
    local now=GetTime()
    for t,fx in pairs(UI.vitalLayers) do
        if not fx.off and fx.cfg.motion>1 and fx.cfg.strength>0 and (not t.IsVisible or t:IsVisible()) then
            UI.animateVital(fx,now)
        end
    end
end
function UI.vitalDemo(key)
    if not UI.saved or UI.vitalTest~=key or not UI.vitalStart then return end
    local phase=GetTime()-UI.vitalStart
    if phase>=6 then UI.vitalTest=nil;return end
    if phase<1 then return .96,.88 elseif phase<2.8 then return .21,.14 end
    return math.min(1,.21+(phase-2.8)*.32),math.min(1,.14+(phase-2.8)*.29)
end
function UI.hideVital(t)
    local fx=UI.vitalLayers[t]
    if not fx or fx.off then return end
    fx.off=true;fx.ratio=nil;fx.change=nil
    fx.light:Hide();fx.spark:Hide();fx.gloss:Hide();fx.trail:Hide()
    for _,tick in ipairs(fx.ticks) do tick:Hide() end
end
-- Shared surface styles leave individual panel contents and click targets alone.
UI.lookTargets={
    {"party","Party","Groups"},{"raid","Raid","Groups"},{"group","Group menu","Groups"},
    {"player","Player","Units"},{"stats","Character","Character"},{"meter","Combat meter","Meter"},
    {"target","Target","Units"},{"focus","Focus","Units"},{"pet","Pet","Units"},
    {"run","Torment","Torment"},{"map","Minimap","Minimap"},{"progress","XP and rep","XP and rep"},
    {"quests","Quests","Quests"},{"chat","Chat","Chat"},{"inventory","Inventory","Inventory"},
    {"alerts","Timers","Timers"},{"plates","Debuffs","Timers"},
    {"classHUD","Class tools","Units"},{"petCommands","Pet actions","Units"},{"formCommands","Forms","Units"}
}
for i=1,6 do
    table.insert(UI.lookTargets,{"bar"..i,"Action bar "..i,"Action bars"})
    table.insert(UI.lookTargets,{"totem"..i,"Totem "..i,"Totems"})
end
UI.surfaces={
    {"Original",0,0,0,1,1,1,1,0},
    {"Nightglass",.026,.046,.09,3,4,1,2,78},
    {"Astral",.068,.036,.13,5,3,2,3,91},
    {"Jade",.012,.075,.075,2,2,2,1,92},
    {"Ember",.102,.045,.02,4,5,2,2,94},
    {"Crimson",.104,.026,.057,6,3,2,2,95},
    {"Lime",.036,.068,.036,7,4,2,3,84},
    {"Graphite",.033,.036,.047,1,1,1,1,97},
    {"Ghost",.012,.019,.035,1,2,1,1,36},
    {"Harbor",.016,.063,.105,12,4,2,3,87},
    {"Copper",.10,.049,.026,9,5,3,1,96},
    {"Violet",.07,.041,.14,14,2,2,2,86},
    {"Ivory",.083,.076,.065,17,3,1,1,94},
    {"Verdant",.021,.067,.036,11,4,2,1,91},
    {"Ruby",.086,.018,.026,16,5,2,2,88}
}
function UI.surfaceConfig(i)
    local s=UI.surfaces[i]
    return {preset=i,accent=s[5],edge=s[6],weight=s[7],motion=s[8],shade=s[9],strength=70,speed=100,trigger=1}
end
UI.animatedPanels={}
function UI.panelLight(f,now)
    local layer=f.lookLayer
    local c=layer.spec
    local active=c.trigger==1 or (c.trigger==2 and UnitAffectingCombat and UnitAffectingCombat("player"))
        or (c.trigger==3 and ((f.IsMouseOver and f:IsMouseOver()) or (MouseIsOver and MouseIsOver(f))))
        or (c.trigger==4 and UnitHealth("player")<=UnitHealthMax("player")*db.hud.low/100)
    local phase=now*c.speed/300%1
    local pulse=c.motion==2 and active and .72+.28*math.cos(phase*math.pi*2) or 1
    layer:SetAlpha(c.strength/100*pulse)
    local sweep=c.motion==3 and active
    show(layer.ray,sweep)
    if sweep then
        local w=f:GetWidth()
        local len=math.min(w*.23,50)
        layer.ray:ClearAllPoints();layer.ray:SetPoint("TOPLEFT",(w-len)*phase,0)
        layer.ray:SetSize(len,c.weight+1)
        layer.ray:SetAlpha(math.sin(math.pi*phase))
    end
end
function UI.surface(f,key)
    local c=db.hud.surfaces[key]
    local layer=f.lookLayer
    UI.animatedPanels[f]=nil
    if not c or c.preset==1 then
        if layer then layer:Hide() end
        return
    end
    local s=UI.surfaces[c.preset]
    local a=palette[c.accent-1] or palette[db.hud.accent]
    local r,g,b=UI.grade(db.hud,s[2],s[3],s[4])
    f.bg:SetTexture(r,g,b,c.shade/100)
    if f==stats or f==meter then
        f.head.bg:SetTexture(s[2]+.04,s[3]+.045,s[4]+.055,.95)
        f.stripe:SetTexture(a[3],a[4],a[5],.9)
    end
    if f.trim then for _,line in ipairs(f.trim) do line:Hide() end end
    if not layer then
        layer=CreateFrame("Frame",nil,f);f.lookLayer=layer
        layer:EnableMouse(false);layer:SetAllPoints(f);layer:SetFrameLevel(f:GetFrameLevel()+10)
        for i=1,8 do layer[i]=rect(layer,0,0,1,1,1,1,1) end
        layer.ray=rect(layer,0,0,1,1,1,1,1);layer.ray:SetDrawLayer("ARTWORK")
    end
    layer.spec=c;layer:Show()
    local w=c.weight
    for i,point in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
        local h,v=layer[i],layer[i+4]
        h:ClearAllPoints();v:ClearAllPoints()
        h:SetPoint(point);v:SetPoint(point)
        h:SetTexture(a[3],a[4],a[5],1);v:SetTexture(a[3],a[4],a[5],1)
        local length=math.min(13,f:GetWidth()/3,f:GetHeight()/3)
        if c.edge==4 then
            h:SetSize(length,w);v:SetSize(w,length);h:Show();v:Show()
        else
            h:SetHeight(w);v:SetWidth(w)
            h:SetPoint(i<=2 and "TOPRIGHT" or "BOTTOMRIGHT")
            v:SetPoint(i%2==1 and "BOTTOMLEFT" or "BOTTOMRIGHT")
            show(h,i==1 and (c.edge==2 or c.edge==3) or i==3 and c.edge==3)
            show(v,i==1 and (c.edge==3 or c.edge==5) or i==2 and c.edge==3)
        end
    end
    if c.motion>1 then UI.animatedPanels[f]=true end
    UI.panelLight(f,GetTime())
end
function UI.panelTick(dt)
    if not next(UI.animatedPanels) then return end
    UI.panelClock=(UI.panelClock or 0)+dt
    if UI.panelClock<.033 then return end
    UI.panelClock=0
    local now=GetTime()
    for f in pairs(UI.animatedPanels) do
        if not f.IsVisible or f:IsVisible() then UI.panelLight(f,now) end
    end
end
local function layoutDefaults()
    local h={accent=UI.classSpec[1],font=1,size=13,texture=1,opacity=96,edge=true,low=30,snap=8,grid=true,
        buttonText=1,grade=1,saturation=100,brightness=100,contrast=100,red=128,green=222,blue=238,
        original={},replace=false,cleanTimers=true,nativeMoves=true,chat={enabled=false,hideOld=true,inputDocked=true,tabs=true,width=440,height=202,x=.135,y=.78,scale=1,opacity=100,spacing=0,unique=true,friendColor=1,guildColor=6,worldColor=2,theme=1,font=1,size=14,alpha=70,accent=1,fade=true,seconds=60,all=false,outline=true},
        order={},hiddenStats={},animations=true,sound=false,watch={},filter=1,
        healthTint=1,powerTint=1,pulseSpeed=10,warning=3,flashTime=16}
    h.surfaces={}
    for _,entry in ipairs(UI.lookTargets) do h.surfaces[entry[1]]=UI.surfaceConfig(1) end
    h.healFX={mode=2,side=1,size=18,tint=1,crit=9,over=false,spell=false,duration=12,minimum=1,
        merge=3,motion=true,efficiency=false,prediction=10,opacity=65}
    h.vitalFX={}
    for _,key in ipairs({"player","target","focus","pet","stats"}) do
        h.vitalFX[key]={UI.makeVital(1),UI.makeVital(1)}
    end
    h.editor={scale=1}
    h.auraStyle={scale=1,width=248,height=88,iconSize=30,gap=4,buffFlow=1,debuffFlow=1,style=1,accent=1,timers=true,stacks=true,line=true,arrow=false,size=11,zoom=7}
    for i=1,9 do h.order[i]={1,2,3,4,5,6,7,8};h.hiddenStats[i]={} end
    local function module(x,y)
        return {x=x,y=y,scale=1,hidden=true,opacity=100,combat=false}
    end
    h.dungeons={x=.66,y=.22,scale=1,compact=false,level=false,pins=true,eye=1,
        tracker={x=.73,y=.27,scale=1,enabled=true,collapsed=false,rewards=true,questSlot=true}}
    h.group=module(.75,.35);h.group.hidden=false
    for _,key in ipairs({"party","raid"}) do
        local raid=key=="raid"
        local c=module(raid and .26 or .17,raid and .30 or .36)
        c.hidden=false;c.mode=1;c.width=raid and 126 or 188;c.height=raid and 30 or 40
        c.columns=raid and 4 or 1;c.gap=3;c.power=true;c.classColor=true;c.values=1
        c.fontSize=raid and 11 or 13;c.typeface=1;c.low=30;c.tags=true;c.target=true;c.replace=true
        if not raid then
            c.resourceText=true;c.resourceHeight=15;c.auraCount=4;c.auraSize=18
            c.benefits=true;c.harmful=true;c.auraTimers=true;c.current=true
        end
        h[key]=c
    end
    for i,key in ipairs({"player","target","focus"}) do
        local c=module(({.35,.65,.77})[i],i==3 and .39 or .65)
        c.width=226;c.portrait=true;c.power=true;c.percent=true;c.cast=true;c.shield=true;c.color=1;c.heals=true
        c.headerCast=key=="player"
        c.hpHeight=18;c.mpHeight=16;c.rowGap=0;c.powerFirst=false;c.trackOpacity=0
        c.hpFormat=1;c.mpFormat=1;c.hpAlign=2;c.mpAlign=2;c.hpInk=18;c.mpInk=18
        c.hpSize=13;c.mpSize=12;c.outlineBars=false;c.compactBars=false;c.mpTint=1
        c.hpLabel=false;c.mpLabel=false;c.dynamicHP=false;c.typeface=1
        h[key]=c
    end
    h.pet=copy(h.focus);h.pet.x=.24;h.pet.y=.49
    h.pet.petTarget=true;h.pet.mood=true
    for i,key in ipairs({"classHUD","petCommands","formCommands"}) do
        local c=module(i==1 and .35 or .5,({.59,.66,.61})[i])
        c.mode=i==1 and not shaman and 1 or 3
        c.width=264;c.size=30;c.gap=3;c.columns=i==2 and 10 or 6;c.accent=1
        c.labels=true;c.timers=true;c.keys=true;c.petInfo=true;c.outline=true;c.typeface=1
        c.fontSize=12;c.minimal=false
        h[key]=c
    end
    h.map=module(.92,.015)
    defaults(h.map,{size=164,zone=true,coords=true,clock=true,shape=1,accent=1,border=true,fontSize=12})
    h.run=module(.92,.225)
    defaults(h.run,{width=226,dock=true,ash=true,shards=true,rez=true,bonus=true,gauge=true,compact=true,coins=true,
        accent=1,fontSize=13,border=true,buttons=true,barHeight=6,labels=true})
    h.progress=module(.5,.57)
    defaults(h.progress,{width=300,rowHeight=19,padding=4,gap=2,secondary=1,restOverlay=true,
        xpTint=1,repTint=1,restTint=2,fillAlpha=78,bg=88,border=true,reverse=false,ticks=0,
        labels=true,level=true,amount=1,percent=true,remaining=false,fontSize=13,typeface=1,align=2,outline=false})
    h.quests=module(.875,.245);h.quests.width=274
    local q=h.quests
    q.countTint=1;q.gradient=false;q.lowTint=7;q.midTint=9;q.highTint=10
    q.targets=false;q.rows=8;q.spacing=19;q.level=true;q.objectives=true;q.group=true;q.complete=true;q.hideEmpty=false
    q.titleColor=3;q.doneColor=1;q.taskColor=2;q.fontSize=13;q.header=true;q.log=true
    q.bg=88;q.indent=12;q.outline=false;q.typeface=1;q.border=true
    h.rack=true;h.textMenuInitialized=true
    h.chat.shortTags=true
    h.cooldownFx={floor=23,curve=1,glow=true,color=1,strength=65,length=600}
    h.inventory={autoSort=true,food=true,separate=true,enabled=true,scale=90,opacity=96,empty=12,fit=true,accent=1,grid=true,gap=3,
        view=1,size=39,columns=0,order=1,skin=1,emptySlots=false,quality=true,levels=false,match=true,capacity=true,
        x=.72,y=.16,width=520,height=510}
    h.shortcuts={textColor=1,enabled=true,scale=1,size=32,gap=4,columns=12,accent=1,opacity=100,items={},width=82,textHeight=25,labelSize=13,typeface=1,outline=false,colored=false,crop=7,stripe=true,freeSpace=true,offsets={},muted={},anchor=true,style=3}
    h.deck={};h.edgeSnap=12;h.barGap=3;h.hoverFade=110;h.shortcuts.align=true
    h.linkEdges=true;h.dockLinks={};h.dockOff={}
    for i=1,6 do
        local c=module(.5,.75+(i-1)*.056)
        c.slot=1+(i-1)*12;c.count=12;c.columns=12;c.gap=3;c.size=32;c.timer=true;c.numbers=true
        c.bindings={};c.pins={};c.keys=true;c.stacks=true;c.showEmpty=true;c.zoom=6;c.shade=85;c.stroke=true
        c.progress=true;c.usable=true;c.snap=true;c.accent=1;c.editSlots=true;c.reverse=false
        h["bar"..i]=c
        local clean=copy(c)
        clean.hidden=i==6 and not DragonUI_ExtraBarButton1
        clean.slot=barSlots[i];clean.paged=i==1;clean.external=i==6 and DragonUI_ExtraBarButton1~=nil
        clean.flow=true;clean.gap=2;clean.size=(i==4 or i==5) and 29 or 35
        clean.columns=(i==4 or i==5) and 1 or 12
        clean.numbers=false;clean.shade=64
        h.deck["bar"..i]=clean
    end
    for i,id in ipairs({3599,8075,5394,8512,2484,36936}) do
        local c=module(.5+(i-3.5)*.043,.68)
        c.spell=id;c.size=42;c.motion=true;c.timer=true;c.bind="";c.columns=1;c.count=1;c.gap=0
        c.look=1;c.nameWidth=104;c.keyText=true
        h["totem"..i]=c
    end
    h.alerts=module(.5,.53);h.alerts.flow=1;h.alerts.limit=6;h.alerts.size=35;h.alerts.gap=4
    h.alerts.totems=true;h.alerts.buffs=true;h.alerts.cooldowns=true;h.alerts.procs=true;h.alerts.casts=true
    h.nameplates={enabled=true,priority=1,engaged=true,window=6,neutral=false}
    for k=1,4 do h.nameplates[k]=UI.plateDefaults(k) end
    h.plates=module(.5,.29);h.plates.flow=1;h.plates.limit=5;h.plates.size=24;h.plates.gap=3
    h.plates.attach=true;h.plates.mine=true;h.plates.yOffset=12;h.plates.nearby=false;h.plates.watchOnly=false
    defaults(h.plates,{level=true,delta=true,rank=true,commonRanks=true,weak=true,buffs=true,debuffs=true,times=true,clean=true,nearbyClean=true})
    defaults(h.plates,{iconMode=1,goodMax=2,badMax=3,targetEffects=1,otherEffects=1,stacks=false,
        expire=3,buffTint=10,badTint=7,zoom=8,timedOnly=false,dimIcons=85,badFirst=true})
    h.watch=UI.classWatch()
    return {hud=h,page=1,mode=1,overall=true,
        stats={layout=1,vitals=true,percent=true,stripes=true,spacing=24,x=.15,y=.25,width=274,height=182,scale=1,opacity=100},
        meter={x=.84,y=.55,width=346,height=250,scale=1,opacity=100,compact=true,icons=true,bars=true,
            amount=true,rate=true,share=true,color=1,maxRows=29,barStyle=1,barAlpha=78,barBasis=1}}
end
local function cfg(key)
    if db.hud.deck[key] and customBar(key) then return db.hud.deck[key] end
    return db.hud[key] or db[key]
end
local function arrangeBars()
    local h=db.hud
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local bottom,right=12,8
    local rows={}
    for pass=1,UI.peek and 2 or 1 do
      for i=1,6 do
        local source=cfg("bar"..i)
        if source.flow and (not source.hidden and pass==1 or source.hidden and pass==2) then
            local c=source
            if pass==2 then
                -- Keep automatic preview positions out of the saved layout.
                c=setmetatable({hidden=false,ghost=true,x=source.x,y=source.y},{__index=source,__newindex=source})
                rows[i]=c
            end
            local cols=math.min(c.columns,c.count)
            local w=(6+cols*(c.size+c.gap)-c.gap)*c.scale
            local height=(6+math.ceil(c.count/cols)*(c.size+c.gap)-c.gap)*c.scale
            if i==4 or i==5 then
                c.x=1-(right+w/2)/sw;c.y=math.max(.03,1-(height+100)/sh)
                right=right+w+h.barGap
            else
                c.x=.5;c.y=math.max(.02,1-(bottom+height)/sh)
                bottom=bottom+height+h.barGap
            end
        end
      end
    end
    return rows
end
function UI.slot(index,name)
    labels[index]=name
    local h=db.hud
    if not h then return index end
    local slot=0
    for _,id in ipairs(h.order[db.page]) do
        if not h.hiddenStats[db.page][id] then
            slot=slot+1
            if id==index then return slot end
        end
    end
end
function UI.meterColor(mode)
    local k=db.meter.color
    if not k or k==1 then return colors[mode] end
    local a=palette[k-1]
    return {a[3]*.68,a[4]*.68,a[5]*.68}
end
function UI.columnLabels(mode)
    local c,cols=db.meter,{}
    if c.amount then cols[#cols+1]="Total" end
    if c.rate then cols[#cols+1]=rates[mode] end
    if c.share then cols[#cols+1]=mode==2 and db.hud.healFX.efficiency and "Eff." or "Share" end
    return table.concat(cols," / ")
end
function UI.columns(row,width)
    local c=db.meter
    local icons=c.icons and not UI.minimal(c)
    show(row.icon,icons);show(row.bar,c.bars)
    local off=6
    local function column(t,enabled,w)
        show(t,enabled)
        if enabled then
            t:ClearAllPoints();t:SetPoint("RIGHT",-off,0);off=off+w
        end
    end
    column(row.value,c.share,54);column(row.rate,c.rate,59);column(row.amount,c.amount,59)
    local left=icons and (c.compact and 19 or 26) or 6
    row.name:ClearAllPoints();row.name:SetPoint("LEFT",left,0)
    row.name:SetWidth(math.max(32,width-off-left))
end
function UI.remember()
    if not UI.saved then return end
    local stack=UI.undo
    if #stack>=30 then table.remove(stack,1) end
    stack[#stack+1]=snapshot(db)
end
function UI.snap(c)
    if not (UI.saved or UI.unlocked) or db.hud.snap==0 then return end
    local step=db.hud.snap
    c.x=clamp(.5+math.floor((c.x-.5)*UIParent:GetWidth()/step+.5)*step/UIParent:GetWidth(),0,1)
    c.y=clamp(.5+math.floor((c.y-.5)*UIParent:GetHeight()/step+.5)*step/UIParent:GetHeight(),0,1)
end
local function frame(name)
    local f=CreateFrame("Frame",name,UIParent)
    f:SetFrameStrata("MEDIUM");f:SetMovable(true);f:SetClampedToScreen(true)
    return f
end
function UI.minimal(c) return c.minimal or db.hud.minimal end
local function trim(f)
    if not f.trim then
        f.trim={}
        for i,k in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
            local l=f:CreateTexture(nil,"OVERLAY")
            if i<=2 then l:SetHeight(1);l:SetPoint(k.."LEFT");l:SetPoint(k.."RIGHT")
            else l:SetWidth(1);l:SetPoint("TOP"..k);l:SetPoint("BOTTOM"..k) end
            f.trim[i]=l
        end
    end
    local a=palette[db.hud.accent]
    for _,l in ipairs(f.trim) do l:SetTexture(a[3],a[4],a[5],.52);show(l,db.hud.edge and not UI.minimal(f.cfg)) end
end
local function base(key)
    local f=frame("EchoLedger_"..key)
    UI.widgets[key]=f
    f.key=key;f.bg=fill(f,.027,.042,.065,.96)
    UI.bindSelect(f,key)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function()
        UI.startMove(f)
    end)
    f:SetScript("OnDragStop",function()
        UI.finishMove(f)
    end)
    f:EnableMouseWheel(false)
    return f
end
function UI.previewTag(f,enabled)
    if not enabled then if f.previewBadge then f.previewBadge:Hide() end;return end
    if not f.previewBadge then
        local b=CreateFrame("Frame",nil,f);f.previewBadge=b
        b:SetFrameLevel(f:GetFrameLevel()+16);b:EnableMouse(false);b:SetSize(64,15)
        fill(b,.18,.10,.018,.98)
        local label=text(b,0,0,64,"CENTER");label:SetHeight(15)
        UI.fonts[label]=nil;label:SetFont(fontRoot.."consolab.ttf",11,"")
        label:SetText("|cffffd173PREVIEW|r")
    end
    local b=f.previewBadge
    if b.placed and b.IsShown and b:IsShown() and UI.moving~=f then return end
    b.placed=true;b:ClearAllPoints()
    if f.GetTop and f:GetTop() and f:GetTop()*f:GetScale()>UIParent:GetHeight()-18 then
        b:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0)
    else b:SetPoint("BOTTOMRIGHT",f,"TOPRIGHT",0,1) end
    b:Show()
end
function UI.previewCfg(c)
    if not UI.peek or not c.hidden then return c end
    return setmetatable({hidden=false,ghost=true},{__index=c,__newindex=c})
end
local function decorate(f,c)
    f.cfg=c;place(f);trim(f)
    f:SetAlpha(c.ghost and .72 or c.opacity/100)
    if f.previewBadge then f.previewBadge.placed=false end
    UI.previewTag(f,c.ghost or (UI.sample and (f==meter or f.key=="chat")))
    local br,bg,bb=UI.grade(db.hud,.03,.047,.072)
    f.bg:SetTexture(br,bg,bb,UI.minimal(c) and .14 or db.hud.opacity/100)
    if f.key then
        local movable=UI.unlocked or (f.bar and UI.saved~=nil)
        if movable then
            if not f.handle then
                local b=button(f,0,0,68,function() end)
                if f.bar then UI.bindSelect(b,f.key) end
                fill(b,.035,.065,.09,.96)
                b:RegisterForDrag("LeftButton")
                b:SetScript("OnDragStart",function() UI.startMove(f) end)
                b:SetScript("OnDragStop",function() UI.finishMove(f) end)
                f.handle=b
            end
            local b=f.handle
            b:ClearAllPoints()
            if f.bar then
                local vertical=f:GetHeight()>f:GetWidth()
                local w=vertical and math.max(24,math.min(60,f:GetWidth())) or 62
                b:SetWidth(w);b.label:SetWidth(w)
                if vertical then
                    if c.y*UIParent:GetHeight()<24*c.scale then b:SetPoint("TOP",f,"BOTTOM",0,-2)
                    else b:SetPoint("BOTTOM",f,"TOP",0,2) end
                elseif c.x*UIParent:GetWidth()<(f:GetWidth()/2+w+3)*c.scale then
                    b:SetPoint("LEFT",f,"RIGHT",2,0)
                else b:SetPoint("RIGHT",f,"LEFT",-2,0) end
                caption(b,gold..(vertical and "#"..f.bar or "Bar "..f.bar),"Move action bar "..f.bar,"Drag any icon to move the row. Shift-drag to move one button.")
            else
                b:SetPoint("BOTTOM",f,"TOP",0,1)
                caption(b,gold..f.key,"Drag to move","Lock to resume normal clicks")
            end
        end
        if f.handle then show(f.handle,movable) end
    end
    if f.key then f:EnableMouse(UI.saved~=nil or UI.unlocked==true) end
end
local function active(c)
    return not c.hidden and (UI.saved or UI.unlocked or not c.combat or UnitAffectingCombat("player"))
end
local function reskin()
    local h=db.hud
    local a=palette[h.accent];mint=a[2]
    for t,kind in pairs(UI.fonts) do
        if t.SetFont and not t.fixed then
            local bold=kind=="GameFontNormal"
            local path=h.font==1 and fontRoot..(bold and "consolab.ttf" or "consola.ttf") or
                h.font==2 and "Fonts\\FRIZQT__.TTF" or "Fonts\\ARIALN.TTF"
            local ok,loaded=pcall(t.SetFont,t,path,h.size,"")
            if (not ok or not loaded) and t.SetFontObject then t:SetFontObject(kind) end
        end
    end
    stats.cfg=db.stats;statsLayout()
    for _,key in ipairs({"stats","meter"}) do
        local f=key=="stats" and stats or meter
        local c=UI.previewCfg(db[key]);f.cfg=c;f:SetWidth(c.width);visibility(f);decorate(f,c)
        f.head.bg:SetTexture(.075,.113,.164,UI.minimal(c) and .25 or 1)

        show(f.stripe,not UI.minimal(c))
        f.stripe:SetTexture(a[3],a[4],a[5],1)
    end
    for _,t in ipairs(meter.tabs) do t.line:SetTexture(a[3],a[4],a[5],1) end
    arrangeRows(meter)
end
UI.paint=paint


local function unitBuild(key)
    local f=base(key)
    f.face=rect(f,5,5,42,42,0,0,0)
    f.face:SetDrawLayer("ARTWORK")
    f.name=text(f,7,0,200,nil,"GameFontNormal")
    f.tracks={rect(f,0,0,1,1,0,0,0),rect(f,0,0,1,1,0,0,0)}
    f.hp=rect(f,0,0,1,18,0,0,0);f.hp:SetDrawLayer("BORDER")
    f.absorb=rect(f,0,0,1,3,0,0,0);f.absorb:SetDrawLayer("ARTWORK")
    f.incoming=rect(f,0,0,1,18,.19,.82,.59,.63);f.incoming:SetDrawLayer("ARTWORK")
    f.mp=rect(f,0,0,1,16,0,0,0);f.mp:SetDrawLayer("BORDER")
    f.cast=rect(f,0,0,1,16,0,0,0);f.cast:SetDrawLayer("BORDER")
    f.values={}
    for i=1,3 do f.values[i]=text(f,0,0,180,"CENTER") end
end
local function unitLayout(f,c)
    local x=c.portrait and not UI.minimal(c) and 51 or 5
    local w=c.width-x-5
    local swap=c.power and c.powerFirst
    local healthY=20+(swap and c.mpHeight+c.rowGap or 0)
    local powerY=20+(swap and 0 or c.hpHeight+c.rowGap)
    local bottom=20+c.hpHeight+(c.power and c.rowGap+c.mpHeight+2 or 0)
    f.baseHeight=bottom+4
    f:SetSize(c.width,f.baseHeight+(c.cast and not c.headerCast and 18 or 0))
    f.span=w
    f.name:ClearAllPoints();f.name:SetPoint("TOPLEFT",x,-1);f.name:SetWidth(w)
    show(f.face,c.portrait and not UI.minimal(c))
    local side=math.min(42,f.baseHeight-9)
    f.face:SetSize(side,side)
    for i,t in ipairs({f.hp,f.mp,f.cast}) do
        local y=i==1 and healthY or i==2 and powerY or c.headerCast and 2 or bottom
        local h=i==1 and c.hpHeight or i==2 and c.mpHeight or 16
        t:ClearAllPoints();t:SetPoint("TOPLEFT",x,-y);t:SetHeight(h)
        local v=f.values[i]
        v:ClearAllPoints();v:SetPoint("TOPLEFT",x+3,-y);v:SetSize(w-6,h)
        if i<3 then
            local track=f.tracks[i]
            track:ClearAllPoints();track:SetPoint("TOPLEFT",x,-y);track:SetSize(w,h)
            track:SetTexture(.006,.012,.026,c.trackOpacity/100)
            show(track,(i==1 or c.power) and c.trackOpacity>0)
            UI.fonts[v]=nil
            UI.plateFont(v,c,math.min(h,i==1 and c.hpSize or c.mpSize),c.outlineBars)
            v:SetJustifyH(({"LEFT","CENTER","RIGHT"})[i==1 and c.hpAlign or c.mpAlign])
        end
    end
    local fx=db.hud.healFX
    local tint=palette[fx.prediction]
    f.incoming:SetTexture(tint[3],tint[4],tint[5],fx.opacity/100)
    f.incoming:SetHeight(c.hpHeight)
    f.absorb:ClearAllPoints();f.absorb:SetPoint("BOTTOMLEFT",f.hp,"BOTTOMLEFT",0,0)
end
function UI.unitNumber(mode,cur,maxval,ratio,percent,compact)
    if mode==6 then return "" end
    local a,b=cur,maxval
    if compact then a=number(cur);b=number(maxval) end
    local pctText=maxval>0 and math.floor(100*ratio+.5).."%" or "-"
    if mode==2 then return tostring(a) end
    if mode==3 then return pctText end
    if mode==4 then return a.."  "..pctText end
    if mode==5 then
        local missing=math.max(0,maxval-cur)
        return missing>0 and "-"..(compact and number(missing) or missing) or "0"
    end
    return a.." / "..b..(percent and maxval>0 and "  "..pctText or "")
end
local function prediction(unit,now,c)
    local kit=DragonUI and DragonUI.UnitFrameLayersKit
    local guid=UnitGUID(unit)
    local shield,heals=0,0
    if not guid then return 0,0 end
    if c.shield then
        if UnitGetTotalAbsorbs then shield=UnitGetTotalAbsorbs(unit) or 0
        elseif kit and kit.absorb and kit.absorb.Unit_Total then
            local ok,value=pcall(kit.absorb.Unit_Total,guid)
            if ok then shield=tonumber(value) or 0 end
        end
    end
    if c.heals then
        if UnitGetIncomingHeals then heals=UnitGetIncomingHeals(unit) or 0
        elseif kit and kit.heal and kit.heal.GetHealAmount then
            local ok,value=pcall(kit.heal.GetHealAmount,kit.heal,guid,kit.heal.ALL_HEALS,now+3)
            if ok then heals=tonumber(value) or 0 end
        end
    end
    return shield,heals
end
-- The cast bar and timer strip share the client's actual millisecond window.
function UI.castWindow(unit,now)
    local name,_,_,art,start,finish,_,_,shield=UnitCastingInfo(unit)
    local channel=false
    if not name then
        name,_,_,art,start,finish,_,shield=UnitChannelInfo(unit);channel=true
    end
    if not name or not start or not finish or finish<=start then return end
    local left=math.min(finish-start,finish-now*1000)/1000
    if left<=0 then return end
    return name,art,left,(finish-start)/1000,channel,shield
end
local function unitUpdate(f,now,demo)
    local unit,c=f.key,f.cfg
    if not active(c) or not (demo or UnitExists(unit)) then f:Hide();return end
    f:Show()
    local hp=demo and 3240 or UnitHealth(unit)
    local maxHP=demo and 4800 or UnitHealthMax(unit)
    local power=demo and 72 or UnitPower(unit)
    local maxPower=demo and 100 or UnitPowerMax(unit)
    local testHP,testPower=UI.vitalDemo(unit)
    if testHP then hp=math.floor(maxHP*testHP);power=math.floor(maxPower*testPower) end
    local kind=demo and (unit=="pet" and UI.class=="HUNTER" and 2 or UnitPowerType("player") or 0) or UnitPowerType(unit)
    local res=resources[kind] or generic
    local shield,heals
    if demo then shield,heals=c.shield and 540 or 0,c.heals and 820 or 0
    else shield,heals=prediction(unit,now,c) end
    local name=demo and (unit=="player" and UnitName("player") or unit=="focus" and "Focus" or "Training target") or UnitName(unit)
    local level=(unit=="target" or unit=="focus") and (demo or not UnitCanAttack or UnitCanAttack("player",unit)) and UI.enemyLevel(unit,db.hud.plates,demo) or ""
    local extra=""
    if unit=="pet" then
        if demo then name="Companion" end
        local happiness=c.mood and UI.class=="HUNTER" and (demo and 3 or optional(GetPetHappiness))
        if happiness then extra=({[1]="  |cffff7766Unhappy|r",[2]="  |cffffce7dContent|r",[3]="  |cff76ebceHappy|r"})[happiness] or "" end
        if c.petTarget and (demo or UnitExists("pettarget")) then
            extra=extra..muted.." > "..(demo and "Enemy" or UnitName("pettarget") or "?")
        end
    end
    f.name:SetText((level~="" and level.." " or "")..mint..(name or unit)..(shield>0 and ("  |cffabeaff+"..number(shield)) or "")..extra)
    if c.portrait and not UI.minimal(c) then
        local guid=demo and "demo" or UnitGUID(unit)
        if f.guid~=guid then
            f.guid=guid
            if demo then f.face:SetTexture(unit=="pet" and "Interface\\Icons\\Ability_Hunter_Pet_Wolf" or select(3,GetSpellInfo(UI.classSpec[2])) or "Interface\\Icons\\INV_Misc_QuestionMark")
            else SetPortraitTexture(f.face,unit) end
        end
    end
    local function bar(t,v,cur,maxval,r,g,b)
        local ratio=maxval>0 and clamp(cur/maxval,0,1) or 0
        show(t,ratio>0)
        if ratio>0 then
            t:SetWidth(f.span*ratio)
            UI.vitalPaint(f,t,unit,t==f.hp and 1 or 2,ratio,f.span,r,g,b)
        else UI.hideVital(t) end
        local health=t==f.hp
        local mode=health and c.hpFormat or c.mpFormat
        local text=UI.unitNumber(mode,cur,maxval,ratio,c.percent,c.compactBars)
        local label=health and c.hpLabel and "HP  " or not health and c.mpLabel and res[1].."  " or ""
        v:SetText(mode==6 and "" or palette[health and c.hpInk or c.mpInk][2]..label..text.."|r")
    end
    local color=palette[c.color]
    if c.dynamicHP and maxHP>0 then
        color=palette[hp/maxHP<=.25 and 15 or hp/maxHP<=.55 and 8 or 10]
    end
    bar(f.hp,f.values[1],hp,maxHP,color[3]*.54,color[4]*.54,color[5]*.54)
    local gain=math.min(heals,maxHP-hp)
    show(f.incoming,gain>0 and maxHP>0)
    if gain>0 and maxHP>0 then
        f.incoming:ClearAllPoints()
        f.incoming:SetPoint("TOPLEFT",f.hp,"TOPLEFT",f.span*hp/maxHP,0)
        f.incoming:SetWidth(math.max(1,f.span*gain/maxHP))
    end
    show(f.absorb,shield>0 and maxHP>0)
    if shield>0 and maxHP>0 then
        f.absorb:SetTexture(.52,.92,1,1);f.absorb:SetWidth(f.span*math.min(1,shield/maxHP))
    end
    local powerTint=UI.tint(c.mpTint) or UI.tint(db.hud.powerTint)
    if c.power then bar(f.mp,f.values[2],power,maxPower,powerTint and powerTint[3]*.54 or res[2],
        powerTint and powerTint[4]*.54 or res[3],powerTint and powerTint[5]*.54 or res[4])
    else f.mp:Hide();UI.hideVital(f.mp);f.values[2]:SetText("") end
    local spell,art,left,span,channel
    if c.cast then
        if demo then spell,left,span="Cast preview",.6,2
        else spell,art,left,span,channel=UI.castWindow(unit,now) end
    end
    local casting=spell~=nil
    show(f.name,not (casting and c.headerCast))
    local height=f.baseHeight+(casting and not c.headerCast and 18 or 0)
    if f:GetHeight()~=height and UI.moving~=f then f:SetHeight(height) end
    if casting then
        local ratio=1-left/span
        f.cast:Show();f.cast:SetWidth(math.max(1,f.span*(channel and 1-ratio or ratio)))
        paint(f.cast,.66,.42,.09,.96)
        f.values[3]:SetText(spell.." "..("%.1fs"):format(left))
    else f.cast:Hide();f.values[3]:SetText("") end
end
local function slot(parent,i)
    local b=CreateFrame("Frame",nil,parent)
    b:EnableMouse(false);b.icon=fill(b,.09,.14,.18,1)
    b.time=text(b,0,0,30,"CENTER","GameFontNormal")
    b.time:ClearAllPoints();b.time:SetPoint("CENTER")
    b.note=text(b,0,0,30,"LEFT");b.note:ClearAllPoints();b.note:SetPoint("BOTTOMLEFT",2,-1)
    return b
end
local function slotAt(b,c,i,columns)
    local step=c.size+c.gap
    b:ClearAllPoints();b:SetSize(c.size,c.size)
    local col=(i-1)%columns
    if c.flow==2 then col=columns-1-col end
    b:SetPoint("TOPLEFT",3+col*step,-3-math.floor((i-1)/columns)*step)
    b.time:SetWidth(c.size);b.note:SetWidth(c.size)
end
local function clockText(left)
    if left<=0 then return "" end
    return left>=60 and math.ceil(left/60).."m" or tostring(math.ceil(left))
end
local function stripBuild(key,max)
    local f=base(key);f.slots={}
    for i=1,max do f.slots[i]=slot(f,i) end
    f.empty=text(f,4,0,120)
end
local function stripLayout(f,c,count,columns)
    local step=c.size+c.gap
    f:SetSize(6+columns*step-c.gap,6+math.ceil(count/columns)*step-c.gap)
    for i,b in ipairs(f.slots) do slotAt(b,c,i,columns);show(b,i<=count) end
    f.empty:SetWidth(f:GetWidth()-8)
end
local totemIDs={3599,8190,8227,30706,2894,8181,8075,8071,2484,5730,8143,2062,
    5394,5675,16190,8170,8184,8512,3738,8177,10595,6495,36936,66842,66843,66844}
local function learnedTotems()
    local known,byName={},{}
    for _,id in ipairs(totemIDs) do
        local name=GetSpellInfo(id)
        if name then byName[name]=id end
        if IsSpellKnown and IsSpellKnown(id) then known[id]=true end
    end
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellName then
        for tab=1,GetNumSpellTabs() do
            local _,_,offset,count=GetSpellTabInfo(tab)
            for i=offset+1,offset+count do
                local name=GetSpellName(i,BOOKTYPE_SPELL or "spell")
                if name and byName[name] then known[byName[name]]=true end
            end
        end
    end
    UI.known=known
end
local function bindingOptions(current)
    local list={""}
    if not SetOverrideBindingClick or not GetBindingAction then return list end
    for _,prefix in ipairs({"SHIFT-","CTRL-","ALT-",""}) do
        for i=1,12 do
            local k=prefix..(i<=9 and tostring(i) or i==10 and "0" or i==11 and "-" or "=")
            local action=GetBindingAction(k,true)
            if k==current or not action or action=="" or action:match("^CLICK EchoLedgerTotemKey") or action:match("^CLICK EchoLedgerAction_") then
                local used=false
                for j=1,6 do
                    local c=db.hud["totem"..j]
                    if c.bind==k and current~=k then used=true end
                    local row=cfg("bar"..j)
                    if not row.hidden and current~=k then
                        for index,key in pairs(row.bindings) do
                            if key==k and index<=row.count then used=true end
                        end
                    end
                end
                if not used then list[#list+1]=k end
            end
        end
    end
    return list
end
local function bindTotem(panel,c,b)
    if c.bind=="" or not SetOverrideBindingClick or not GetBindingAction then return end
    local old=GetBindingAction(c.bind,true)
    if old and old~="" then
        say(c.bind.." is already in use. Totem button remains clickable.");return
    end
    SetOverrideBindingClick(panel,false,c.bind,b:GetName(),"LeftButton")
end
-- Resolve the element from the native slot, not its visible order. Low level
-- shamans can have gaps, and each Call spell selects a different action page.
do
local calls=TOTEM_MULTI_CAST_SUMMON_SPELLS or {66842,66843,66844}
local function nativeAction(element)
    if not ActionButton_CalculateAction then return end
    for i=1,4 do
        local slot=_G["MultiCastSlotButton"..i]
        if slot and slot.GetID and slot:GetID()==element and slot.actionButton then
            return ActionButton_CalculateAction(slot.actionButton)
        end
    end
end
local function choices(i)
    if UI.rackCache and UI.rackCache[i] then return UI.rackCache[i] end
    local list={}
    if i<=4 then
        local spells={GetMultiCastTotemSpells(i)}
        for _,id in ipairs(spells) do
            if id>0 and GetSpellInfo(id) then list[#list+1]=id;UI.known[id]=true end
        end
    elseif i==5 then
        for page,id in ipairs(calls) do
            if UI.known[id] or (HasMultiCastActionPage and HasMultiCastActionPage(page)) then
                list[#list+1]=id;UI.known[id]=true
            end
        end
    elseif UI.known[36936] then list[1]=36936 end
    if UI.rackCache then UI.rackCache[i]=list end
    return list
end
function UI.usingRack()
    return shaman and db.hud.replace and db.hud.original.Totems and db.hud.rack
        and GetMultiCastTotemSpells and SetMultiCastSpell and ActionButton_CalculateAction
end
function UI.totemWidth(c)
    if c.look==2 then return c.nameWidth end
    if c.look==3 then return c.nameWidth+c.size end
    return c.size
end
function UI.rackConfig(i,c)
    local list=choices(i)
    local page=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
    local action=i<=4 and nativeAction(i)
    local id=c["page"..page]
    if action and GetActionInfo then
        local kind,n=GetActionInfo(action)
        if kind=="spell" and n and n>0 then id=n end
    end
    if i==5 then id=calls[page] elseif i==6 then id=36936 end
    local selected
    for _,spell in ipairs(list) do
        if spell==id or (id and id>0 and GetSpellInfo(spell)==GetSpellInfo(id)) then selected=spell end
    end
    -- Some client builds expose a spellbook index instead of the spell ID.
    if not selected and action and id~=0 and GetActionTexture then
        local art=GetActionTexture(action)
        for _,spell in ipairs(list) do
            if art and art==select(3,GetSpellInfo(spell)) then selected=spell;break end
        end
    end
    local suggested=not selected and id~=0 and i<=4
    if suggested then
        for _,spell in ipairs(list) do
            if spell==c.spell or GetSpellInfo(spell)==GetSpellInfo(c.spell) then selected=spell;break end
        end
    end
    if not selected and id~=0 then selected=list[1] end
    local display={hidden=#list==0,spell=selected or 0,rack=true,combat=false,suggested=suggested}
    -- Legacy standalone button coordinates don't belong to the flyout row.
    if not c.rackMoved then
        local top=.86
        for n=1,3 do
            local bar=cfg("bar"..n)
            if not bar.hidden and bar.y>.55 then top=math.min(top,bar.y) end
        end
        local left,width,tall=0,0,0
        for n=1,6 do
            local t=cfg("totem"..n)
            if n==i then left=width end
            if not t.rackMoved and (UI.peek or #choices(n)>0) then
                width=width+(UI.totemWidth(t)+6)*t.scale
                tall=math.max(tall,(t.size+6)*t.scale)
            end
        end
        local w=(UI.totemWidth(c)+6)*c.scale
        display.x=.5+(left+w/2-width/2)/UIParent:GetWidth()
        display.y=math.max(.15,top-(tall+7)/UIParent:GetHeight())
    end
    return setmetatable(display,{__index=c,__newindex=c})
end
local queued={}
local function pick(i,id)
    if UI.saved or UI.unlocked then return end
    local page=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
    if locked() then
        local old=queued[i]
        if old and old.id==id then
            queued[i]=nil;say("Totem change cancelled.")
        else
            queued[i]={id=id,page=page}
            say((id==0 and "Clear slot" or GetSpellInfo(id)).." queued for after combat. Select again to cancel.")
        end
        return
    end
    if i==5 then
        for p,spell in ipairs(calls) do
            if id==spell and ChangeMultiCastActionPage then ChangeMultiCastActionPage(p) end
        end
    else
        local action=nativeAction(i)
        if not action then say("This totem slot is not ready yet.");return end
        local ok,result=pcall(SetMultiCastSpell,action,id)
        if not ok or result==false then say("The game declined this totem assignment.");return end
        cfg("totem"..i)["page"..page]=id
    end
    UI.pending=true;UI.recheck=.5
end
function UI.flushRack()
    if locked() or not next(queued) then return end
    local page=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
    -- Apply assignments to the set the player was viewing, then switch sets.
    for i=1,5 do
        local job=queued[i]
        if job then
            queued[i]=nil
            local known=job.id==0
            for _,id in ipairs(choices(i)) do if id==job.id then known=true end end
            if known and UI.usingRack() and (i==5 or page==job.page) then pick(i,job.id)
            else say("Skipped a queued change because the spell or Call set changed.") end
        end
    end
end
local fly
function UI.closeRack()
    if fly then fly:Hide();fly.owner=nil end
end
local function open(f)
    if UI.unlocked or UI.saved then return end
    if fly and fly.owner==f then UI.closeRack();return end
    if not fly then
        fly=CreateFrame("Frame","EchoLedgerTotemPicker",UIParent)
        fly:SetFrameStrata("DIALOG");fly:SetClampedToScreen(true);fly:EnableMouse(true)
        fly.buttons={};fill(fly,.015,.035,.048,.99)
        local close=button(fly,2,1,36,UI.closeRack)
        caption(close,gold.."v","Close")
    end
    local list=choices(f.index)
    if f.index<=4 then table.insert(list,1,0) end
    fly.owner=f;fly:ClearAllPoints();fly:SetPoint("BOTTOM",f.arrow,"TOP",0,1)
    fly:SetSize(40,26+38*#list);fly:SetScale(f:GetScale())
    for _,b in ipairs(fly.buttons) do b:Hide() end
    for j,id in ipairs(list) do
        local b=fly.buttons[j]
        if not b then
            b=CreateFrame("Button",nil,fly);fly.buttons[j]=b
            b:SetSize(36,36);b:SetPoint("BOTTOM",0,3+(j-1)*38)
            b.rim=fill(b,.1,.2,.17)
            b.art=rect(b,2,2,32,32,1,1,1);b.art:SetDrawLayer("ARTWORK")
            UI.highlight(b)
            local function drawHelp(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                if self.id>0 and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(self.id)
                else GameTooltip:SetText(self.id==0 and "Clear slot" or GetSpellInfo(self.id)) end
                if locked() then GameTooltip:AddLine("Queue for after combat. Select twice to cancel.",1,.78,.28,true) end
                GameTooltip:Show()
            end
            b:SetScript("OnEnter",function(self) UI.hover(self,true);UI.helpEnter(self,drawHelp) end)
            b:SetScript("OnLeave",UI.leaveButton)
            b:SetScript("OnClick",function(self)
                local i=fly.owner.index;UI.closeRack();pick(i,self.id)
            end)
        end
        b.id=id
        b.art:SetTexture(id==0 and "Interface\\Buttons\\UI-GroupLoot-Pass-Up" or select(3,GetSpellInfo(id)))
        if queued[f.index] and queued[f.index].id==id then b.rim:SetTexture(1,.68,.15,1)
        elseif f.cfg.spell==id and not f.cfg.suggested then b.rim:SetTexture(.22,1,.46,1) else b.rim:SetTexture(.15,.26,.29,1) end
        b:Show()
    end
    fly:Show()
end
function UI.rackArrow(f,c)
    if not c.rack or f.index==6 or c.hidden or UI.unlocked or UI.saved then
        if f.arrow then f.arrow:Hide() end
        return
    end
    if not f.arrow then
        local b=button(f,0,0,32,function() open(f) end)
        f.arrow=b;b:ClearAllPoints();b:SetPoint("BOTTOM",f,"TOP",0,0)
        b:SetHeight(16);b.label:ClearAllPoints();b.label:SetPoint("CENTER")
        fill(b,.026,.067,.078,.98)
        caption(b,gold.."^",({"Fire","Earth","Water","Air","Call set"})[f.index],"Combat changes are queued until combat ends.")
    end
    f.arrow:SetWidth(math.min(32,UI.totemWidth(c)+4))
    f.arrow:Show()
end
end
-- Interpolate only the icon texture between gameplay updates. Countdown
-- text and hotkeys remain legible, and range/resource colors are preserved.
do
    local fading,glowing={},{}
    local function brightness(left,span)
        local c=db.hud.cooldownFx
        local p=1-clamp(left/span,0,1)
        if c.curve==2 then p=p*p*(3-2*p)
        elseif c.curve==3 then p=p*p
        elseif c.curve==4 then p=p<1 and 0 or 1
        elseif c.curve==5 then return 1 end
        return p+(1-p)*c.floor/100
    end
    local function paintIcon(b,left)
        local factor=brightness(left,b.fadeSpan)
        if b.shade then b.shade:SetAlpha(1-factor)
        elseif b.icon.SetVertexColor then
            b.icon:SetVertexColor(b.tintR*factor,b.tintG*factor,b.tintB*factor)
        else b.icon:SetAlpha(factor) end
    end
    local function glow(b,now)
        local c=db.hud.cooldownFx
        local p=(now-glowing[b])*1000/c.length
        if not c.glow or p>=1 or p<0 then
            if b.readyEdge then b.readyEdge:Hide() end
            glowing[b]=nil;return
        end
        local owner=b.box or b
        if not b.readyEdge then
            local edge=owner:CreateTexture(nil,"OVERLAY")
            edge:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            edge:SetPoint("CENTER",owner,"CENTER")
            if edge.SetBlendMode then edge:SetBlendMode("ADD") end
            b.readyEdge=edge
        end
        local edge=b.readyEdge
        local color=palette[c.color]
        if edge.red~=color[3] or edge.green~=color[4] or edge.blue~=color[5] then
            edge.red,edge.green,edge.blue=color[3],color[4],color[5]
            if edge.SetVertexColor then edge:SetVertexColor(edge.red,edge.green,edge.blue) end
        end
        local w,h=owner:GetWidth() or 36,owner:GetHeight() or 36
        if edge.ownerW~=w or edge.ownerH~=h then
            edge.ownerW,edge.ownerH=w,h;edge:SetSize(w*1.75,h*1.75)
        end
        edge:SetAlpha(c.strength/100*math.min(1,p*8)*(1-p*p))
        if not edge:IsShown() then edge:Show() end
    end
    function UI.cooldownIcon(b,now,left,duration,r,g,blue,source)
        if source~=b.fadeSource then
            b.fadeSource=source;b.wasCooling=nil;fading[b]=nil;glowing[b]=nil
            if b.readyEdge then b.readyEdge:Hide() end
        end
        if left>0 then
            fading[b]=now+left;b.wasCooling=now+left
            if glowing[b] then glowing[b]=nil;b.readyEdge:Hide() end
        elseif b.wasCooling then
            fading[b]=nil
            if source and now-b.wasCooling<.5 and db.hud.cooldownFx.glow then glowing[b]=now end
            b.wasCooling=nil
        end
        b.tintR,b.tintG,b.tintB=r or 1,g or 1,blue or 1
        b.fadeSpan=duration and duration>0 and duration or 1
        if b.icon then b.icon:SetAlpha(1) end
        paintIcon(b,left)
        if glowing[b] then glow(b,now) end
    end
    function UI.fadeIcons()
        if not next(fading) and not next(glowing) then return end
        local now=GetTime()
        for b,finish in pairs(fading) do
            -- Instant and unshaded modes have no intermediate frames.
            local curve=db.hud.cooldownFx.curve
            if finish<=now or curve<4 then paintIcon(b,finish-now) end
            if finish<=now then fading[b]=nil end
        end
        for b in pairs(glowing) do glow(b,now) end
    end
end
local function totemUpdate(f,now,demo)
    local c=f.cfg
    local name,_,icon=GetSpellInfo(c.spell)
    local b=f.slots[1]
    local known=UI.known[c.spell]
    if c.look==2 or (c.rack and c.spell==0) then
        b.icon:SetTexture(.06,.17,.19,1)
    else b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark") end
    local left,cd,span,duration=0,0,1,1
    if demo then
        left=8-now%8;span=8;cd=math.max(0,5-now%8);duration=5
    elseif known and name then
        local start,d,enabled=GetSpellCooldown(name)
        if enabled~=0 and start and d and d>1.5 then cd=math.max(0,start+d-now);duration=d end
        if GetTotemInfo then
            for i=1,4 do
                local up,n,s,t,art=GetTotemInfo(i)
                if up and t and t>0 and (n==name or (icon and art==icon)) then
                    left=math.max(0,s+t-now);span=t;break
                end
            end
        end
    end
    local pulse=c.motion and left>0 and left<=db.hud.warning
    UI.cooldownIcon(b,now,cd,duration,nil,nil,nil,c.motion and c.spell or nil)
    if not known and not demo then b.icon:SetAlpha(.32) end
    b.time:SetText(c.timer and cd>0 and "|cffffac57"..clockText(cd) or "")
    b.note:SetText("")
    local element=({"Fire","Earth","Water","Air","Call","Recall"})[f.index]
    local w=UI.totemWidth(c)
    if c.look~=1 then
        local label=c.spell==0 and element or (name or element):gsub(" Totem$","")
        local short=c.look==2 and c.timer and cd>0
        f.spellName:SetWidth(math.max(10,c.nameWidth-(short and 34 or 6)))
        f.spellName:SetText((known and (left>0 and mint or "|cffe4f2ff") or muted)..label)
    elseif not demo and not known then b.time:SetText(c.rack and element or "–") end
    show(f.life,left>0);show(f.wait,cd>0);show(f.glow,pulse)
    if left>0 then f.life:SetWidth(math.max(1,w*clamp(left/span,0,1))) end
    if cd>0 then f.wait:SetWidth(math.max(1,w*clamp(cd/duration,0,1))) end
    if pulse then f.glow:SetAlpha(.22+.18*math.cos(now*db.hud.pulseSpeed)) end
    local label=c.bind:gsub("SHIFT%-","S-"):gsub("CTRL%-","C-"):gsub("ALT%-","A-")
    local keys=c.keyText and not UI.minimal(c) and c.size>=28 and c.look~=2
    f.hotkey:SetText(keys and gold..label or "")
    f.tag:SetText(UI.saved and c.look==1 and c.size>=32 and label=="" and ("#"..f.index) or "")
end
local function totemBuild(i)
    local key="totem"..i
    stripBuild(key,1)
    local f=UI.widgets[key];f.index=i
    local b=f.slots[1]
    f.life=rect(b,0,0,1,3,.18,1,.62);f.life:SetDrawLayer("ARTWORK")
    f.life:ClearAllPoints();f.life:SetPoint("BOTTOMLEFT")
    f.wait=rect(b,0,0,1,3,1,.6,.18);f.wait:SetDrawLayer("ARTWORK")
    f.glow=fill(b,.55,1,.75,.9);f.glow:SetDrawLayer("BORDER")
    f.hotkey=text(b,0,0,42,"RIGHT")
    f.tag=text(b,1,0,40)
    f.spellName=text(b,0,0,100,"CENTER","GameFontNormal")
    if f.spellName.SetWordWrap then f.spellName:SetWordWrap(false) end
end

local secure={}
local function sourceButton(c,i)
    if c.external then return _G["DragonUI_ExtraBarButton"..i] end
    if c.paged then return _G["ActionButton"..i] end
end
local function slotID(c,i)
    if c.paged then
        local native=sourceButton(c,i)
        local page=native and native.GetAttribute and tonumber((native:GetAttribute("actionpage")))
        if page and page>0 then return (page-1)*12+i end
        if native and ActionButton_GetPagedID then return ActionButton_GetPagedID(native) end
        if native and native.action then return native.action end
        return ((GetActionBarPage and GetActionBarPage() or 1)-1)*12+i
    end
    return c.slot+i-1
end
local function keyText(c,i,id)
    if not GetBindingKey and not c.bindings[i] then return "" end
    local action
    if c.external then action="CLICK DragonUI_ExtraBarButton"..i..":LeftButton"
    elseif c.paged then action="ACTIONBUTTON"..i
    else
        for n=1,5 do
            local first=barSlots[n]
            if id>=first and id<first+12 then action=barKeys[n]..(id-first+1);break end
        end
    end
    local key=c.bindings[i] or (action and GetBindingKey and GetBindingKey(action))
    return key and (key:gsub("SHIFT%-","S"):gsub("CTRL%-","C"):gsub("ALT%-","A"):gsub("NUMPAD","N"):gsub("BUTTON","M")) or ""
end
local function editAction(b,drop)
    local c=b.config
    if locked() or UI.unlocked or UI.saved or not c or not c.editSlots or c.external then return end
    if drop then
        if PlaceAction and GetCursorInfo and GetCursorInfo() then PlaceAction(slotID(c,b.index)) end
    elseif PickupAction and IsShiftKeyDown and IsShiftKeyDown() then
        PickupAction(slotID(c,b.index))
    end
end
local function anchorSlot(b,c,i)
    local pin=c.pins[i]
    b:SetScale(pin and pin.scale or 1)
    b:ClearAllPoints()
    if pin then
        b:SetPoint("CENTER",UIParent,"BOTTOMLEFT",pin.x*UIParent:GetWidth()/c.scale/b:GetScale(),pin.y*UIParent:GetHeight()/c.scale/b:GetScale())
    else
        local n=c.reverse and i<=c.count and c.count+1-i or i
        local cols=math.min(c.columns,c.count)
        b:SetPoint("TOPLEFT",3+(n-1)%cols*(c.size+c.gap),-3-math.floor((n-1)/cols)*(c.size+c.gap))
    end
end
local function slotDrag(f,b,i)
    b.slotOwner=f;b.dockIndex=i
    b:SetMovable(true);b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",function()
        local target=(IsShiftKeyDown and IsShiftKeyDown()) and b or f
        UI.startMove(target)
        if UI.moving==target then b.dragTarget=target end
    end)
    b:SetScript("OnDragStop",function()
        local target=b.dragTarget;b.dragTarget=nil
        if target then UI.finishMove(target) end
    end)
    b.finishSlot=function(reset)
        local c=f.cfg
        if not locked() then
            UI.setDock(b)
            if reset then c.pins[i]=nil
            else
                local x,y=b:GetCenter()
                if x and y then
                    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
                    local scale=b:GetScale()
                    local a={x=x*c.scale*scale/sw,y=y*c.scale*scale/sh,scale=scale}
                    if c.snap then
                        local side=c.size*c.scale*scale
                        local p={x=a.x,y=1-a.y-side/(2*sh)}
                        local _,_,_,link=UI.snapFrame(b,p,side,side,true)
                        UI.setDock(b,link)
                        a.x=p.x;a.y=1-p.y-side/(2*sh)
                    end
                    local dx,dy=c.size*c.scale*scale/2/sw,c.size*c.scale*scale/2/sh
                    a.x=clamp(a.x,dx,1-dx);a.y=clamp(a.y,dy,1-dy)
                    c.pins[i]=a
                end
            end
        end
        anchorSlot(b,c,i)
        local p=secure[f.key]
        if UI.unlocked and not locked() and p and p.committed then anchorSlot(p.keys[i],c,i) end
        UI.sync()
    end
    UI.bindSelect(b,f.key,function(_,key)
        if key=="RightButton" and (UI.unlocked or UI.saved) and not locked() then
            UI.remember();b.finishSlot(true)
        end
    end)
end
local function actionLayout(key)
    local f=UI.widgets[key];local c=f.cfg
    local solo=f.index
    if solo then f.hotkey:SetWidth(c.size);UI.rackArrow(f,c) end
    local cols=math.min(c.columns,c.count)
    stripLayout(f,c,c.count,cols)
    if solo then
        local b=f.slots[1]
        local w=UI.totemWidth(c)
        f:SetWidth(w+6);b:SetWidth(w)
        b.icon:ClearAllPoints();b.icon:SetPoint("TOPLEFT");b.icon:SetSize(c.look==2 and w or c.size,c.size)
        f.spellName:ClearAllPoints();f.spellName:SetPoint("LEFT",b,"LEFT",(c.look==3 and c.size or 0)+3,0)
        show(f.spellName,c.look~=1)
        b.time:ClearAllPoints()
        if c.look==2 then b.time:SetWidth(31);b.time:SetPoint("RIGHT",-1,0)
        else b.time:SetPoint("LEFT",b,"LEFT",0,0) end
    else
        for i,v in ipairs(f.slots) do
            if i<=c.count then anchorSlot(v,c,i) end
            v.slotNumber=nil
            v:EnableMouse(UI.unlocked or UI.saved~=nil)
            local inset=UI.minimal(c) and 0 or 2
            v.icon:ClearAllPoints();v.icon:SetPoint("TOPLEFT",inset,-inset);v.icon:SetPoint("BOTTOMRIGHT",-inset,inset)
            v.icon:SetDrawLayer("BORDER")
            show(v.basePlate,not UI.minimal(c))
            v.keyLabel:ClearAllPoints();v.keyLabel:SetPoint("TOPRIGHT",-2,-1)
            v.keyLabel:SetWidth(c.size-2);v.countLabel:SetWidth(c.size-2)
            if v.icon.SetTexCoord then
                local z=c.zoom/100;v.icon:SetTexCoord(z,1-z,z,1-z)
            end
        end
    end
    show(f,not c.hidden)
    if locked() then UI.pending=true;return end
    local panel=secure[key]
    local enabled=not c.hidden and (not solo or UI.known[c.spell])
    if not panel and enabled and not UI.saved then
        panel=CreateFrame("Frame",nil,UIParent)
        panel:SetFrameStrata("MEDIUM");panel:SetClampedToScreen(true)
        panel.keys={};secure[key]=panel
        for i=1,(solo and 1 or 12) do
            local b=CreateFrame("Button",solo and "EchoLedgerTotemKey"..solo or "EchoLedgerAction_"..key.."_"..i,panel,"SecureActionButtonTemplate")
            if solo then b:RegisterForClicks("LeftButtonUp")
            else
                b:RegisterForClicks("AnyUp");b:RegisterForDrag("LeftButton")
                b.index=i
                b:SetScript("OnDragStart",function(self) editAction(self,false) end)
                b:SetScript("OnReceiveDrag",function(self) editAction(self,true) end)
            end
            b:SetAttribute("type",solo and "spell" or "action")
            UI.highlight(b)
            local function drawHelp(self)
                if solo then
                    GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(GetSpellInfo(self.id) or "Totem")
                    if panel.cfg.bind~="" then GameTooltip:AddLine(panel.cfg.bind,1,.8,.36) end
                    if panel.cfg.suggested then GameTooltip:AddLine("Direct cast only. Use the arrow to assign to your Call set.",1,.78,.34,true) end
                    GameTooltip:AddLine("Orange: cooldown   Green: active",.7,.85,1);GameTooltip:Show()
                elseif self.config.external then
                    local source=sourceButton(self.config,self.index)
                    local hint=source and source.GetScript and source:GetScript("OnEnter")
                    if hint then self.helpSource=source;hint(source) end
                else
                    local slot=slotID(self.config,self.index)
                    if HasAction(slot) then GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetAction(slot) end
                end
            end
            b:SetScript("OnEnter",function(self) UI.hover(self,true);UI.helpEnter(self,drawHelp) end)
            b:SetScript("OnLeave",UI.leaveButton)
            panel.keys[i]=b
        end
    end
    if panel then
        if (UI.saved or UI.unlocked) and RegisterStateDriver and UnregisterStateDriver then
            if not panel.preview and panel.committed then
                RegisterStateDriver(panel,"visibility","[combat] show; hide")
                panel.preview=true
            end
            return
        end
        if panel.preview then UnregisterStateDriver(panel,"visibility");panel.preview=nil end
        panel:Hide()
        panel.committed=not (UI.saved or UI.unlocked) and enabled or false
        if panel.committed then
            panel.cfg=c;panel:SetSize(f:GetWidth(),f:GetHeight());place(panel)
            panel:SetFrameLevel(f:GetFrameLevel()+5)
            for i,b in ipairs(panel.keys) do
                if solo then
                    b.id=c.spell;b:SetAttribute("spell",(GetSpellInfo(c.spell)))
                    bindTotem(panel,c,b)
                else
                    b.config=c;b.id=slotID(c,i)
                    local src=sourceButton(c,i)
                    b:SetAttribute("type",src and "click" or "action")
                    b:SetAttribute("clickbutton",src)
                    b:SetAttribute("action",b.id)
                    local shortcut=c.bindings[i]
                    if shortcut and i<=c.count and (not c.external or src) and GetBindingAction and SetOverrideBindingClick then
                        local conflict=GetBindingAction(shortcut,true)
                        if not conflict or conflict=="" then
                            SetOverrideBindingClick(panel,false,shortcut,"EchoLedgerAction_"..key.."_"..i,"LeftButton")
                            panel.bound=true
                        else say(shortcut.." is occupied. Skipped "..key.." button "..i..".") end
                    end
                end
                b:SetSize(solo and UI.totemWidth(c) or c.size,c.size)
                if solo then b:ClearAllPoints();b:SetPoint("TOPLEFT",3,-3)
                else anchorSlot(b,c,i) end
                show(b,i<=c.count and (not c.external or sourceButton(c,i)))
            end
            panel:Show()
        end
    end
    show(f,not c.hidden)
end
local function actionUpdate(f,now)
    local c=f.cfg
    if c.hidden then return end
    local minimal=UI.minimal(c)
    local accent=palette[c.accent-1] or palette[db.hud.accent]
    -- Art and charges are event-driven. Recheck silent macro changes periodically.
    local refreshArt=f.artVersion~=UI.artVersion or not f.artDue or now>=f.artDue
    if refreshArt then f.artVersion=UI.artVersion;f.artDue=now+1 end
    local refreshCount=refreshArt or f.countVersion~=UI.countVersion
    f.countVersion=UI.countVersion
    for i=1,c.count do
        local b,id=f.slots[i],slotID(c,i)
        local icon,start,duration,count,enabled
        if c.external then
            local src=sourceButton(c,i)
            if src and src.icon and src.icon:IsShown() then
                icon=src.icon:GetTexture()
                if src.cooldown and src.cooldown.GetCooldownTimes then
                    local a,d=src.cooldown:GetCooldownTimes()
                    if a and d then start,duration=a/1000,d/1000 end
                end
            end
        else
            local read=refreshArt or b.slotNumber~=id
            icon=b.artwork
            if read then
                icon=GetActionTexture(id)
                if type(icon)=="string" and icon:lower():find("questionmark",1,true) then
                    icon=UI.toolActionIcon(id) or icon
                end
            end
            if icon then
                start,duration,enabled=GetActionCooldown(id)
                if c.stacks and GetActionCount then
                    if read or refreshCount then count=GetActionCount(id) else count=b.stackCount end
                end
            end
        end
        local visible=not not (icon or c.showEmpty or UI.saved or UI.unlocked)
        local changed=b.slotNumber~=id or b.artwork~=icon
        if changed then
            b.slotNumber=id;b.artwork=icon
            b.sourceKey=icon and (id..":"..icon)
            if icon then b.icon:SetTexture(icon) else b.icon:SetTexture(.09,.125,.17,.60) end
            show(b.shine,icon and not minimal)
            b.note:SetText(c.numbers and not minimal and ("|cffffde93"..(c.external and i or id)) or "")
        end
        if changed or visible~=b.wasVisible then show(b,visible);b.wasVisible=visible end
        local selected=icon and not c.external and IsCurrentAction and IsCurrentAction(id)
        if changed or b.selectedAction~=selected then
            b.selectedAction=selected
            if selected then b.basePlate:SetTexture(1,.79,.31,1)
            elseif icon then b.basePlate:SetTexture(accent[3]*.40,accent[4]*.40,accent[5]*.40,.92)
            else b.basePlate:SetTexture(.022,.035,.057,.92) end
        end
        local left=enabled~=0 and start and duration and duration>1.5 and start+duration-now or 0
        local r,g,blue=1,1,1
        if icon and c.usable and not c.external and IsUsableAction then
            local ok,mana=IsUsableAction(id)
            if mana then r,g,blue=.38,.55,1
            elseif not ok then r,g,blue=.45,.45,.45
            elseif IsActionInRange and IsActionInRange(id)==0 then r,g,blue=1,.35,.32 end
        end
        if changed or left>0 or b.wasCooling or b.tintR~=r or b.tintG~=g or b.tintB~=blue then
            UI.cooldownIcon(b,now,left,duration,r,g,blue,b.sourceKey)
        end
        if changed or b.keyVersion~=UI.keyVersion then
            b.keyVersion=UI.keyVersion
            b.keyLabel:SetText(c.keys and not minimal and keyText(c,i,id) or "")
        end
        if changed or b.stackCount~=count then
            b.stackCount=count
            b.countLabel:SetText(c.stacks and count and count>1 and tostring(count) or "")
        end
        local timer=c.timer and left>0 and clockText(left) or ""
        if changed or b.timerText~=timer then b.time:SetText(timer);b.timerText=timer end
        local progress=c.progress and left>0
        if changed or b.progressVisible~=progress then
            show(b.line,progress);b.progressVisible=progress
            if progress then b.line:SetTexture(accent[3],accent[4],accent[5],.95) end
        end
        if progress then b.line:SetWidth(math.max(1,c.size*clamp(left/duration,0,1))) end
    end
end

-- Resolve transient aura placeholders without caching a failed lookup.
function UI.auraArt(icon,id,name)
    local function usable(t)
        if type(t)=="number" then return t>0 and t~=134400 end
        return type(t)=="string" and t~="" and not t:lower():find("questionmark",1,true)
    end
    if usable(icon) then return icon end
    if id and id>0 then
        local _,_,art=GetSpellInfo(id)
        if usable(art) then return art end
    end
    if name and GetSpellTexture then
        local art=GetSpellTexture(name)
        if usable(art) then return art end
    end
    return "Interface\\Icons\\INV_Misc_PocketWatch_01"
end
do
local schools={"Holy","Fire","Nature","Frost","Shadow","Arcane"}
local ranks={elite="Elite",rare="Rare",rareelite="Rare elite",worldboss="Boss",normal="Normal",trivial="Trivial",minus="Minor"}
local rankTint={elite="|cffffca65",rare="|cff87ceff",rareelite="|cffe3a1ff",worldboss="|cffff786b"}
function UI.classification(u)
    if UnitIsPlayer and UnitIsPlayer(u) then return end
    if UI.bossNames and UI.bossNames[UnitName(u)] then return "worldboss" end
    return UnitClassification and UnitClassification(u)
end
function UI.rankLabel(rank,c,short)
    if not c.rank or not ranks[rank] or not (rankTint[rank] or c.commonRanks) then return "" end
    return (rankTint[rank] or muted)..(short and rank=="rareelite" and "Rare+" or ranks[rank]).."|r"
end
function UI.enemyLevel(unit,c,demo,short)
    local tag=UI.rankLabel(demo and "elite" or UI.classification(unit),c,short)
    if not c.level then return tag end
    local me=UnitLevel("player") or 0
    local level=demo and me+3 or UnitLevel(unit) or 0
    local diff=level-me
    local s=level<0 and "Lv ??" or level==0 and "" or (short and "" or "Lv ")..level
    if not short and c.delta and level>0 and me>0 and diff~=0 then s=s..string.format(" (%+d)",diff) end
    local tint=(level<0 or diff>=3) and "|cffff786b" or diff>0 and gold or diff<0 and mint or "|cffffffff"
    if s=="" then return tag end
    return tint..s.."|r"..(tag~="" and " "..tag or "")
end
local function weakness(unit)
    if not UnitResistance then return end
    local low,high,which,ties
    for i,school in ipairs(schools) do
        local _,res=UnitResistance(unit,i)
        if type(res)~="number" then return end
        if not low or res<low then low=res;which=school;ties=1
        elseif res==low then ties=ties+1 end
        high=math.max(high or res,res)
    end
    -- A zero or equal reading is common with unavailable creature stats.
    if ties==1 then
        if low<0 then return "Weak: "..which.." "..low end
        if high>low then return "Lowest res: "..which.." "..low end
    end
end
local function chip(b,c,good)
    b:SetSize(c.size,c.size)
    b.band=rect(b,0,0,c.size,2,good and .22 or 1,good and .95 or .28,good and .65 or .24)
    b.band:SetDrawLayer("OVERLAY");b.band:ClearAllPoints();b.band:SetPoint("BOTTOMLEFT");b.band:SetPoint("BOTTOMRIGHT")
    b.time:ClearAllPoints();b.time:SetPoint("BOTTOM",0,2)
    b.note:ClearAllPoints();b.note:SetPoint("TOPRIGHT",-1,0);b.note:SetJustifyH("RIGHT")
end
local function iconSide(c)
    return c.iconMode==1 and math.max(14,c.size-5) or c.size
end
local function entry(f,c,i,good,icon,count,expires,now)
    local list=good and f.benefits or f.slots
    local b=list[i]
    if not b then b=slot(f,i);list[i]=b end
    if not b.band then chip(b,c,good) end
    local side=iconSide(c)
    if b.side~=side or b.styleVersion~=UI.plateVersion or not b.styled then
        b.styled=true;b.styleVersion=UI.plateVersion
        local tone=palette[good and c.buffTint or c.badTint]
        b.band:SetTexture(tone[3],tone[4],tone[5],.95)
        b.band:SetHeight(c.iconMode==1 and 1 or 2)
        show(b.band,c.iconMode~=3)
        local d=c.zoom/100
        if b.icon.SetTexCoord then b.icon:SetTexCoord(d,1-d,d,1-d) end
        b.icon:SetAlpha(c.dimIcons/100)
        b.side=side;b:SetSize(side,side)
        local font=clamp(math.floor(side*.45),9,15)
        for _,t in ipairs({b.time,b.note}) do
            UI.fonts[t]=nil;t:SetSize(side,font+2);UI.plateFont(t,c,font,true)
        end
    end
    b.icon:SetTexture(icon)
    local left=expires and expires-now or 0
    b.time:SetText(c.times and left>0 and (c.expire==0 or left<=c.expire) and clockText(left) or "")
    b.note:SetText(c.stacks and count and count>1 and tostring(count) or "")
    b:Show()
end
local function row(f,c,list,n,y,w,start,total)
    local pitch=iconSide(c)+c.gap
    total=total or n
    for i,b in ipairs(list) do
        if i>n then b:Hide()
        else
            local index=(start or 0)+i
            local x=(w-total*pitch+c.gap)/2+(c.flow==2 and total-index or index-1)*pitch
            if b.ex~=x or b.ey~=y then
                b:ClearAllPoints();b:SetPoint("TOPLEFT",x,-y);b.ex=x;b.ey=y
            end
        end
    end
    return n>0 and y+pitch or y
end
function UI.enemyUpdate(f,now,demo)
    local c,u=f.cfg,f.token or "target"
    if not active(c) then f:Hide();return end
    local valid=UnitExists(u) and (not UnitCanAttack or UnitCanAttack("player",u))
    if not valid and not demo and not UI.saved and not UI.unlocked then f:Hide();return end
    demo=demo or not valid
    f.example=demo
    if not f.benefits then
        f.benefits={}
        f.info=text(f,0,0,160,"CENTER");f.weak=text(f,0,0,160,"CENTER")
        UI.fonts[f.info]=nil;UI.fonts[f.weak]=nil
        UI.plateFont(f.info,c,12,true);UI.plateFont(f.weak,c,11,true)
        if f.token then f.bg=fill(f,.018,.03,.046,.83) end
    end
    local good,bad=0,0
    local mode=(f.token or f.plateDemo and UI.previewCrowd) and c.otherEffects or c.targetEffects
    local maxGood=c.buffs and (mode==1 or mode==3) and math.min(c.limit,c.goodMax) or 0
    local maxBad=c.debuffs and (mode==1 or mode==2) and math.min(c.limit,c.badMax) or 0
    local weak
    if demo then
        good=math.min(maxGood,2)
        bad=math.min(maxBad,3)
        for i=1,good do entry(f,c,i,true,select(3,GetSpellInfo(324)),i,now+30*i,now) end
        for i=1,bad do entry(f,c,i,false,select(3,GetSpellInfo(8050)),i,now+5*i,now) end
        weak="Weak: Fire"
    else
        if maxGood>0 then
            for i=1,c.timedOnly and 40 or maxGood do
                local name,_,tex,count,_,_,expires,_,_,_,id=UnitBuff(u,i)
                if not name then break end
                if not c.timedOnly or expires and expires>now then
                    good=good+1;entry(f,c,good,true,UI.auraArt(tex,id,name),count,expires,now)
                    if good>=maxGood then break end
                end
            end
        end
        if maxBad>0 or c.weak then
            for i=1,40 do
                local name,_,tex,count,_,_,expires,owner,_,_,id=UnitDebuff(u,i)
                if not name then break end
                if c.weak and not weak then
                    local element=name:match("^([%a]+) [Vv]ulnerability$")
                    if element then
                        for _,school in ipairs(schools) do
                            if element==school then weak="Weak: "..school.." (debuff)";break end
                        end
                    end
                end
                if bad<maxBad and (not c.timedOnly or expires and expires>now) and (not c.watchOnly or UI.watched[id])
                    and (not c.mine or owner=="player" or owner=="pet") then
                    bad=bad+1;entry(f,c,bad,false,UI.auraArt(tex,id,name),count,expires,now)
                end
                if bad>=maxBad and (not c.weak or weak) then break
                end
            end
        end
        if c.weak and not weak then
            local guid=UnitGUID(u)
            if f.enemyGUID~=guid or now>=(f.checkRes or 0) then
                f.enemyGUID=guid;f.checkRes=now+.8;f.resHint=weakness(u)
            end
            weak=f.resHint
        end
    end
    local custom=not demo and not UI.saved and not UI.unlocked and (c.attach or f.token) and C_NamePlate and C_NamePlate.GetNamePlateForUnit and UI.plateAnchor(C_NamePlate.GetNamePlateForUnit(u))
    local label=(custom or f.plateDemo) and "" or UI.enemyLevel(u,c,demo)
    local info=c.weak and weak or ""
    local compact=c.iconMode==1
    local count=compact and good+bad or math.max(good,bad)
    local w=math.max(label~="" and 132 or 0,info~="" and 156 or 0,6+count*(iconSide(c)+c.gap)-c.gap)
    local first,n,second,m=f.benefits,good,f.slots,bad
    if c.badFirst then first,n,second,m=second,m,first,n end
    local y=row(f,c,first,n,3,w,0,compact and count)
    y=math.max(y,row(f,c,second,m,compact and 3 or y,w,compact and n or 0,compact and count))
    if y==3 and label=="" and info=="" then f:Hide();return end
    for _,t in ipairs({f.weak,f.info}) do
        local s=t==f.weak and info or label
        if s~="" then
            t:SetText(t==f.weak and gold..s.."|r" or s)
            t:ClearAllPoints();t:SetPoint("TOPLEFT",0,-y);t:SetSize(w,16);t:Show();y=y+16
        else t:Hide() end
    end
    f.empty:Hide();f:SetSize(w,y+2)
    local plate
    if (c.attach or f.token) and not (UI.saved or UI.unlocked) then
        plate=C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(u)
        if not plate and u=="target" then plate=UI.targetPlate end
    end
    if plate then
        local yOffset=c.yOffset+(custom and custom.config.fontSize+4+custom.config.nameGap+custom.config.frameSize or 0)
        if ProjectEbonhold and ProjectEbonhold.IsChampionPlate and ProjectEbonhold.IsChampionPlate(plate) then yOffset=yOffset+24 end
        f:ClearAllPoints();f:SetPoint("BOTTOM",custom or plate,"TOP",0,yOffset);f.onPlate=true
    elseif f.token then f:Hide();return
    elseif f.onPlate then f.onPlate=false;place(f) end
    f:Show()
end
end
local function timerUpdate(f,now,demo)
    if f.key=="plates" then UI.enemyUpdate(f,now,demo);return end
    local c=f.cfg
    if not active(c) then f:Hide();return end
    local used=0
    local function add(icon,left,count,key,cooldown,id,name,up,casting)
        if used>=c.limit then return end
        used=used+1
        local b=f.slots[used]
        b.icon:SetTexture(UI.auraArt(icon,id,name))
        b.time:SetText(casting and ("%.1f"):format(left) or up and mint.."UP" or clockText(left))
        b.note:SetText(casting and "C" or count and count>1 and tostring(count) or "")
        if not b.castLine then
            b.castLine=rect(b,0,0,1,2,.29,1,.82,1);b.castLine:SetDrawLayer("OVERLAY")
        end
        show(b.castLine,casting)
        if casting then b.castLine:SetWidth(math.max(1,c.size*(1-left/casting))) end
        UI.cooldownIcon(b,now,cooldown and left or 0,cooldown)
        b:SetAlpha(not cooldown and db.hud.animations and left>0 and left<=db.hud.warning and .76+.24*math.cos(now*db.hud.pulseSpeed) or 1)
        if not casting and not demo and not UI.saved and f.key=="alerts" and db.hud.sound and left>0 and left<=db.hud.warning and b.warned~=key then
            b.warned=key
            if now>(UI.beep or 0) and PlaySound then PlaySound("igQuestLogOpen");UI.beep=now+1 end
        end
        b:Show()
    end
    if demo then
        local samples=rogue and {5277,13877,13750,14278,1752,53} or shaman and {324,8050,17364,16166,403,8004} or UI.classSpec[3]
        for i,id in ipairs(samples) do
            local name,_,icon,_,_,_,castMS=GetSpellInfo(id)
            if id==403 or id==8004 then
                local span=tonumber(castMS) and castMS>0 and castMS/1000 or 2
                if c.casts then add(icon,span,1,i,nil,id,name,false,span) end
            else add(icon,i*3-1,i==1 and 2 or 1,i) end
        end
    else
        local seen={}
        local castName
        if c.casts then
            local name,art,left,span=UI.castWindow("player",now)
            if name and art then
                castName=name
                add(art,left,1,"cast",nil,nil,name,false,span)
            end
        end
        if c.buffs then
            for i=1,40 do
                local name,_,icon,count,_,duration,expires,_,_,_,id=UnitBuff("player",i)
                if not name or used>=c.limit then break end
                if name~=castName and (db.hud.filter==2 or UI.watched[id] or UI.watchNames[name]) and duration and duration>0 and expires and expires>now then
                    add(icon,(expires or 0)-now,count,(id or name)..":"..(expires or 0),nil,id,name)
                    seen[name]=true;if id then seen[id]=true end
                end
            end
        end
        if c.totems and shaman and GetTotemInfo then
            for i=1,4 do
                local has,name,start,duration,icon=GetTotemInfo(i)
                if has and duration>0 then add(icon,start+duration-now,1,"totem"..i..":"..start,nil,nil,name,true) end
            end
        end
        if c.cooldowns then
            for _,id in ipairs(db.hud.watch) do
                if id>0 and not seen[id] and used<c.limit then
                    local name,_,icon=GetSpellInfo(id)
                    if name and not seen[name] and name~=castName then
                        local start,duration,enabled=GetSpellCooldown(name)
                        if enabled~=0 and start and duration and duration>1.5 and start+duration>now then
                            add(icon,start+duration-now,1,"cd"..id..":"..start,duration,id,name)
                        end
                    end
                end
            end
        end
        if c.procs and UI.proc and now<UI.proc.untilTime then
            add(UI.proc.icon,0,UI.proc.count,"proc")
        end
    end
    if used==0 and UI.saved and not demo then return timerUpdate(f,now,true) end
    f.example=demo
    for i=used+1,c.limit do f.slots[i]:Hide() end
    if used==0 and not (UI.saved or UI.unlocked) then f:Hide();return end
    f:Show()
    f.empty:SetText(used==0 and "Timers" or "")
    local n=(UI.saved or UI.unlocked) and c.limit or used
    f:SetWidth(6+n*(c.size+c.gap)-c.gap)
end
local eventFrame
local tokens,platePool,auraDirty={},{},{}
-- Native frames keep ownership of targeting. Only their artwork is dimmed.
do
local live,pool={},{}
local labels={"Enemy","Friendly NPC","Neutral","Boss"}
local samples={"Burning Blade Adept","Village Healer","Wetlands Crocolisk","The Ashbound"}
UI.plateKinds=labels
UI.plateStyles={"Solid","Theme","Glass","Astral","Bastion","Ember","Frost","Venom","Signal","Eclipse"}
-- Health, trim, target, low health, number of sections, focus geometry.
UI.plateLooks={{15,17,1,7,1,1},{15,2,1,7,1,1},{11,2,2,7,1,1},
    {13,4,1,14,4,2},{16,3,9,15,5,3},{15,8,3,9,1,2},{12,2,18,7,4,4},
    {10,6,9,8,8,2},{11,1,9,15,10,4},{14,13,4,7,2,3}}
function UI.plateDefaults(k)
    return {enabled=true,detail=1,width=({164,136,132,224})[k],height=({16,11,8,21})[k],scale=100,
        offset=0,opacity=100,color=({15,10,3,7})[k],ink=18,typeface=1,fontSize=k==4 and 15 or 12,
        bar=k==2 and 2 or 1,values=k==3 and 1 or 4,style=1,outline=true,
        trim=17,segments=1,reverse=false,trackAlpha=95,frameSize=0,frameTint=17,
        focus=1,focusColor=0,dim=100,low=0,lowTint=7,lowTick=true,
        powerMode=1,powerHeight=12,powerGap=3,powerFormat=2,powerTint=1,powerInk=18,
        powerReverse=false,powerAlign=2,powerLabel=false,powerFont=11,shortValues=false,
        nameGap=0,nameAlign=1,valueAlign=2,loss=7,gain=6,castGap=4,seconds=true,
        level=k~=2,delta=k==1,rank=true,quest=true,target=true,marker=true,
        threat=k==1 or k==4,aggro=7,rising=9,casts=k~=2,castHeight=k==4 and 18 or 14,
        interrupt=true,kick=10,shield=13,castColor=3,animation=240,trail=true}
end
local function restore(f)
    for obj,alpha in pairs(f.mask) do
        if obj:GetAlpha()==0 then obj:SetAlpha(alpha) end
        f.mask[obj]=nil
    end
end
local function cover(f,...)
    for i=1,select("#",...) do
        local obj=select(i,...)
        if obj and obj.GetAlpha and obj.SetAlpha and not (obj.IsProtected and obj:IsProtected()) then
            local a=obj:GetAlpha()
            if a and a>0 then f.mask[obj]=a;obj:SetAlpha(0) end
        end
    end
end
local function release(p)
    local f=live[p]
    if not f then return end
    f:Hide();f:ClearAllPoints();restore(f)
    f.running=false;f:SetScript("OnUpdate",nil);f.cast:Hide()
    f.guid=nil;f.token=nil;f.plate=nil;f.nextQuest=nil;f.ratio=nil;f.anchored=nil;f.ends=nil
    live[p]=nil;pool[#pool+1]=f
end
function UI.releasePlate(token)
    for p,f in pairs(live) do if not token or token==f.token then release(p) end end
end
local function category(u)
    if UI.classification(u)=="worldboss" then return 4 end
    local reaction=UnitReaction and UnitReaction("player",u)
    if reaction==4 then return 3 end
    return UnitCanAttack("player",u) and 1 or 2
end
local function tint(t,color,alpha)
    local a=palette[color]
    t:SetTexture(a[3],a[4],a[5],alpha or 1)
end
local function anchor(t,point,x,y,w,h)
    t:ClearAllPoints();t:SetPoint(point,x,y);t:SetSize(w,h)
end
local function label(f,align)
    local t=text(f,0,0,120,align)
    UI.fonts[t]=nil
    return t
end
-- Reuse decoration textures across plate recycling and style changes.
local function stripe(f,x,y,w,h,color,alpha)
    local n=f.used+1
    f.used=n
    local t=f.parts[n]
    if not t then
        t=rect(f,0,0,1,1,1,1,1);t:SetDrawLayer("ARTWORK");f.parts[n]=t
    end
    anchor(t,"TOPLEFT",x,-y,w,h)
    if color then tint(t,color,alpha) else t:SetTexture(.015,.023,.04,alpha) end
    t:Show()
end
local function rim(f,w,h,d,b,color)
    stripe(f,-d,-d,w+2*d,b,color)
    stripe(f,-d,h+d-b,w+2*d,b,color)
    stripe(f,-d,b-d,b,h+2*(d-b),color)
    stripe(f,w+d-b,b-d,b,h+2*(d-b),color)
end
local function decorate(f,c,bar,target)
    local w,h,s,a=c.width,c.height,c.style,c.trim
    local b=c.frameSize
    local focus=c.focusColor==0 and db.hud.accent or c.focusColor
    f.used=0
    if bar then
        if b>0 then rim(f,w,h,b,b,c.frameTint) end
        if s==4 then
            stripe(f,0,0,w,1,a);stripe(f,0,h-1,w,1,a,.65)
            for i=0,1 do
                stripe(f,i*(w-4),0,4,h,a,.5)
                stripe(f,i*(w-2),h*.25,2,h*.5,18)
            end
        elseif s==5 then
            stripe(f,0,0,w,2,a,.8);stripe(f,0,h-2,w,2,nil,.65)
            stripe(f,0,0,3,h,a);stripe(f,w-3,0,3,h,a)
        elseif s==6 then
            for i=0,2 do stripe(f,0,h-(i+1)*h/6,w,h/6,a,.8-i*.27) end
            stripe(f,0,0,w,1,nil,.5)
        elseif s==7 then
            stripe(f,0,0,w,h*.4,a,.35);stripe(f,0,0,w,1,18,.9)
            stripe(f,0,h-1,w,1,a)
        elseif s==8 then
            stripe(f,0,h-2,w,2,a);stripe(f,0,0,w,1,a,.5)
        elseif s==9 then
            stripe(f,0,0,w,h*.28,nil,.42);stripe(f,0,h*.72,w,h*.28,nil,.42)
            stripe(f,0,h/2-.5,w,1,a,.5)
        elseif s==10 then
            stripe(f,0,0,w,h/2,nil,.38)
            stripe(f,0,h-1,w,1,a)
            stripe(f,w*.25,0,w*.5,1,a)
        end
        for i=1,c.segments-1 do stripe(f,w*i/c.segments-1,0,2,h,nil,.78) end
        if c.low>0 and c.lowTick then
            stripe(f,w*(c.reverse and 1-c.low/100 or c.low/100)-1,0,2,h,c.lowTint)
        end
    end
    local selected=c.target and target
    show(f.edge,selected and (not bar or c.focus==1))
    if selected and bar and c.focus~=1 then
        local d=b+2
        if c.focus==2 then
            for i=0,1 do
                stripe(f,i*(w+2*d-2)-d,-d,2,h+2*d,focus)
                stripe(f,i*(w+2*d-9)-d,-d,9,2,focus)
                stripe(f,i*(w+2*d-9)-d,h+d-2,9,2,focus)
            end
        elseif c.focus==3 then rim(f,w,h,d,2,focus)
        else
            for i=0,2 do
                stripe(f,-d-6+i*2,h/2-5+i*2,2,10-4*i,focus)
                stripe(f,w+d+4-i*2,h/2-5+i*2,2,10-4*i,focus)
            end
        end
    end
    for i=f.used+1,#f.parts do f.parts[i]:Hide() end
    f:SetAlpha(c.opacity*(target and 100 or c.dim)/10000)
end
-- Only moving health or an active cast needs a frame callback.
local function step(f,dt)
    local c=f.config
    if dt>0 then
        f.elapsed=f.elapsed+dt
        if f.elapsed<.025 then return end
        dt=f.elapsed;f.elapsed=0
    end
    local goal,last=f.goal,f.ratio
    if last~=goal or f.dirty then
        local v=goal
        if c.animation>0 and f.barVisible then
            v=last+(goal-last)*math.min(1,dt*4500/c.animation)
            if math.abs(goal-v)*c.width<.4 then v=goal end
        end
        f.ratio=v
        local trailing=c.trail and v~=goal
        f.hp:SetWidth(math.max(.1,c.width*(trailing and math.min(goal,v) or v)))
        if trailing then
            f.lag:SetWidth(c.width*math.max(goal,v))
            local color=v>goal and c.loss or c.gain
            if f.lagColor~=color then tint(f.lag,color);f.lagColor=color end
        end
        if f.dirty or trailing~=f.trailing then show(f.lag,trailing);f.trailing=trailing end
        f.dirty=false
    end
    if f.ends then
        local left=f.ends-GetTime()
        if left<=0 then f.ends=nil;f.cast:Hide()
        else
            local x=math.min(1,left/f.span)
            f.cast.fill:SetWidth(math.max(1,c.width*(f.channel and x or 1-x)))
            local n=math.ceil(left*10)
            if c.seconds and n~=f.tenth then f.tenth=n;f.cast.time:SetText(("%.1fs"):format(n/10)) end
        end
    end
    if not f.ends and f.ratio==goal and f.running then
        f.running=false;f:SetScript("OnUpdate",nil)
    end
end
local serial=0
local function build(parent)
    local f=CreateFrame("Frame",nil,parent or UIParent)
    f:EnableMouse(false);f:Hide();f.mask={};f.parts={}
    serial=serial+1;f.phase=(serial%11)*.047
    if not parent then f:SetFrameStrata("LOW") end
    f.track=fill(f,.025,.04,.07,.95)
    f.lag=rect(f,0,0,1,1,1,1,1);f.lag:SetDrawLayer("BORDER")
    f.hp=rect(f,0,0,1,1,1,1,1);f.hp:SetDrawLayer("ARTWORK")
    f.edge=rect(f,0,0,1,2,1,1,1);f.edge:SetDrawLayer("OVERLAY")
    f.name=label(f,"LEFT");f.level=label(f,"RIGHT");f.value=label(f,"CENTER")
    f.flag=label(f,"RIGHT");f.warning=label(f,"LEFT")
    f.raid=rect(f,0,0,16,16,1,1,1);f.raid:SetDrawLayer("OVERLAY")
    f.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    local b=CreateFrame("Frame",nil,f);f.cast=b;b:EnableMouse(false)
    fill(b,.025,.04,.07,.96)
    b.fill=rect(b,0,0,1,1,1,1,1);b.fill:SetDrawLayer("BORDER")
    b.spell=label(b,"LEFT");b.time=label(b,"RIGHT")
    b:Hide()
    return f
end
local function layout(f,c)
    local w,h,z=c.width,c.height,c.fontSize
    f.config=c;f.version=UI.plateVersion;f.dirty=true;f.levelWidth=nil;f.anchored=nil
    f:SetSize(w,h);f:SetScale(c.scale/100);f:SetAlpha(c.opacity/100)
    local side=c.reverse and "TOPRIGHT" or "TOPLEFT"
    anchor(f.hp,side,0,0,w,h);anchor(f.lag,side,0,0,w,h)
    f.track:SetAlpha(c.trackAlpha/95)
    f.name:SetJustifyH(({"LEFT","CENTER","RIGHT"})[c.nameAlign])
    f.value:SetJustifyH(({"LEFT","CENTER","RIGHT"})[c.valueAlign])
    anchor(f.edge,"BOTTOMLEFT",0,-2-c.frameSize,w,2)
    anchor(f.flag,"RIGHT",-w-11,0,30,20)
    anchor(f.warning,"LEFT",w+11,0,70,20)
    anchor(f.raid,"RIGHT",-w-4,z+5,16,16)
    anchor(f.value,"CENTER",0,0,w-6,h+6)
    for _,obj in ipairs({f.name,f.level,f.value,f.flag,f.warning,f.cast.spell,f.cast.time}) do
        local size=z
        if obj==f.value then size=math.min(z,math.max(9,h-1))
        elseif obj==f.level or obj==f.warning then size=math.max(9,z-2)
        elseif obj==f.cast.spell or obj==f.cast.time then size=math.min(z,c.castHeight) end
        UI.plateFont(obj,c,size,c.outline)
    end
    local b=f.cast
    anchor(b,"TOPLEFT",0,-h-c.castGap-c.frameSize,w,c.castHeight)
    b.fill:SetHeight(c.castHeight)
    anchor(b.spell,"TOPLEFT",3,0,w-(c.seconds and 47 or 6),c.castHeight)
    show(b.time,c.seconds);f.tenth=nil
    anchor(b.time,"TOPRIGHT",-2,0,43,c.castHeight)
end
-- Keep the optional resource strip lazy, including its text and color updates.
local function plateResource(f,u,c,target,bar,demo,reset)
    local p=f.resource
    if c.powerMode==1 and not p then return end
    local visible=bar and (c.powerMode==3 or c.powerMode==2 and target)
    local token=target and "target" or u
    local maximum=visible and (demo and 1200 or UnitPowerMax and UnitPowerMax(token)) or 0
    local cur=maximum>0 and (demo and 780 or UnitPower and UnitPower(token))
    if not cur then
        if p and p.active then
            p:Hide();p.active=false
            anchor(f.cast,"TOPLEFT",0,-c.height-c.castGap-c.frameSize,c.width,c.castHeight)
        end
        return
    end
    if not p then
        p=CreateFrame("Frame",nil,f);f.resource=p;p:EnableMouse(false)
        fill(p,.015,.025,.048,.94)
        p.bar=rect(p,0,0,1,1,1,1,1);p.bar:SetDrawLayer("BORDER")
        p.value=label(p,"CENTER")
    end
    local kind=demo and 0 or UnitPowerType and UnitPowerType(token) or 0
    local res=resources[kind] or generic
    if reset or not p.active then
        local y=c.height+c.frameSize+math.max(c.powerGap,c.focus==1 and 3 or 2)
        anchor(p,"TOPLEFT",0,-y,c.width,c.powerHeight)
        anchor(p.bar,c.powerReverse and "TOPRIGHT" or "TOPLEFT",0,0,1,c.powerHeight)
        anchor(p.value,"CENTER",0,0,c.width-6,c.powerHeight+2)
        p.value:SetJustifyH(({"LEFT","CENTER","RIGHT"})[c.powerAlign])
        UI.plateFont(p.value,c,math.min(c.powerFont,c.powerHeight),c.outline)
        show(p.value,c.powerFormat~=6 and c.powerHeight>=9)
        anchor(f.cast,"TOPLEFT",0,-y-c.powerHeight-c.castGap,c.width,c.castHeight)
        p.active=true;p.kind=nil;p:Show()
    end
    if p.cur==cur and p.maximum==maximum and p.kind==kind then return end
    if p.kind~=kind then
        local tint=UI.tint(c.powerTint)
        if tint then p.bar:SetTexture(tint[3],tint[4],tint[5],.9)
        else p.bar:SetTexture(res[2],res[3],res[4],.94) end
    end
    p.cur=cur;p.maximum=maximum;p.kind=kind
    local ratio=clamp(cur/maximum,0,1)
    show(p.bar,ratio>0);p.bar:SetWidth(math.max(.1,c.width*ratio))
    if c.powerFormat~=6 and c.powerHeight>=9 then
        local str=UI.unitNumber(c.powerFormat,cur,maximum,ratio,false,c.shortValues)
        p.value:SetText(palette[c.powerInk][2]..(c.powerLabel and res[1].."  " or "")..str.."|r")
    end
end
local function quest(u,pd)
    if C_QuestLog and C_QuestLog.GetUnitQuestInfo then
        local state,id,talk=C_QuestLog.GetUnitQuestInfo(u)
        if talk and talk~="" then return false end
        if id and id>0 and GetQuestLogIndexByID and GetQuestLogTitle then
            local index=GetQuestLogIndexByID(id)
            if index and index>0 and select(7,GetQuestLogTitle(index)) then return false end
        end
        if state=="collect" or state=="objective" then return true end
    end
    return pd and pd._questIcon and pd._questIcon:IsShown()
end
local function cast(f,u,c,now,demo,pd)
    local name,left,span,channel,shielded
    if c.casts then
        if demo then
            local phase=now%8
            name="Chain Lightning";left=4-phase%4;span=4;shielded=phase>=4
        else
            local art
            name,art,left,span,channel,shielded=UI.castWindow(u,now)
            if name and pd and pd.minaCast and pd.minaCast:IsShown() then
                local bar=pd.minaCast
                if bar._nativeCastShield or bar._notInterruptible then shielded=true
                elseif shielded==nil and bar._nativeCastShield==false then shielded=false end
            end
        end
    end
    local b=f.cast
    if not name then
        if f.ends then f.ends=nil;b:Hide() end
        return
    end
    local known=c.interrupt and type(shielded)=="boolean"
    local color=known and (shielded and c.shield or c.kick) or c.castColor
    local hint=known and (shielded and "LOCK  " or "KICK  ") or ""
    if not f.ends or f.spell~=name or f.castColor~=color or f.hint~=hint then
        tint(b.fill,color,.87);b.spell:SetText(hint..name)
        f.spell=name;f.castColor=color;f.hint=hint
        b:Show()
    end
    f.ends=now+left;f.span=span;f.channel=channel
end
local demoHealth={.85,.43,.65,1}
local function draw(f,u,c,k,now,demo,p)
    local guid=not demo and UnitGUID(u) or k
    local fresh=f.guid~=guid or f.token~=u
    if fresh then
        f.ratio=nil;f.guid=guid;f.token=u;f.dirty=true
    end
    local reset=fresh or f.config~=c or f.version~=UI.plateVersion
    if reset then
        layout(f,c);f.spell=nil;f.lagColor=nil
        f.flag:SetText(gold.."Q|r")
        tint(f.edge,c.focusColor==0 and db.hud.accent or c.focusColor)
    end
    local max=demo and (k==4 and 78100 or 1860) or UnitHealthMax(u)
    local hp=demo and math.floor(max*(UI.demoHP or demoHealth[math.floor(now/1.6)%4+1])) or UnitHealth(u)
    if not hp or not max or max<=0 then return false end
    local target=demo and not UI.previewCrowd or not demo and UnitIsUnit(u,"target")
    local full=c.detail==2 or c.detail~=3 and (target or k==4)
    local bar=c.bar==1 or (c.bar==2 and hp<max)
    local changed=reset or f.full~=full or f.barVisible~=bar
    local health=changed or hp~=f.hpLast or max~=f.maxLast
    local threat
    if c.threat then
        if demo then threat=UI.demoHP and 0 or math.floor(now/2)%4
        elseif UnitThreatSituation then threat=UnitThreatSituation("player",u) end
    end
    local danger=threat and threat>=2
    local color=c.low>0 and hp*100<=max*c.low and c.lowTint or danger and c.aggro or threat==1 and c.rising or c.color
    local ink=palette[c.ink][2]
    local w,h,z=c.width,c.height,c.fontSize
    if changed or now>=f.identityDue then
        local name=demo and samples[k] or UnitName(u)
        if not name or name=="" then return false end
        f.identityDue=now+1.5+f.phase
        local level=UI.enemyLevel(u,c,demo,not full)
        if demo then
            local tag=UI.rankLabel(k==4 and "worldboss" or k==1 and "elite" or "normal",c,not full)
            level=c.level and ((full and "Lv " or "")..(k==4 and "??" or "17"..(full and c.delta and " (+3)" or ""))) or ""
            if tag~="" then level=level..(level~="" and " " or "")..tag end
        end
        if changed or level~=f.sourceLabel then
            local function width(str)
                return #str:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")*math.max(9,z-2)*.61+2
            end
            f.sourceLabel=level
            if width(level)>w*.58 then
                level=level:gsub("Lv ",""):gsub(" %([+-]%d+%)",""):gsub("Rare elite","Rare+")
            end
            if width(level)>w*.62 then level=level:match("|r (|c.+)") or level end
            local size=math.min(w*.68,width(level))
            local dy=bar and z+4+c.nameGap+c.frameSize or (z+4-h)/2
            anchor(f.name,"TOPLEFT",0,dy,w-size,z+4)
            anchor(f.level,"TOPRIGHT",0,dy,size,z+4)
            f.level:SetText(level);f.levelText=level
        end
        f.unitName=name
    end
    if changed or f.displayName~=f.unitName or (not bar and color~=f.color) then
        f.name:SetText((bar and ink or palette[color][2])..f.unitName.."|r")
        f.displayName=f.unitName
    end
    if reset or color~=f.color then
        if c.style==2 then paint(f.hp,palette[color][3],palette[color][4],palette[color][5],.95)
        else
            if f.hp.SetVertexColor then f.hp:SetVertexColor(1,1,1,1) end
            tint(f.hp,color,c.style==3 and .48 or .9)
        end
        f.color=color
    end
    if changed or target~=f.selected then
        decorate(f,c,bar,target);f.selected=target
    end
    if changed or danger~=f.danger then
        f.warning:SetText(palette[c.aggro][2]..(full and "AGGRO" or "!").."|r")
        show(f.warning,danger);f.danger=danger
    end
    if health then
        f.hpLast=hp;f.maxLast=max
        f.goal=clamp(hp/max,0,1);f.ratio=f.ratio or f.goal
        if changed then
            f.full=full;f.barVisible=bar;f.dirty=true;show(f.track,bar)
        end
        show(f.hp,bar and hp>0)
        local visible=bar and c.values~=1 and (full or c.detail~=3 and hp<max)
        show(f.value,visible)
        if visible then
            local percent=math.floor(100*f.goal+.5).."%"
            local amount=c.shortValues and number(hp) or hp
            local value=c.values==3 and percent or not full and amount or c.values==2 and amount or c.values==5 and amount.." / "..(c.shortValues and number(max) or max) or amount.."   "..percent
            f.value:SetText(ink..value.."|r")
        end
    end
    local mod=DragonUI and DragonUI.Nameplates and DragonUI.Nameplates.module
    local pd=mod and mod.plates and mod.plates[p]
    if reset or c.quest and now>=f.nextQuest then
        local ok,objective=true,demo
        if c.quest and not demo then ok,objective=pcall(quest,u,pd) end
        local flag=c.quest and ok and objective
        if reset or flag~=f.quest then show(f.flag,flag);f.quest=flag end
        f.nextQuest=now+1+f.phase
    end
    local mark=c.marker and (demo and 8 or GetRaidTargetIndex and GetRaidTargetIndex(u))
    if reset or mark~=f.mark then
        f.mark=mark
        if mark and mark>0 and f.raid.SetTexCoord then
            local x,y=(mark-1)%4/4,math.floor((mark-1)/4)/4
            f.raid:SetTexCoord(x,x+.25,y,y+.25);f.raid:Show()
        else f.raid:Hide() end
    end
    if c.powerMode~=1 or f.resource then plateResource(f,u,c,target,bar,demo,reset) end
    cast(f,u,c,now,demo,pd)
    if f.dirty or health or f.ends then step(f,0) end
    if (f.ends or f.ratio~=f.goal) and not f.running then
        f.elapsed=0;f.running=true;f:SetScript("OnUpdate",step)
    end
    if p then
        if f.anchored~=p then
            f:ClearAllPoints();f:SetPoint("CENTER",p,"CENTER",0,c.offset);f.anchored=p
        end
        if reset or f.maskTarget~=target or now>=f.maskDue then
            if p.GetChildren then cover(f,p:GetChildren()) end
            if p.GetRegions then cover(f,p:GetRegions()) end
            f.maskDue=now+1+f.phase;f.maskTarget=target
        else
            for obj in pairs(f.mask) do
                local alpha=obj:GetAlpha()
                if alpha>0 then f.mask[obj]=alpha;obj:SetAlpha(0) end
            end
        end
    end
    if reset then f:Show() end
    return true
end
function UI.plateAnchor(p)
    local f=live[p]
    return f and f:IsShown() and f
end
local epoch=0
-- A recommendation is visual only. Target changes use an explicit secure click.
BINDING_HEADER_ECHOLEDGERTARGET="Echo Ledger"
_G["BINDING_NAME_CLICK EchoLedgerNextEnemy:LeftButton"]="Nearest enemy if target is dead or missing"
function UI.nextKey()
    local key=CreateFrame("Button","EchoLedgerNextEnemy",UIParent,"SecureActionButtonTemplate")
    key:RegisterForClicks("AnyUp")
    key:SetAttribute("type","macro")
    key:SetAttribute("macrotext","/cleartarget [harm,dead]\n/targetenemy [noexists]")
end
local previousTarget,deadGUID,deadline,marked
function EchoLedgerTargetDied(guid)
    local set=db and db.hud and db.hud.nameplates
    if not set or not set.enabled or set.priority==1 or not guid then return end
    if guid~=deadGUID and (guid==previousTarget or guid==UnitGUID("target")) and not (UnitIsPlayer and UnitIsPlayer("target")) then
        deadGUID=guid;deadline=GetTime()+set.window;previousTarget=nil
    end
end
local function choose(set,now)
    local guid=UnitGUID("target")
    if guid and guid~=deadGUID then
        if UnitCanAttack("player","target") and not (UnitIsPlayer and UnitIsPlayer("target")) then
            if UnitIsDeadOrGhost and UnitIsDeadOrGhost("target") then EchoLedgerTargetDied(guid)
            else previousTarget=guid;deadline=nil;deadGUID=nil end
        else previousTarget=nil;deadline=nil end
    elseif not guid then previousTarget=nil end
    if not deadline or now>=deadline or UI.saved then deadline=nil;return end
    local best,score
    for _,f in pairs(live) do
        local u=f.token
        if f.guid~=deadGUID and f.hpLast>0 and UnitCanAttack("player",u)
            and (set.neutral or not UnitReaction or UnitReaction("player",u)~=4)
            and (not set.engaged or UnitAffectingCombat and UnitAffectingCombat(u))
            and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost(u)) then
            local v=f.maxLast
            if set.priority==3 then v=-f.hpLast
            elseif set.priority==4 then v=f.hpLast/f.maxLast
            elseif set.priority==5 then
                if CheckInteractDistance and CheckInteractDistance(u,3) then v=3
                elseif CheckInteractDistance and CheckInteractDistance(u,4) then v=2
                else v=1 end
            elseif set.priority==6 then v=f.ends and 1 or 0 end
            if not best or v>score or v==score and (f==marked or best~=marked and u<best.token) then
                best=f;score=v
            end
        end
    end
    return best
end
local function suggest(set,now)
    local nextPlate
    if set.enabled and set.priority>1 then nextPlate=choose(set,now)
    else deadline=nil;previousTarget=nil;deadGUID=nil end
    if marked==nextPlate then return end
    if marked then marked.nextTag:Hide() end
    marked=nextPlate
    if marked then
        if not marked.nextTag then
            local tag=label(marked,"RIGHT");marked.nextTag=tag
            tag:ClearAllPoints();tag:SetPoint("RIGHT",marked,"LEFT",-42,0)
            tag:SetSize(64,18);tag:SetText(mint.."NEXT >|r")
        end
        marked.nextTag:Show()
    end
end
function UI.drawPlates(now)
    local set=db.hud.nameplates
    epoch=epoch+1
    if set.enabled and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        for u in pairs(tokens) do
            local p=C_NamePlate.GetNamePlateForUnit(u)
            if not p or not p:IsVisible() or not UnitExists(u) then
                tokens[u]=nil
            elseif not (UnitIsPlayer and UnitIsPlayer(u)) and (p.GetChildren or p.GetRegions) then
                local k=category(u)
                local c=set[k]
                if c.enabled then
                    local f=live[p] or table.remove(pool) or build()
                    live[p]=f;f.plate=p
                    local ok,shown=pcall(draw,f,u,c,k,now,false,p)
                    if ok and shown then f.epoch=epoch
                    elseif not ok then UI.reportPlateError(shown) end
                end
            end
        end
    end
    for p,f in pairs(live) do if f.epoch~=epoch then release(p) end end
    suggest(set,now)
end
function UI.previewPlate(editor,enabled)
    local box=editor.plateDemo
    if not enabled then if box then box:Hide() end;return end
    if not box then
        box=CreateFrame("Frame",nil,editor);editor.plateDemo=box
        box:SetPoint("LEFT",editor,"RIGHT",10,0);box:SetClampedToScreen(true)
        fill(box,.022,.035,.057,.96)
        box.caption=label(box,"CENTER")
        box.sample=build(box)
        local function choice(x,w,fn)
            local b=button(box,0,0,w,fn);anchor(b,"BOTTOM",x,8,w,22)
            fill(b,.09,.16,.24,.93)
            return b
        end
        box.prev=choice(-128,30,function() UI.plateLook(-1) end)
        box.prev.label:SetText("<")
        box.look=choice(-47,126,function() UI.plateLook(1) end)
        box.next=choice(34,30,function() UI.plateLook(1) end)
        box.next.label:SetText(">")
        box.health=choice(99,86,function()
            UI.demoHP=not UI.demoHP and .65 or UI.demoHP==.65 and .15 or nil
            UI.previewPlate(editor,true)
        end)
        box.auras=CreateFrame("Frame",nil,box);box.auras:EnableMouse(false)
        box.auras.slots={};box.auras.empty=label(box.auras,"CENTER");box.auras.plateDemo=true
        box:SetScript("OnUpdate",function(self,dt)
            self.elapsed=(self.elapsed or 0)+dt
            if self.elapsed>=.08 then
                self.elapsed=0
                local k=UI.platePick or 1
                draw(self.sample,nil,db.hud.nameplates[k],k,GetTime(),true)
            end
        end)
    end
    local k=UI.platePick or 1
    local c=db.hud.nameplates[k]
    box.look.label:SetText(UI.plateStyles[c.style])
    box.health.label:SetText(UI.demoHP and (UI.demoHP==.65 and "65% HP" or "15% HP") or "Cycle HP")
    local width=math.max(306,(c.width+176)*c.scale/100)
    local a=box.auras
    local config=UI.widgets.plates.cfg
    local extra=0
    if config and config.attach and k~=2 and active(config) and (not UI.previewCrowd or config.nearby and c.detail~=3) then
        a.cfg=config;a:SetScale(config.scale)
        UI.enemyUpdate(a,GetTime(),true)
        if a:IsShown() then
            local gap=(c.fontSize+4+c.nameGap+c.frameSize)*c.scale/100+config.yOffset*config.scale
            a:ClearAllPoints();a:SetPoint("BOTTOM",box.sample,"TOP",0,gap/config.scale)
            extra=math.max(0,a:GetHeight()*config.scale+gap)
            width=math.max(width,a:GetWidth()*config.scale+20)
        end
    else a:Hide() end
    box:SetSize(width,math.max(242,(c.height+c.castHeight+c.fontSize+c.castGap+c.nameGap+96+(c.powerMode~=1 and 2*(c.powerHeight+c.powerGap) or 0))*c.scale/100+72)+extra)
    anchor(box.caption,"TOP",0,-9,width,18)
    box.caption:SetText(gold.."PREVIEW  |r"..labels[k]..muted..(UI.previewCrowd and "  /  Nearby" or "  /  Target"))
    box.sample:ClearAllPoints();box.sample:SetPoint("CENTER",0,c.offset-extra*50/c.scale)
    box:Show();draw(box.sample,nil,c,k,GetTime(),true)
end
end
local function nearby(now)
    local c=UI.widgets.plates.cfg or db.hud.plates
    UI.targetPlate=nil
    if C_NamePlate and C_NamePlate.GetNamePlates and (active(c) or db.hud.nameplates.enabled) and now>=(UI.scanPlates or 0) then
        UI.scanPlates=now+.65
        local list=C_NamePlate.GetNamePlates() or {}
        for _,plate in ipairs(list) do
            local u=plate.namePlateUnitToken
            if u then tokens[u]=true end
        end
        for i=1,math.min(60,#list+10) do
            local u="nameplate"..i
            if UnitExists(u) then tokens[u]=true end
        end
    end
    UI.drawPlates(now)
    local n=0
    if (c.nearby or c.attach) and not UI.saved and active(c) and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        for token in pairs(tokens) do
            local p=C_NamePlate.GetNamePlateForUnit(token)
            if not p or not p:IsVisible() or not UnitExists(token) then tokens[token]=nil
            elseif UnitIsUnit(token,"target") then UI.targetPlate=p
            elseif c.nearby and UnitCanAttack("player",token) then
                local custom=UI.plateAnchor(p)
                if not custom or custom.config.detail~=3 then
                    n=n+1
                    local f=platePool[n]
                    if not f then
                        f=CreateFrame("Frame",nil,UIParent);f:EnableMouse(false);f.slots={}
                        f.empty=text(f,4,0,120);f.key="plates"
                        platePool[n]=f
                    end
                    if f.cfg~=c then
                        f.cfg=c;f:SetScale(c.scale);f:SetAlpha(c.opacity/100)
                    end
                    -- UNIT_AURA invalidates this immediately. Retain a staggered
                    -- fallback for clients that omit off-target aura events.
                    if f.token~=token or f.version~=UI.plateVersion or f.host~=custom or auraDirty[token] or now>=f.nextScan then
                        f.token=token;f.version=UI.plateVersion;f.host=custom
                        f.nextScan=now+.28+(n%4)*.045
                        auraDirty[token]=nil
                        timerUpdate(f,now,false)
                    end
                    if n>=12 then break end
                end
            end
        end
    end
    for i=n+1,#platePool do platePool[i]:Hide();platePool[i].token=nil end
end
function EchoLedgerHudProc(name,count)
    if not db or not db.hud or db.hud.alerts.hidden then return end
    local spell=name:gsub(" hit$",""):gsub(" cast$",""):gsub(" aura$",""):gsub(" ~$","")
    UI.proc={icon=GetSpellTexture and GetSpellTexture(spell),count=count,untilTime=GetTime()+db.hud.flashTime/10}
end
local replacement={player="Player",target="Target",focus="Focus and pet",pet="Focus and pet",
    progress="XP and rep",quests="Quests",map="Minimap",run="Torment"}
local function replacing(group)
    local h=db.hud
    return group and h.replace and h.original[group]
end
local function displayCfg(key)
    local c=cfg(key)
    if key=="classHUD" or key=="petCommands" or key=="formCommands" then
        local on=c.mode==2 or c.mode==1 and db.hud.replace
        return setmetatable({hidden=not on},{__index=c,__newindex=c})
    end
    local i=tonumber(key:match("^totem(%d)$"))
    if i and UI.usingRack() then return UI.rackConfig(i,c) end
    if key=="plates" and db.hud.replace then
        return setmetatable({hidden=not c.clean,nearby=c.nearbyClean},{__index=c,__newindex=c})
    end
    local casting=key=="player" and replacing("Cast and power")
    if not (casting or replacing(replacement[key])) then return c end
    local overrides={hidden=false,combat=false}
    if casting then overrides.cast=true;overrides.power=true end
    return setmetatable(overrides,{__index=c,__newindex=c})
end
-- Keep menu actions tied to the clicked link even if chat scrolls underneath.
function UI.playerMenu(name,lineID)
    if not name or name=="" or name:find("[%s|:%[%]/]") then return end
    if not EasyMenu then
        if FriendsFrame_ShowDropdown then FriendsFrame_ShowDropdown(name,1,lineID) end
        return
    end
    if not UI.socialMenu then
        UI.socialMenu=CreateFrame("Frame","EchoLedgerPlayerMenu",UIParent,"UIDropDownMenuTemplate")
    end
    local items={{text=name,isTitle=true,notCheckable=true}}
    local function option(label,fn)
        items[#items+1]={text=label,notCheckable=true,func=fn}
    end
    if name~=UnitName("player") then
        if ChatFrame_SendTell then option(WHISPER or "Whisper",function() ChatFrame_SendTell(name) end) end
        if InviteUnit then option(INVITE or "Invite",function() InviteUnit(name) end) end
        if AddFriend then option(ADD_FRIEND or "Add friend",function() AddFriend(name) end) end
    end
    if FriendsFrame_ShowDropdown then
        option("More options",function() FriendsFrame_ShowDropdown(name,1,lineID) end)
    end
    option(CANCEL or "Cancel",function() CloseDropDownMenus() end)
    CloseDropDownMenus()
    EasyMenu(items,UI.socialMenu,"cursor",0,0,"MENU")
end
local unitButtons={}
local function unitControls(key,f)
    if locked() then UI.pending=true;return end
    if not RegisterStateDriver or not UnregisterStateDriver then return end
    local b=unitButtons[key]
    local preview=UI.saved or UI.unlocked
    if not preview and replacing(replacement[key]) and not b then
        b=CreateFrame("Button","EchoLedgerUnit_"..key,UIParent,"SecureActionButtonTemplate")
        b:SetFrameStrata("MEDIUM");b:SetClampedToScreen(true)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetAttribute("unit",key);b:SetAttribute("type1","target")
        local original=_G[key:sub(1,1):upper()..key:sub(2).."Frame"]
        if original and original.Click then
            b:SetAttribute("type2","click");b:SetAttribute("clickbutton2",original)
        elseif key=="target" or key=="focus" then
            b:SetScript("PostClick",function(_,mouse)
                if mouse=="RightButton" and UnitIsPlayer(key) then UI.playerMenu(UnitName(key)) end
            end)
        end
        b:SetScript("OnEnter",function(self)
            if UnitExists(key) and GameTooltip.SetUnit then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetUnit(key)
            end
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        unitButtons[key]=b
    end
    if not b then return end
    if b.driver then UnregisterStateDriver(b,"visibility");b.driver=nil end
    b:Hide()
    if not preview then
        b.active=replacing(replacement[key])
        if b.active then
            b.cfg=f.cfg;b:SetSize(f:GetWidth(),f.baseHeight);place(b)
            b:SetFrameLevel(f:GetFrameLevel()+4)
        end
    end
    if b.active then
        RegisterStateDriver(b,"visibility","["..(preview and "combat," or "").."@"..key..",exists] show; hide")
        b.driver=true
    end
end
local function cleanPanel(key)
    local f=base(key)
    f.lines={};f.bars={}
    if key=="progress" then
        for i=1,2 do
            local t=rect(f,5,4+(i-1)*21,1,19,.1,.4,.4)
            t:SetDrawLayer("BORDER");f.bars[i]=t
            f.lines[i]=text(f,7,4+(i-1)*21,280,"CENTER")
        end
    else
        f.band=rect(f,0,0,274,24,.075,.113,.164);f.band:SetDrawLayer("BORDER")
        for i=1,21 do f.lines[i]=text(f,8,i==1 and 3 or 9+(i-1)*19,254) end
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel",function(_,d)
            f.page=clamp((f.page or 1)-d,1,f.pages or 1);f.due=0
        end)
        f.next=button(f,4,1,52,function() f.page=(f.page or 1)%math.max(1,f.pages or 1)+1;f.due=0 end,true)
        f.log=button(f,62,1,45,function() if ToggleQuestLog and not locked() then ToggleQuestLog() end end,true)
        caption(f.log,gold.."Log","Open quest log")
    end
end
local function panelFont(obj,c,size,outline)
    local font=c.typeface or c.font
    local path=font==1 and fontRoot.."consola.ttf" or font==2 and "Fonts\\FRIZQT__.TTF" or "Fonts\\ARIALN.TTF"
    local flags=outline and "OUTLINE" or ""
    if not obj:SetFont(path,size,flags) then obj:SetFont("Fonts\\FRIZQT__.TTF",size,flags) end
end
UI.plateFont=panelFont
-- Three recycled lines, updated only while a heal is visible.
do
local feed
local function animate(self,dt)
    self.clock=self.clock+dt
    if self.clock<.033 then return end
    self.clock=0
    local now=GetTime()
    local c=db.hud.healFX
    local n=0
    for _,line in ipairs(self.lines) do
        if line.untilTime and now<line.untilTime and c.mode~=1 then
            local remaining=(line.untilTime-now)/line.life
            line:SetAlpha(math.min(1,remaining*3))
            local rise=c.motion and math.floor(12*(1-remaining)) or 0
            if line.rise~=rise or line.slot~=n then
                line.rise=rise;line.slot=n
                line:ClearAllPoints();line:SetPoint("BOTTOMLEFT",0,n*(c.size+8)+rise)
            end
            n=n+1
        else line.untilTime=nil;line:Hide() end
    end
    if n==0 then self:SetScript("OnUpdate",nil);self:Hide() end
end
function EchoLedgerHealNotice(guid,recipient,selfHeal,real,waste,critical,spell,preview)
    local c=db and db.hud and db.hud.healFX
    if not c or c.mode==1 or (not preview and (UI.saved or c.mode==3 and not selfHeal or c.mode==4 and selfHeal)) then return end
    if real<c.minimum and not (c.over and waste>0 and real==0) then return end
    if not feed then
        feed=CreateFrame("Frame","EchoLedgerHealFeed",UIParent)
        feed:SetFrameStrata("HIGH");feed:EnableMouse(false);feed:SetClampedToScreen(true)
        feed.lines={};feed.clock=0
        for i=1,3 do
            local line=text(feed,0,0,220)
            UI.fonts[line]=nil
            feed.lines[i]=line;line:Hide()
        end
    end
    local player=UI.widgets.player
    feed:SetSize(250,(c.size+8)*3+14)
    feed:ClearAllPoints()
    if c.side==3 or not player or not player:IsShown() then
        feed:SetPoint("BOTTOM",UIParent,"CENTER",0,65)
    elseif c.side==2 then feed:SetPoint("BOTTOMRIGHT",player,"LEFT",-8,0)
    else feed:SetPoint("BOTTOMLEFT",player,"RIGHT",8,0) end
    local now=GetTime()
    local index=3
    for i,line in ipairs(feed.lines) do
        if c.merge>0 and line.untilTime and now<line.untilTime and line.guid==guid
            and line.spell==spell and now-line.since<=c.merge/10 then
            index=i;real=real+line.real;waste=waste+line.waste;critical=critical or line.critical
            break
        end
    end
    local line=table.remove(feed.lines,index);table.insert(feed.lines,1,line)
    line.guid=guid;line.spell=spell;line.real=real;line.waste=waste;line.critical=critical
    line.since=now;line.life=c.duration/10;line.untilTime=now+line.life;line.slot=nil
    local label=real>0 and palette[critical and c.crit or c.tint][2].."+"..number(real)..(critical and "!" or "").."|r" or ""
    if c.over and waste>0 then label=label..muted.."  "..number(waste).." OH|r" end
    if not selfHeal then label=label.."  "..(recipient or "Ally") end
    if c.spell and spell then label=label.."  "..muted..spell.."|r" end
    panelFont(line,db.hud,c.size+(critical and 3 or 0),true)
    line:SetJustifyH(c.side==3 and "CENTER" or c.side==2 and "RIGHT" or "LEFT")
    line:SetSize(250,c.size+8)
    if line.SetWordWrap then line:SetWordWrap(false) end
    line:SetText(label);line:Show()
    feed:Show();feed:SetScript("OnUpdate",animate);animate(feed,.04)
end
end
local function drawProgress(f)
    local c=f.cfg
    local xp,max=UnitXP and UnitXP("player") or 0,UnitXPMax and UnitXPMax("player") or 0
    local name,rank,lo,hi,value
    if GetWatchedFactionInfo then name,rank,lo,hi,value=GetWatchedFactionInfo() end
    local rested=GetXPExhaustion and GetXPExhaustion() or 0
    if UI.sample or c.ghost then xp,max,name,lo,hi,value,rested=710,1000,"Reputation",0,3000,1840,210 end
    local rep=c.secondary<=2 and name and value and hi and lo and hi>lo
    local second=rep or ((c.secondary==1 or c.secondary==3) and rested>0)
    local rows=second and 2 or 1
    local pad,h=c.padding,c.rowHeight
    local w=c.width-2*pad
    f:SetSize(c.width,2*pad+rows*h+(rows-1)*c.gap)
    if db.hud.surfaces.progress.preset==1 then
        f.bg:SetTexture(.025,.038,.06,UI.minimal(c) and .12 or c.bg/100)
        for _,edge in ipairs(f.trim) do show(edge,c.border and db.hud.edge and not UI.minimal(c)) end
    end
    if not f.rest then
        f.rest=rect(f,0,0,1,1,1,1,1);f.rest:SetDrawLayer("BORDER");f.ticks={}
        local b=CreateFrame("Button",nil,f);f.grip=b
        for x=0,2 do
            for y=0,2-x do
                local dot=rect(b,13-x*4,13-y*4,2,2,.56,.81,.9,.95)
                dot:SetDrawLayer("ARTWORK")
            end
        end
        b:SetSize(18,18);b:SetPoint("BOTTOMRIGHT");b:SetFrameLevel(f:GetFrameLevel()+9)
        b:SetScript("OnMouseDown",function(self,key)
            if key~="LeftButton" or locked() or not (UI.saved or UI.unlocked) then return end
            UI.remember()
            local x,y=GetCursorPosition()
            local cfg=f.cfg
            local scale=f:GetEffectiveScale()
            local width,height,count=cfg.width,cfg.rowHeight,f.rowCount
            pos(f);cfg.dock=false;f.dockX=nil;f.dockY=nil
            local left=cfg.x*UIParent:GetWidth()-width*cfg.scale/2
            self:SetScript("OnUpdate",function(button)
                if locked() or f.cfg~=cfg or not (UI.saved or UI.unlocked) then button:SetScript("OnUpdate",nil);return end
                local mx,my=GetCursorPosition()
                cfg.width=clamp(math.floor(width+(mx-x)/scale+.5),72,1800)
                cfg.rowHeight=clamp(math.floor(height+(y-my)/scale/count+.5),4,64)
                cfg.x=(left+cfg.width*cfg.scale/2)/UIParent:GetWidth()
                place(f);drawProgress(f)
            end)
        end)
        local function stop(self) self:SetScript("OnUpdate",nil) end
        b:SetScript("OnHide",stop)
        b:SetScript("OnMouseUp",function(self) stop(self);UI.sync() end)
    end
    f.rowCount=rows
    show(f.grip,UI.saved or UI.unlocked)
    local function fillRange(t,y,start,finish,tint,alpha)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",pad+w*(c.reverse and 1-finish or start),-y)
        t:SetSize(math.max(1,w*(finish-start)),h)
        paint(t,tint[3],tint[4],tint[5],alpha)
        show(t,finish>start)
    end
    local fmt=c.amount==2 and tostring or number
    local function row(i,title,n,total,color)
        local ratio=total>0 and clamp(n/total,0,1) or 0
        local y=pad+(i-1)*(h+c.gap)
        fillRange(f.bars[i],y,0,ratio,color,c.fillAlpha/100)
        if i==1 then
            local finish=c.restOverlay and max>0 and math.min(1,ratio+rested/max) or ratio
            fillRange(f.rest,y,ratio,finish,palette[c.restTint],c.fillAlpha/150)
        end
        local line=f.lines[i]
        line:ClearAllPoints();line:SetPoint("TOPLEFT",pad+3,-y);line:SetSize(w-6,h)
        panelFont(line,c,c.fontSize,c.outline)
        line:SetJustifyH(({"LEFT","CENTER","RIGHT"})[c.align])
        local pct=c.percent and total>0 and math.floor(100*ratio).."%" or ""
        local fields={title}
        if c.amount~=3 and total>0 then fields[#fields+1]=fmt(n).." / "..fmt(total) end
        if pct~="" then fields[#fields+1]=pct end
        if c.remaining and total>0 then fields[#fields+1]=fmt(total-n).." left" end
        local label=table.concat(fields,"   ")
        if #label*c.fontSize*.55>w-6 then label=pct~="" and pct or title end
        line:SetText(label);show(line,c.labels and h>=c.fontSize)
    end
    row(1,c.level and "Lv "..UnitLevel("player").."   XP" or "XP",xp,max,UI.tint(c.xpTint) or {0,0,.25,.3,.7})
    if rep then row(2,name,value-lo,hi-lo,UI.tint(c.repTint) or {0,0,.04,.5,.38})
    elseif second then row(2,"Rested +"..fmt(rested),rested,max,palette[c.restTint])
    else f.lines[2]:Hide();f.bars[2]:Hide() end
    for i=1,math.max(#f.ticks,c.ticks-1) do
        local t=f.ticks[i] or rect(f,0,0,1,h,0,0,0,.5);f.ticks[i]=t
        if i<c.ticks then
            t:SetDrawLayer("ARTWORK");t:ClearAllPoints();t:SetPoint("TOPLEFT",pad+w*i/c.ticks,-pad);t:SetHeight(h)
        end
        show(t,i<c.ticks)
    end
end
local function questLayout(f,c)
    f.questCache=nil
    for _,line in ipairs(f.lines) do panelFont(line,c,c.fontSize,c.outline) end
    f.amounts=f.amounts or {}
    for i=1,20 do
        if c.targets then
            local t=f.amounts[i] or text(f,0,0,60,"RIGHT")
            f.amounts[i]=t;panelFont(t,c,c.fontSize,c.outline)
        elseif f.amounts[i] then f.amounts[i]:Hide() end
    end
    f.bg:SetTexture(.025,.038,.06,UI.minimal(c) and .12 or c.bg/100)
    for _,edge in ipairs(f.trim) do show(edge,c.border and db.hud.edge and not UI.minimal(c)) end
end
-- Only tint the counter. Use the same graded text colors as the palette swatches.
function UI.questInk(c,n,total,fallback)
    if not c.gradient then
        local fixed=palette[c.countTint-1]
        return fixed and fixed[2] or fallback
    end
    n,total=tonumber(n),tonumber(total)
    if not n or not total or total<=0 then return fallback end
    local p=clamp(n/total,0,1)
    local a,b,t=c.lowTint,c.midTint,p*2
    if p>.5 then a,b,t=c.midTint,c.highTint,t-1 end
    local left,right=palette[a][2],palette[b][2]
    local function mix(i)
        local x=tonumber(left:sub(i,i+1),16)
        local y=tonumber(right:sub(i,i+1),16)
        return math.floor(x+(y-x)*t+.5)
    end
    return ("|cff%02x%02x%02x"):format(mix(5),mix(7),mix(9))
end
local function drawQuests(f)
    local c=f.cfg
    local rows,step=c.rows,c.targets and c.fontSize+2 or math.max(c.spacing,c.fontSize+3)
    local header=c.header and not c.targets and 25 or 0
    local objectives=c.targets or c.objectives
    local entries,visible={},0
    local function add(name,level,tasks,complete)
        if c.targets then
            visible=visible+1
            if #tasks==0 then tasks[1]={name,complete} end
            for _,task in ipairs(tasks) do
                local raw=task[1]:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
                local target,n,total=raw:match("^(.-)%s*:?%s*(%d+)%s*/%s*(%d+)%s*$")
                if not n then n,total,target=raw:match("^(%d+)%s*/%s*(%d+)%s+(.+)$") end
                target=(target or raw):gsub("%s+[Ss]lain$",""):gsub("%s+[Kk]illed$",""):gsub("%s+[Cc]ollected$","")
                local done=task[2] or (n and tonumber(n)>=tonumber(total))
                local color=palette[done and c.doneColor or c.taskColor][2]
                n,total=n or (done and "1" or "0"),total or "1"
                entries[#entries+1]={label=color..(target~="" and target or name),
                    amount=UI.questInk(c,n,total,color)..n.."/"..total}
            end
            return
        end
        local room=rows-#entries%rows
        if c.group and #tasks<rows and #tasks+1>room then
            for j=1,room do entries[#entries+1]={label=""} end
        end
        visible=visible+1
        entries[#entries+1]={label=palette[c.titleColor][2]..(c.level and level and ("["..level.."] ") or "")..name}
        for _,task in ipairs(tasks) do
            local color=palette[task[2] and c.doneColor or c.taskColor][2]
            local label=task[1]
            if c.gradient or c.countTint>1 then
                label=label:gsub("(%d+)(%s*/%s*)(%d+)",function(n,sep,total)
                    return UI.questInk(c,n,total,color)..n..sep..total..color
                end)
            end
            entries[#entries+1]={label=color..label,indent=c.indent}
        end
    end
    if UI.sample or c.ghost then
        local tasks={}
        if c.targets then tasks={{"Kolkar Stormer slain: 2/6",false},{"Linen Cloth: 5/8",false}}
        elseif c.objectives then
            if c.complete then tasks[1]={"Targets hit  5/5",true} end
            if c.gradient or c.countTint>1 then tasks[#tasks+1]={"Training dummies  2/6",false} end
            tasks[#tasks+1]={"Return to the trainer",false}
        end
        add("Training grounds",12,tasks)
    else
        -- Ebonhold keeps a separate multi-quest watch set. Re-resolve IDs
        -- every time because the log indices shift after turn-ins.
        local qt=ProjectEbonholdDB and ProjectEbonholdDB.questTracker
        local watched=qt and qt.watchedQuests or {}
        local native,indices={},{}
        for i=1,(GetNumQuestWatches and GetNumQuestWatches() or 0) do
            local index=GetQuestIndexForWatch(i)
            if index and index>0 and not native[index] then
                native[index]=true;indices[#indices+1]=index
            end
        end
        local count=GetNumQuestLogEntries and GetNumQuestLogEntries()
        for i=1,(count or #indices) do
            local id=count and i or indices[i]
            local name,level,_,_,header,_,finished,_,qid=GetQuestLogTitle(id)
            local complete=finished==true or (type(finished)=="number" and finished>0)
            if name and not header and (native[id] or watched[qid]) and (c.complete or not complete) then
                local tasks={}
                if not c.targets and c.objectives and complete then tasks[1]={"Ready for turn-in",true}
                elseif objectives and finished==-1 then tasks[1]={c.targets and name.." (failed)" or "Failed",false}
                elseif objectives then
                    for j=1,(GetNumQuestLeaderBoards(id) or 0) do
                        local task,_,done=GetQuestLogLeaderBoard(j,id)
                        if task and (c.complete or not done) then tasks[#tasks+1]={task,complete or done} end
                    end
                end
                add(name,level,tasks,complete)
            end
        end
    end
    if #entries==0 then entries[1]={label=muted.."No watched quests"} end
    f.emptyList=visible==0
    f.pages=math.ceil(#entries/rows);f.page=math.min(f.page or 1,f.pages)
    local offset=(f.page-1)*rows
    local last=f.questCache
    if last and last.page==f.page and last.pages==f.pages and last.visible==visible then
        local same=true
        for i=1,rows do
            local item,old=entries[offset+i],last.entries[offset+i]
            if item~=old and (not item or not old or item.label~=old.label or item.amount~=old.amount or item.indent~=old.indent) then same=false;break end
        end
        if same then return end
    end
    f.questCache={entries=entries,visible=visible,page=f.page,pages=f.pages}
    f.lines[1]:SetText(mint.."Quests  "..visible)
    show(f.lines[1],header>0)
    local used=0
    for i=1,20 do
        local item=i<=rows and entries[offset+i]
        local t=f.lines[i+1]
        local count=f.amounts[i]
        if count then show(count,item and item.amount) end
        show(t,item)
        if item then
            local x=8+(item.indent or 0)
            t:ClearAllPoints();t:SetPoint("TOPLEFT",x,-header-4-(i-1)*step)
            local reserve=0
            if item.amount then
                reserve=math.min(c.width*.55,math.ceil((#item.amount-10)*c.fontSize*.68)+10)
                count:ClearAllPoints();count:SetPoint("TOPRIGHT",-6,-4-(i-1)*step)
                count:SetSize(reserve,step);count:SetText(item.amount)
            end
            t:SetSize(c.width-x-7-reserve,step);t:SetText(item.label)
            if item.label~="" then used=i end
        end
    end
    caption(f.next,mint..f.page.."/"..f.pages,"Next page","Scroll over the tracker to switch pages")
    f:SetHeight(header+8+step*used)
    show(f.log,header>0 and c.log);show(f.next,header>0 and f.pages>1)
    f.band:SetWidth(c.width);show(f.band,header>0 and not UI.minimal(c))
end
-- Keep saved free positions intact. Only the original untouched positions default to docking.
local function autoDock(key,c)
    if c.dock~=nil then return c.dock end
    if key=="progress" then return c.x==.5 and c.y==.57 end
    return key=="quests" and c.x==.875 and c.y==.245
end
local function screenRect(anchor)
    if not anchor or not anchor.GetLeft or not anchor:IsVisible() then return end
    local x,y=anchor:GetLeft(),anchor:GetBottom()
    if not x or not y then return end
    local scale=anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()
    return x*scale,(x+anchor:GetWidth())*scale,y*scale,(y+anchor:GetHeight())*scale
end
local function dockPanel(f)
    if UI.moving==f or not autoDock(f.key,f.cfg) then return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=f:GetScale()
    local w,h=f:GetWidth()*scale,f:GetHeight()*scale
    local x,y
    if f.key=="progress" then
        local left,_,bottom,top=screenRect(stats)
        x=left or 10
        y=bottom and sh-bottom+8 or sh*.43
        if y+h>sh-10 and top then y=sh-top-h-8 end
        local ml,mr,mb,mt=screenRect(meter)
        if ml and x<mr and x+w>ml and y+h>sh-mt and y<sh-mb then
            y=sh-mb+8
            if y+h>sh-10 then y=sh-mt-h-8 end
        end
    else
        local right=sw-88
        for _,id in ipairs({"MultiBarRightButton1","MultiBarLeftButton1"}) do
            local edge=screenRect(_G[id])
            if edge and edge>sw*.72 then right=math.min(right,edge-10) end
        end
        for i=4,5 do
            local bar=UI.widgets["bar"..i]
            if bar and not bar.cfg.hidden then
                local edge=screenRect(bar)
                if edge and edge>sw*.72 then right=math.min(right,edge-10) end
            end
        end
        x=right-w;y=sh*.245
        for _,id in ipairs({"Minimap","ProjectEbonholdPlayerRunFrame","ProjectEbonholdInstanceTracker","EchoLedger_map","EchoLedger_run"}) do
            local l,r,b,t=screenRect(_G[id])
            if l and x<r+8 and x+w>l-8 and y+h>sh-t-8 and y<sh-b+12 then
                if sh-b+14+h<sh-12 then y=sh-b+14 else x=l-w-12 end
            end
        end
    end
    x=clamp(x,6,math.max(6,sw-w-6));y=clamp(y,6,math.max(6,sh-h-6))
    if f.dockX~=x or f.dockY~=y then
        f:ClearAllPoints();f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x/scale,-y/scale)
        f.dockX=x;f.dockY=y
    end
end
do
local specs={classHUD="Class tools",petCommands="Pet actions",formCommands="Forms"}
local runeNames={"Blood","Unholy","Frost","Death"}
local runeColors={15,6,2,4}
local function put(t,s)
    if t.lastClassText~=s then t.lastClassText=s;t:SetText(s) end
end
local function cell(f,i)
    local b=f.classCells[i]
    if b then return b end
    b=CreateFrame("Frame",nil,f);b:EnableMouse(false);f.classCells[i]=b
    b.back=fill(b,.06,.105,.15,1)
    b.icon=fill(b,1,1,1,1);b.icon:SetDrawLayer("BORDER")
    if b.icon.SetTexCoord then b.icon:SetTexCoord(.07,.93,.07,.93) end
    b.strip=rect(b,0,0,1,3,1,1,1);b.strip:SetDrawLayer("ARTWORK")
    b.strip:ClearAllPoints();b.strip:SetPoint("BOTTOMLEFT")
    b.time=text(b,0,0,1,"CENTER");b.time:ClearAllPoints();b.time:SetPoint("CENTER")
    UI.fonts[b.time]=nil
    return b
end
local function hits(f,b,i,x,y,available)
    if locked() then UI.pending=true;return end
    local pet=f.key=="petCommands"
    local native=_G[(pet and "PetActionButton" or "ShapeshiftButton")..i]
    local enabled=available and native and native.Click and not UI.saved and not UI.unlocked
        and (not pet or RegisterStateDriver and UnregisterStateDriver)
    local hit=b.hit
    if hit then
        if hit.driver then UnregisterStateDriver(hit,"visibility");hit.driver=nil end
        hit:Hide()
    end
    if not enabled then return end
    if not hit then
        hit=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate");b.hit=hit
        hit:SetFrameStrata("MEDIUM");hit:SetClampedToScreen(true)
        hit:RegisterForClicks("LeftButtonUp","RightButtonUp")
        hit:SetAttribute("type","click")
        UI.highlight(hit)
        local function drawHelp(self)
            if not b.actionName then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if pet and GameTooltip.SetPetAction then GameTooltip:SetPetAction(i)
            elseif GameTooltip.SetText then GameTooltip:SetText(b.actionName) end
            GameTooltip:Show()
        end
        hit:SetScript("OnEnter",function(self) UI.hover(self,true);UI.helpEnter(self,drawHelp) end)
        hit:SetScript("OnLeave",UI.leaveButton)
    end
    hit:SetAttribute("clickbutton",native)
    hit:SetScale(f.cfg.scale);hit:SetSize(f.cfg.size,f.cfg.size)
    hit:ClearAllPoints();hit:SetPoint("TOPLEFT",UIParent,"TOPLEFT",
        f.cfg.x*UIParent:GetWidth()/f.cfg.scale-f:GetWidth()/2+x,-f.cfg.y*UIParent:GetHeight()/f.cfg.scale-y)
    hit:SetFrameLevel(f:GetFrameLevel()+5)
    if pet then RegisterStateDriver(hit,"visibility","[pet] show; hide");hit.driver=true
    else hit:Show() end
end
function UI.buildClass()
    for key in pairs(specs) do
        local f=base(key);f.classCells={};f.title=text(f,5,0,260,"CENTER");UI.fonts[f.title]=nil
    end
end
function UI.layoutClass(f,c)
    local info=f.key=="classHUD"
    local n=info and 6 or f.key=="petCommands" and 10 or math.min(10,optional(GetNumShapeshiftForms) or 0)
    f.count=n;f.due=0;f.buffDue=0;f.abilityDue=0
    if n==0 and (UI.saved or UI.unlocked) then n=3 end
    n=math.max(1,n)
    local cols=math.min(c.columns,n)
    local head=c.labels and c.fontSize+9 or 4
    local w=info and c.width or cols*(c.size+c.gap)-c.gap+8
    local h=info and c.size or math.ceil(n/cols)*(c.size+c.gap)-c.gap
    f:SetSize(w,head+h+4);f.title:SetSize(w-10,head);show(f.title,c.labels)
    panelFont(f.title,c,c.fontSize,c.outline)
    local count=info and (UI.class=="ROGUE" or UI.class=="DRUID") and 5 or n
    f.slotsShown=count
    local width=info and (w-8-(count-1)*c.gap)/count or c.size
    for i=1,math.max(#f.classCells,(not c.hidden and count or 0)) do
        local b=cell(f,i)
        local x=4+(i-1)%(info and count or cols)*(width+c.gap)
        local y=head+(info and 0 or math.floor((i-1)/cols)*(c.size+c.gap))
        b:ClearAllPoints();b:SetPoint("TOPLEFT",x,-y);b:SetSize(width,c.size)
        b.strip:SetWidth(width);b.time:SetSize(width,c.size);panelFont(b.time,c,math.min(c.fontSize,c.size-2),true)
        show(b,i<=count)
        if not info then hits(f,b,i,x,y,not c.hidden and i<=f.count) end
    end
end
local function classInfo(f,c,demo,now)
    local class=UI.class
    local kind=UnitPowerType("player")
    local resource=resources[kind] or generic
    local title=UI.formName() or UI.className
    local cur=UnitPower("player")
    local suffix=resource[1].." "..number(cur)
    local combo=class=="ROGUE" or class=="DRUID"
    local points=combo and (demo and 3 or optional(GetComboPoints,"player","target") or 0)
    if combo then suffix=suffix.."   "..points.."/5"
    elseif class=="WARLOCK" then suffix=suffix.."   Shards "..number(optional(GetItemCount,6265))
    elseif class=="HUNTER" and c.petInfo and UnitExists("pet") then
        suffix="Pet "..number(UnitHealth("pet")).."   Focus "..number(UnitPower("pet"))
    end
    put(f.title,mint..title.."|r  "..suffix)
    local accent=palette[c.accent-1] or palette[UI.classSpec[1]]
    local watches=not combo and class~="DEATHKNIGHT"
    if watches and not demo and now>=f.buffDue then
        f.buffDue=now+1
        f.classBuffs=f.classBuffs or {}
        for name in pairs(f.classBuffs) do f.classBuffs[name]=nil end
        if UnitBuff then
            for i=1,40 do
                local name,_,_,_,_,_,expires=UnitBuff("player",i)
                if not name then break end
                if UI.watchNames[name] then f.classBuffs[name]=expires or 0 end
            end
        end
    end
    local refresh=now>=f.abilityDue
    if refresh then f.abilityDue=now+5 end
    for i=1,f.slotsShown do
        local b=f.classCells[i]
        local value,art,lit,color="",nil,false,accent
        if combo then
            lit=i<=points;value=c.keys and tostring(i) or ""
        elseif class=="DEATHKNIGHT" and (GetRuneCooldown or demo) then
            local k=demo and math.ceil(i/2) or optional(GetRuneType,i) or 0
            local start,duration,ready
            if demo then start,duration,ready=now-3,10,i%2==1
            else start,duration,ready=GetRuneCooldown(i) end
            local left=math.max(0,(start or 0)+(duration or 0)-now)
            lit=ready==true or ready==1;color=palette[runeColors[k]] or accent
            value=not lit and left>0 and c.timers and tostring(math.ceil(left)) or (runeNames[k] or "?"):sub(1,1)
        else
            local id=db.hud.watch[i] or 0
            if id>0 then
                if refresh or b.spellID~=id then
                    local name,_,icon=GetSpellInfo(id)
                    b.spellID=id;b.spellName=name;b.spellArt=icon
                    b.learned=name and (not IsSpellKnown or IsSpellKnown(id) or GetSpellInfo(name)~=nil)
                end
                local name=b.spellName
                local ends=not demo and f.classBuffs and f.classBuffs[name]
                if name and (demo or b.learned or ends) then
                    art=b.spellArt
                    if ends and (ends==0 or ends>now) then
                        lit=true;color=palette[6]
                        value=c.timers and (ends==0 and "UP" or clockText(ends-now)) or ""
                    else
                        local start,duration
                        if demo then start,duration=now-1,i%2==0 and 8 or 0
                        elseif GetSpellCooldown then start,duration=GetSpellCooldown(name) end
                        local left=duration and duration>1.5 and start and start+duration-now or 0
                        lit=left>0
                        if lit and c.timers then value=clockText(left) end
                    end
                elseif name then
                    value="–";color=palette[17]
                end
            end
        end
        if b.art~=art or not b.painted then
            b.art=art;b.painted=true
            if art then b.icon:SetTexture(art) end
            show(b.icon,art)
        end
        if b.lit~=lit or b.tone~=color then
            b.tone=color;b.lit=lit
            b.back:SetTexture(color[3],color[4],color[5],lit and .72 or .12)
            b.strip:SetTexture(color[3],color[4],color[5],lit and 1 or .24)
        end
        put(b.time,value)
    end
end
function UI.drawClass(f,now)
    if now<f.due then return end
    f.due=now+.2
    local c=f.cfg
    local pet=f.key=="petCommands"
    local missing=pet and not UnitExists("pet") or f.count==0
    local demo=UI.sample or c.ghost or missing and (UI.saved or UI.unlocked)
    if missing and not demo then f:Hide();return end
    if not f:IsShown() then f:Show() end
    UI.previewTag(f,demo)
    if f.key=="classHUD" then classInfo(f,c,demo,now);return end
    local title=pet and (UnitName("pet") or "Pet") or UI.formName() or "Forms"
    if pet and c.petInfo and not demo then
        local p=resources[UnitPowerType("pet")] or generic
        title=title.."   "..p[1].." "..number(UnitPower("pet"))
    end
    put(f.title,mint..title)
    for i=1,f.slotsShown do
        local b=f.classCells[i]
        local name,icon,token,on,allowed,auto,start,duration
        if demo then
            local rank;name,rank,icon=GetSpellInfo(UI.classSpec[3][(i-1)%6+1])
            on=i==1;auto=i==3
        elseif pet and GetPetActionInfo then
            local rank
            name,rank,icon,token,on,allowed,auto=GetPetActionInfo(i)
            if token then name=_G[name] or name;icon=_G[icon] or icon end
            if GetPetActionCooldown then start,duration=GetPetActionCooldown(i) end
        elseif not pet and GetShapeshiftFormInfo then
            icon,name,on=GetShapeshiftFormInfo(i)
            if GetShapeshiftFormCooldown then start,duration=GetShapeshiftFormCooldown(i) end
        end
        b.actionName=name
        if b.art~=icon then b.art=icon;if icon then b.icon:SetTexture(icon) end end
        show(b.icon,icon);show(b.strip,on or auto)
        if on or auto then
            local a=auto and palette[6] or palette[c.accent-1] or palette[db.hud.accent]
            b.strip:SetTexture(a[3],a[4],a[5],1)
        end
        local left=start and duration and duration>1.5 and start+duration-now or 0
        put(b.time,c.timers and left>0 and clockText(left) or c.keys and not icon and tostring(i) or "")
    end
end
end
local function drawWidget(key,f,now)
    if f.classCells then UI.drawClass(f,now);return end
    if f.groupPanel then UI.drawGroup(f);return end
    if key=="map" or key=="run" then UI.drawWorld(f,now);return end
    if f.lines then
        UI.previewTag(f,f.cfg.ghost or UI.sample)
        if now>=(f.due or 0) then
            f.due=now+(key=="quests" and 2 or .5)
            if key=="progress" then drawProgress(f) else drawQuests(f) end
            dockPanel(f)
        end
        show(f,not f.runSlot and (not (f.emptyList and f.cfg.hideEmpty) or UI.saved or UI.unlocked))
        return
    end
    if f.index then totemUpdate(f,now,UI.sample or f.cfg.ghost)
    elseif key=="alerts" or key=="plates" then timerUpdate(f,now,UI.sample)
    elseif f.bar then actionUpdate(f,now)
    else
        local example=UI.sample or ((UI.saved or UI.unlocked) and not UnitExists(key))
        unitUpdate(f,now,example);UI.previewTag(f,example or f.cfg.ghost or UI.vitalTest==key);return
    end
    UI.previewTag(f,f.cfg.ghost or f.example or (f.index and UI.sample))
end
local function report(key,err)
    UI.errors=UI.errors or {}
    if UI.errors[key]~=err then
        UI.errors[key]=err
        say(key.." display unavailable. "..tostring(err))
    end
end
function UI.reportPlateError(err) report("NPC nameplate",err) end
local function updateWidgets(phase)
    local now=GetTime()
    if not phase or phase==2 then
        local ok,err=pcall(nearby,now)
        if not ok then
            for _,p in ipairs(platePool) do p:Hide() end
            UI.releasePlate()
            report("Nameplate",err)
        end
        if phase==2 then return end
    end
    for key,f in pairs(UI.widgets) do
        if not phase or phase==((f.bar or f.index) and 1 or 3) then
            if not f.cfg.hidden and not (f.bar and UI.barFallback and UI.barFallback[f.bar]) then
                local success,problem=pcall(drawWidget,key,f,now)
                if not success then report(key,problem) end
            else f:Hide() end
        end
    end
end
-- Persist logical edges instead of parenting secure controls to mutable HUD frames.
do
    local function id(f)
        if not f then return end
        if f==meter then return "meter" end
        if f==stats then return "stats" end
        if f==EchoLedger_chat then return "chat" end
        if f==EchoLedgerInventory then return "inventory" end
        if f==EchoLedgerDungeons then return "dungeons" end
        if f.menuIndex then return "menu"..f.menuIndex end
        if f.slotOwner then return f.slotOwner.key..":"..f.dockIndex end
        return f.key
    end
    local function find(k)
        if k=="meter" then return meter end
        if k=="stats" then return stats end
        if k=="chat" then return EchoLedger_chat end
        if k=="buffs" then return EchoLedgerBuffMover end
        if k=="inventory" then return EchoLedgerInventory end
        if k=="dungeons" then return EchoLedgerDungeons end
        local menu=k:match("^menu(%d+)$")
        if menu then return _G["EchoLedgerMenuTile"..menu] end
        local key,i=k:match("^(bar%d+):(%d+)$")
        if key then
            local bar=UI.widgets[key]
            if bar and bar.cfg and bar.cfg.pins[tonumber(i)] then return bar.slots[tonumber(i)] end
            return
        end
        return UI.widgets[k]
    end
    function UI.dockAllowed(f)
        local h=db.hud
        return h.linkEdges and not h.dockOff[id(f)]
    end
    local function loops(child,parent)
        local seen={}
        while parent do
            if parent==child or seen[parent] then return true end
            seen[parent]=true
            local link=db.hud.dockLinks[parent]
            if parent=="run" and db.hud.run.dock then parent="map"
            else parent=link and link.to end
        end
    end
    -- Transient inventory windows may snap to a control, never own its position.
    local function bagFollower(key)
        return key:match("^bar%d") or key:match("^menu%d")
    end
    function UI.setDock(f,link)
        local child=id(f)
        if not child then return end
        local h=db.hud
        h.dockLinks[child]=nil
        if not link or not UI.dockAllowed(f) then return end
        local parent=id(link.frame)
        if not parent or parent=="inventory" and bagFollower(child) or loops(child,parent) then return end
        h.dockLinks[child]={to=parent,side=link.side,ratio=link.ratio,offset=link.offset}
    end
    function UI.dockDrop(f,c)
        if not UI.dockAllowed(f) then UI.setDock(f);return end
        local _,_,_,link=UI.snapFrame(f,c)
        UI.setDock(f,link)
    end
    local function position(f,x,y,w,h,sw,sh)
        x=clamp(x,w/2,sw-w/2)/sw;y=clamp(y,0,sh-h)/sh
        if f.slotOwner then
            local bar,i=f.slotOwner,f.dockIndex
            local pin=bar.cfg.pins[i]
            local bottom=1-y-h/2/sh
            if not pin or (math.abs(pin.x-x)*sw<.1 and math.abs(pin.y-bottom)*sh<.1) then return end
            pin.x=x;pin.y=bottom
            anchorSlot(f,bar.cfg,i)
            local p=secure[bar.key]
            if p and p.committed and not UI.saved then anchorSlot(p.keys[i],bar.cfg,i) end
            return
        end
        local c=f.cfg
        if not c or not c.x or not c.y then return end
        local dx,dy=x-c.x,y-c.y
        if math.abs(dx)*sw<.1 and math.abs(dy)*sh<.1 then return end
        c.x=x;c.y=y
        if f.bar then
            local p=secure[f.key]
            for i,pin in pairs(c.pins) do
                if i<=c.count and not db.hud.dockLinks[f.key..":"..i] then
                    pin.x=pin.x+dx;pin.y=pin.y-dy;anchorSlot(f.slots[i],c,i)
                    if p and p.committed and not UI.saved then anchorSlot(p.keys[i],c,i) end
                end
            end
        end
        if f==EchoLedgerInventory then
            db.hud.inventory.x=x;db.hud.inventory.y=y
        elseif f==EchoLedgerDungeons then
            db.hud.dungeons.x=x;db.hud.dungeons.y=y
        elseif c.rack or c.ghost and f.key and UI.widgets[f.key] then
            local saved=cfg(f.key)
            saved.x=x;saved.y=y
            if c.rack then saved.rackMoved=true end
        end
        place(f)
        if f.afterMove then f.afterMove() end
        if f.classCells and f.key~="classHUD" and not UI.saved and not UI.unlocked then
            UI.layoutClass(f,c)
        end
        local proxy=f.hit or (f.groupPanel and f.anchor) or secure[f.key] or unitButtons[f.key]
        if proxy and proxy.cfg and not UI.saved then proxy.cfg=c;place(proxy) end
    end
    function UI.followDocks()
        local h=db.hud
        if not h.linkEdges or not next(h.dockLinks) or locked() or UI.moving then return end
        local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
        local visited={}
        local function follow(k)
            if visited[k] then return end
            visited[k]=true
            local link=h.dockLinks[k]
            if not link or h.dockOff[k] or k=="run" and h.run.dock then return end
            if link.to=="inventory" and bagFollower(k) then return end
            follow(link.to)
            local f,other=find(k),find(link.to)
            if not f or f.moving or f.sizing or (not f:IsShown() and not f.runSlot) then return end
            if (k=="progress" or k=="quests") and autoDock(k,f.cfg) then return end
            local l,r,b,t=screenRect(other)
            if not l then return end
            local scale=f:GetScale()*(f.slotOwner and f.slotOwner:GetScale() or 1)
            local w,height=f:GetWidth()*scale,f:GetHeight()*scale
            local side=link.side
            local menuPair=f.menuIndex and other and other.menuIndex and h.shortcuts.align
            local gap=menuPair and h.shortcuts.gap*h.shortcuts.scale or h.barGap
            local x,y
            if side=="below" or side=="above" then
                x=l+w/2+(r-l-w)*link.ratio+link.offset
                y=side=="below" and sh-b+gap or sh-t-height-gap
            else
                y=sh-t+(t-b-height)*link.ratio+link.offset
                if menuPair and math.abs(y+height-(sh-b))<=h.edgeSnap then y=sh-b-height end
                x=side=="right" and r+gap+w/2 or l-gap-w/2
            end
            position(f,x,y,w,height,sw,sh)
        end
        for k in pairs(h.dockLinks) do follow(k) end
    end
end
function UI.snapFrame(f,c,w,h,slot)
    if c.snap==false or (IsAltKeyDown and IsAltKeyDown()) then return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local x,y=c.x*sw,c.y*sh
    w=w or f:GetWidth()*(c.scale or 1);h=h or f:GetHeight()*(c.scale or 1)
    local linkable=UI.dockAllowed(f)
    if linkable and f.key=="run" and UI.mapState and db.hud.edgeSnap>0 then
        local left,right,bottom=screenRect(UI.widgets.map)
        if left and x>=left-db.hud.edgeSnap and x<=right+db.hud.edgeSnap and math.abs(y-(sh-bottom))<=db.hud.edgeSnap then
            local center=(left+right)/2
            c.x=center/sw;c.y=1-bottom/sh
            return center,sh-bottom,right-left
        end
    end
    local link,best
    local dx,dy=db.hud.edgeSnap+.001,db.hud.edgeSnap+.001
    local ax,ay
    local function nearX(v) if math.abs(x-v)<dx then ax=v;dx=math.abs(x-v) end end
    local function nearY(v) if math.abs(y-v)<dy then ay=v;dy=math.abs(y-v) end end
    local gap=db.hud.barGap
    if db.hud.edgeSnap>0 then
        nearX(sw/2);nearX(w/2+gap);nearX(sw-w/2-gap)
        nearY((sh-h)/2);nearY(gap);nearY(sh-h-gap)
        local function align(other,spacing)
            if other==f then return end
            local l,r,b,t=screenRect(other)
            if not l then return end
            local top,bottom=sh-t,sh-b
            local menuPair=f.menuIndex and other.menuIndex and db.hud.shortcuts.align
            if menuPair then spacing=db.hud.shortcuts.gap*db.hud.shortcuts.scale end
            local close=db.hud.edgeSnap+spacing
            if x+w/2<l-close or x-w/2>r+close or y+h<top-close or y>bottom+close then return end
            if linkable and not other.slotOwner and other~=f.slotOwner and not (other.key=="run" and f.key=="map" and db.hud.run.dock) then
                local function offer(side,d,overlap)
                    if d>db.hud.edgeSnap or overlap<1 then return end
                    local score=d-overlap*.0001
                    if not best or score<best then
                        best=score;link={frame=other,side=side,l=l,r=r,top=top,bottom=bottom,gap=spacing,menuPair=menuPair}
                    end
                end
                local across=math.min(r,x+w/2)-math.max(l,x-w/2)
                local down=math.min(bottom,y+h)-math.max(top,y)
                offer("below",math.abs(y-bottom-spacing),across)
                offer("above",math.abs(y+h+spacing-top),across)
                offer("left",math.abs(x+w/2+spacing-l),down)
                offer("right",math.abs(x-w/2-spacing-r),down)
            end
            nearX(l+w/2);nearX(r-w/2);nearX((l+r)/2)
            nearX(l-spacing-w/2);nearX(r+spacing+w/2)
            nearY(top);nearY(bottom-h);nearY((top+bottom-h)/2)
            nearY(top-spacing-h);nearY(bottom+spacing)
        end
        for _,other in pairs(UI.widgets) do
            if other~=f and other.cfg and not other.cfg.hidden then
                align(other,gap)
                if other.bar and (slot or not f.bar) then
                    for i=1,other.cfg.count do align(other.slots[i],other.cfg.gap*other.cfg.scale) end
                end
            end
        end
        align(meter,gap);align(stats,gap);align(EchoLedger_chat,gap);align(EchoLedgerBuffMover,gap)
        if not (f.bar or f.slotOwner or f.menuIndex) then align(EchoLedgerInventory,gap) end
        align(EchoLedgerDungeons,gap)
        for i=1,#UI.shortcuts do align(_G["EchoLedgerMenuTile"..i],gap) end
    end
    UI.snap(c)
    if ax then c.x=ax/sw end
    if ay then c.y=ay/sh end
    if link then
        local horizontal=link.side=="below" or link.side=="above"
        gap=link.gap
        if not horizontal and link.menuPair and math.abs(y+h-link.bottom)<=db.hud.edgeSnap then
            ay=link.bottom-h;c.y=ay/sh
        end
        local base=horizontal and link.l or link.top
        local extent=horizontal and link.r-link.l-w or link.bottom-link.top-h
        local shift=(horizontal and c.x*sw-w/2 or c.y*sh)-base
        link.ratio=0;link.offset=shift
        for _,ratio in ipairs({.5,1}) do
            local delta=shift-extent*ratio
            if math.abs(delta)<math.abs(link.offset) then link.offset=delta;link.ratio=ratio end
        end
        if horizontal then
            ay=link.side=="below" and link.bottom+gap or link.top-gap-h;c.y=ay/sh
        else
            ax=link.side=="right" and link.r+gap+w/2 or link.l-gap-w/2;c.x=ax/sw
        end
    end
    return ax,ay,nil,link
end
function UI.snapPreview(f)
    local guide=UI.guide
    local owner=f.slotOwner or f
    local cfg=owner.cfg
    local l,r,b,t=screenRect(f)
    if not l or not cfg then if guide then guide:Hide() end;return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local w,h=r-l,t-b
    local c={x=(l+r)/2/sw,y=1-t/sh,snap=cfg.snap}
    local ax,ay,dockWidth,link=UI.snapFrame(f,c,w,h,f.slotOwner)
    if dockWidth then w=dockWidth end
    if not (ax or ay) then if guide then guide:Hide() end;return end
    if not guide then
        guide=CreateFrame("Frame","EchoLedgerSnapGuide",UIParent)
        guide:SetFrameStrata("HIGH");guide:EnableMouse(false)
        fill(guide,.15,1,.75,.10)
        for i=1,4 do guide[i]=rect(guide,0,0,1,1,.35,1,.79,.95) end
        UI.guide=guide
    end
    if link or dockWidth then guide[1]:SetTexture(1,.76,.28,1) else guide[1]:SetTexture(.35,1,.79,.95) end
    local x=clamp(c.x*sw-w/2,0,math.max(0,sw-w))
    local y=clamp(c.y*sh,0,math.max(0,sh-h))
    guide:ClearAllPoints();guide:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x,-y);guide:SetSize(w,h)
    local function edge(i,dx,dy,width,height)
        local line=guide[i]
        line:ClearAllPoints();line:SetPoint("TOPLEFT",dx,-dy);line:SetSize(width,height)
    end
    local ex,ey=ay and 42 or 0,ax and 42 or 0
    edge(1,-ex,0,w+2*ex,1);edge(2,-ex,h-1,w+2*ex,1)
    edge(3,0,-ey,1,h+2*ey);edge(4,w-1,-ey,1,h+2*ey)
    guide:Show()
end
function UI.startMove(f)
    if locked() or not (UI.saved or UI.unlocked) or UI.moving then return end
    UI.dragged=true;UI.remember();UI.moving=f
    if f.bar then
        local c=f.cfg
        -- Pins use bottom-up screen coordinates. Attach them to the bar
        -- temporarily so the entire group follows the cursor during a drag.
        f.dragX,f.dragY=c.x,c.y
        for i,pin in pairs(c.pins) do
            local slot=f.slots[i]
            if slot and i<=c.count then
                slot:ClearAllPoints()
                slot:SetPoint("CENTER",f,"TOP",(pin.x-c.x)*UIParent:GetWidth()/c.scale/slot:GetScale(),
                    (pin.y+c.y-1)*UIParent:GetHeight()/c.scale/slot:GetScale())
            end
        end
    end
    f:StartMoving()
end
function UI.finishMove(f)
    if UI.moving~=f then return end
    UI.moving=nil;f:StopMovingOrSizing()
    if UI.guide then UI.guide:Hide() end
    if f.finishSlot then f.finishSlot(false);return end
    if not locked() then
        if f.bar then f.cfg.flow=false end
        if f.lines or f.key=="run" then f.cfg.dock=false;f.dockX=nil;f.dockY=nil end
        pos(f)
        local _,_,dockWidth,link=UI.snapFrame(f,f.cfg)
        UI.setDock(f,link)
        if f.key=="run" then f.cfg.dock=dockWidth~=nil end
        if f.cfg.rack then
            local c=cfg(f.key)
            c.rackMoved=true;c.x=f.cfg.x;c.y=f.cfg.y
        end
    end
    if f.bar and f.dragX then
        local c=f.cfg
        local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
        local w,h=f:GetWidth()*c.scale/(2*sw),f:GetHeight()*c.scale/sh
        local sx,sy=c.size*c.scale/(2*sw),c.size*c.scale/(2*sh)
        local xmin,xmax=w-f.dragX,1-w-f.dragX
        local ymin,ymax=-f.dragY,1-h-f.dragY
        for i,pin in pairs(c.pins) do
            if i<=c.count then
                xmin=math.max(xmin,sx-pin.x);xmax=math.min(xmax,1-sx-pin.x)
                ymin=math.max(ymin,pin.y+sy-1);ymax=math.min(ymax,pin.y-sy)
            end
        end
        local dx,dy=0,0
        if not locked() then
            dx=clamp(c.x-f.dragX,xmin,xmax);dy=clamp(c.y-f.dragY,ymin,ymax)
            c.x=f.dragX+dx;c.y=f.dragY+dy
        end
        local panel=secure[f.key]
        for i,pin in pairs(c.pins) do
            if i<=c.count then
                pin.x=pin.x+dx;pin.y=pin.y-dy
                anchorSlot(f.slots[i],c,i)
                if UI.unlocked and panel and panel.committed and not locked() then anchorSlot(panel.keys[i],c,i) end
            end
        end
        f.dragX=nil;f.dragY=nil
    end
    if f.bar and f.cfg.ghost and not locked() then
        local saved=cfg(f.key)
        saved.x,saved.y=f.cfg.x,f.cfg.y
    end
    place(f)
    if f.key=="run" then UI.layoutRun() end
    if f.afterMove and not locked() then
        f.afterMove()
        if f.menuIndex then
            local pin=db.hud.shortcuts.offsets[f.menuIndex]
            if pin then pin.free=IsAltKeyDown and IsAltKeyDown() or nil end
            UI.alignDroppedMenu()
        end
    end
    if UI.unlocked and not locked() and f.key then
        local panel=secure[f.key] or unitButtons[f.key]
        if panel and panel.cfg then place(panel) end
    end
    UI.sync()
end
-- DragonUI redirects BuffFrame and ConsolidatedBuffs to its own mover.
-- Move that origin, leaving all native aura buttons and their scripts intact.
do
    local mover,original
    local function origin()
        if DragonUI_Buff and DragonUI_Buff.GetRight then return DragonUI_Buff end
        if not BuffFrame or not BuffFrame.GetPoint then return end
        if BuffFrame.GetNumPoints and BuffFrame:GetNumPoints()==0 then return end
        local _,a=BuffFrame:GetPoint(1)
        if a and a.toggleButton and a.GetRight and a.SetPoint then return a end
        if BuffFrame.GetRight and BuffFrame.SetPoint and a==UIParent then return BuffFrame end
    end
    local function rememberOrigin(a)
        if original then return end
        original={frame=a}
        for i=1,a:GetNumPoints() do original[i]={a:GetPoint(i)} end
    end
    local function release()
        if not original then return end
        local a=original.frame
        a:ClearAllPoints()
        for _,p in ipairs(original) do a:SetPoint(unpack(p)) end
        original=nil
    end
    local function makeMover()
        local box=frame("EchoLedgerBuffMover")
        box:SetFrameStrata("HIGH");box:SetFrameLevel(90);box:Hide()
        box.key="buffs";box.cfg={scale=1}
        fill(box,.19,.8,.71,.09)
        local line=rect(box,0,0,1,1,.4,1,.87,.94)
        line:ClearAllPoints();line:SetPoint("BOTTOMLEFT");line:SetPoint("BOTTOMRIGHT")
        local handle=button(box,0,0,68,function() end)
        box.handle=handle;fill(handle,.03,.075,.11,.98)
        caption(handle,mint.."Buffs","Move buffs","Drag edges to resize. Icons wrap and shrink to fit.")
        box:SetResizable(true);box:SetMinResize(64,40)
        UI.resizeEdges(box,function(dir)
            if locked() then return end
            UI.remember();box.sizing=dir
            if box.anchor then
                rememberOrigin(box.anchor);box.anchor:ClearAllPoints()
                box.anchor:SetPoint("TOPRIGHT",box,"TOPRIGHT",0,0)
            end
            box:StartSizing(dir)
        end,function()
            box:StopMovingOrSizing();box.sizing=nil
            local style=db.hud.auraStyle
            style.width=math.floor(box:GetWidth()/style.scale+.5);style.height=math.floor(box:GetHeight()/style.scale+.5)
            pos(box);box.afterMove();UI.flowAuras();UI.sync()
        end)
        box:SetScript("OnSizeChanged",function()
            if box.sizing then UI.aurasDirty=true end
        end)
        local function start()
            local a=box.anchor
            if not a or locked() or UI.moving then return end
            UI.startMove(box)
            if UI.moving~=box then return end
            rememberOrigin(a)
            a:ClearAllPoints();a:SetPoint("TOPRIGHT",box,"TOPRIGHT",0,0)
        end
        local function stop() UI.finishMove(box) end
        box.afterMove=function()
            local p=box.cfg
            db.hud.auraStyle.position={right=p.x+box:GetWidth()/(2*UIParent:GetWidth()),top=p.y}
            UI.buffLayout()
        end
        for _,hit in ipairs({box,handle}) do
            hit:EnableMouse(true);hit:RegisterForDrag("LeftButton")
            UI.bindSelect(hit,"buffs")
            hit:SetScript("OnDragStart",start);hit:SetScript("OnDragStop",stop)
        end
        return box
    end
    -- Pack the actual clickable buttons in UIParent units. Buffs and debuffs
    -- use separate rows. Shrink the common cell only when wrapping is insufficient.
    local moved={}
    function UI.flowAuras()
        local a=db.hud.auraStyle
        local custom=replacing("Buffs") and BuffFrame and BuffFrame.GetWidth
        local anchor=custom and (origin() or BuffFrame)
        local buffs,harmful={},{}
        local function collect(prefix,count,list)
            for i=1,count do
                local b=_G[prefix..i]
                if b and b.GetPoint and b.GetNumPoints and not (locked() and b.IsProtected and b:IsProtected()) then
                    if anchor and b:IsShown() and b:GetWidth()>0 and b:GetHeight()>0
                        and (not ConsolidatedBuffs or not b.GetParent or b:GetParent()~=ConsolidatedBuffs) then
                        list[#list+1]=b
                    elseif moved[b] then
                        b:SetScale(moved[b].scale)
                        b:ClearAllPoints()
                        for _,pt in ipairs(moved[b]) do b:SetPoint(unpack(pt)) end
                        moved[b]=nil
                    end
                end
            end
        end
        collect("TempEnchant",3,buffs);collect("BuffButton",40,buffs);collect("DebuffButton",40,harmful)
        if #buffs+#harmful==0 then return end
        local width,height=a.width*a.scale,a.height*a.scale
        if mover and mover.sizing then width=mover:GetWidth();height=mover:GetHeight() end
        local gap=a.gap
        local size,cols,rows
        for side=math.floor(a.iconSize*a.scale+.5),1,-1 do
            gap=math.min(math.floor(a.gap*a.scale+.5),math.floor(side/3))
            cols=math.floor((width+gap)/(side+gap))
            if cols>0 then
                rows=math.ceil(#buffs/cols)
                if (rows+math.ceil(#harmful/cols))*(side+gap)-gap<=height then size=side;break end
            end
        end
        if not size then return end
        local function arrange(list,flow,offset)
            for i,b in ipairs(list) do
                if not moved[b] then
                    moved[b]={scale=b:GetScale()}
                    for j=1,b:GetNumPoints() do moved[b][j]={b:GetPoint(j)} end
                end
                local scale=b.GetEffectiveScale and b:GetEffectiveScale()/UIParent:GetEffectiveScale() or b:GetScale()
                local factor=size/math.max(b:GetWidth(),b:GetHeight())
                if math.abs(scale-factor)>.0001 then b:SetScale(b:GetScale()*factor/scale) end
                local col=(i-1)%cols
                local x=(flow==1 and -width+size+col*(size+gap) or -col*(size+gap))/factor
                local y=-(offset+math.floor((i-1)/cols))*(size+gap)/factor
                local pt,parent,rel,dx,dy=b:GetPoint(1)
                if pt~="TOPRIGHT" or parent~=anchor or rel~="TOPRIGHT"
                    or math.abs((dx or 0)-x)>.05 or math.abs((dy or 0)-y)>.05 then
                    b:ClearAllPoints();b:SetPoint("TOPRIGHT",anchor,"TOPRIGHT",x,y)
                end
            end
        end
        arrange(buffs,a.buffFlow,0);arrange(harmful,a.debuffFlow,rows)
    end
    function UI.buffLayout()
        local editing=UI.saved or UI.unlocked
        if locked() then
            if mover then mover:Hide() end
            UI.pending=true;return
        end
        if mover and (UI.moving==mover or mover.sizing) then return end
        local a=origin()
        local enabled=db.hud.replace or not db.hud.original.Buffs
        local p=enabled and db.hud.auraStyle.position
        if original and (not p or original.frame~=a) then release() end
        if not a or not enabled then if mover then mover:Hide() end;return end
        -- DragonUI puts a FULLSCREEN mouse catcher over this row on Unlock.
        -- Release just its buff mover when we started that editor ourselves.
        if UI.nativeEditor and a==DragonUI_Buff and DragonUI and DragonUI.ShowUIFrame
            and a.IsMouseEnabled and a:IsMouseEnabled() then DragonUI.ShowUIFrame(a) end
        local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
        local scale=a:GetEffectiveScale()/UIParent:GetEffectiveScale()
        if p then
            rememberOrigin(a)
            local point,parent,relative,dx,dy=a:GetPoint(1)
            local x,y=p.right*sw/scale,-p.top*sh/scale
            if point~="TOPRIGHT" or parent~=UIParent or relative~="TOPLEFT"
                or math.abs((dx or 0)-x)>.1 or math.abs((dy or 0)-y)>.1 then
                a:ClearAllPoints();a:SetPoint("TOPRIGHT",UIParent,"TOPLEFT",x,y)
            end
        end
        if not editing then if mover then mover:Hide() end;return end
        local right,top=a:GetRight(),a:GetTop()
        if not right or not top then if mover then mover:Hide() end;return end
        right=right*scale;top=top*scale
        local width,height=30,28
        local function include(b)
            local l,_,bottom=screenRect(b)
            if l then width=math.max(width,right-l);height=math.max(height,top-bottom) end
        end
        for i=1,40 do include(_G["BuffButton"..i]);include(_G["DebuffButton"..i]) end
        include(ConsolidatedBuffs)
        if TemporaryEnchantFrame and TemporaryEnchantFrame.GetPoint then
            local _,relative=TemporaryEnchantFrame:GetPoint(1)
            if relative==ConsolidatedBuffs and relative then
                for i=1,3 do include(_G["TempEnchant"..i]) end
            end
        end
        if replacing("Buffs") and BuffFrame and BuffFrame.GetWidth then
            width,height=db.hud.auraStyle.width*db.hud.auraStyle.scale,db.hud.auraStyle.height*db.hud.auraStyle.scale
        end
        mover=mover or makeMover()
        mover.anchor=a
        mover:SetFrameStrata(UI.unlocked and "FULLSCREEN" or "HIGH")
        mover:SetFrameLevel(UI.unlocked and 115 or 90)
        mover.cfg.x=(right-width/2)/sw;mover.cfg.y=1-top/sh
        mover:SetSize(width,height);place(mover)
        local h=mover.handle;h:ClearAllPoints()
        if right-width>74 then h:SetPoint("RIGHT",mover,"TOPLEFT",-4,-12)
        elseif right<sw-74 then h:SetPoint("LEFT",mover,"TOPRIGHT",4,-12)
        else h:SetPoint("TOPRIGHT",mover,"BOTTOMRIGHT",0,-2) end
        mover:Show()
    end
end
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
    {"Quests","WatchFrame EbonholdQuestTracker"},
    {"Pet and stance","ShapeshiftBarFrame PetActionBarFrame DragonUI_PetBar DragonUI_StanceBar"},
    {"Trial HUD","ProjectEbonholdTrialHUD"},
    {"Torment","ProjectEbonholdPlayerRunFrame"}
}
local parked,parking={},nil
local barOwners={MainMenuBar=1,DragonUI_MainActionBar=1,DragonUI_MainActionBarArt=1,BonusActionBarFrame=1,
    MultiBarBottomLeft=2,MultiBarBottomRight=3,MultiBarRight=4,MultiBarLeft=5,DragonUI_ExtraBar1Container=6}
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
                if h.replace and (name=="ComboFrame" or name=="DragonUIComboPointBar") then f=nil end
                if f and f~=UIParent and f.GetParent and f.SetParent then hide[f]=name end
            end
        end
    end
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
    for f,parent in pairs(parked) do
        if not hide[f] then
            if f:GetParent()~=parking or pcall(f.SetParent,f,parent) then parked[f]=nil
            else report("Original UI","Could not restore a frame. Use /reload.") end
        end
    end
    for f,name in pairs(hide) do
        if not parking then parking=CreateFrame("Frame",nil,UIParent);parking:Hide() end
        local parent=f:GetParent()
        if parent and parent~=parking then
            local ok,err=pcall(f.SetParent,f,parking)
            if ok then parked[f]=parked[f] or parent else report(name,err) end
        end
    end
end
-- Preserve secure paging, keybinds, aura cancellation and the live minimap.
-- Only the added art changes visibility. Native icons and scripts remain intact.
local skins,skinList={},{}
local function skinTarget(group,name,kind,index)
    skinList[#skinList+1]={group=group,name=name,kind=kind,index=index}
end
local function series(group,prefix,n,kind)
    for i=1,n do skinTarget(group,prefix..i,kind,i) end
end
series("Pet and stance","PetActionButton",10,"pet")
series("Pet and stance","ShapeshiftButton",10,"stance")
series("Totems","MultiCastActionButton",12,"action")
series("Totems","MultiCastSlotButton",4)
skinTarget("Totems","MultiCastSummonSpellButton")
skinTarget("Totems","MultiCastRecallSpellButton")
series("Buffs","BuffButton",40,"buff")
series("Buffs","DebuffButton",40,"debuff")
series("Buffs","TempEnchant",3,"enchant")
skinTarget("Minimap","Minimap","map")
skinTarget("Trial HUD","ProjectEbonholdTrialHUD","trial")
skinTarget("Bags and menu","MainMenuBarBackpackButton","bags")
for i=0,3 do skinTarget("Bags and menu","CharacterBag"..i.."Slot") end
for stem in ("Character Spellbook Talent Achievement QuestLog Socials EchoJournal LFD Toolbelt MainMenu Help"):gmatch("%S+") do
    skinTarget("Bags and menu",stem.."MicroButton")
end
local function newSkin(f,spec)
    local box=CreateFrame("Frame",nil,f)
    box:SetAllPoints(f);box:EnableMouse(false)
    local v={box=box,spec=spec,edge={},source=f}
    skins[f]=v
    local kind=spec.kind
    if kind=="trial" then
        -- Put the backdrop on the source's background layer, below its clock and pips.
        v.back=fill(f,.02,.04,.07,.8)
    else
        box:SetFrameLevel(f:GetFrameLevel()+2)
    end
    for i,side in ipairs({"TOP","LEFT","RIGHT","BOTTOM"}) do
        local t=box:CreateTexture(nil,"OVERLAY")
        if i==1 or i==4 then
            t:SetPoint(side.."LEFT");t:SetPoint(side.."RIGHT");t:SetHeight(2)
        else
            t:SetPoint("TOP"..side);t:SetPoint("BOTTOM"..side);t:SetWidth(2)
        end
        v.edge[i]=t
    end
    if kind=="map" or kind=="bags" then
        local width=kind=="map" and 100 or 32
        local bg=rect(box,0,0,width,17,.016,.034,.058,.94)
        bg:ClearAllPoints();bg:SetPoint("BOTTOM",box,"BOTTOM",0,kind=="map" and 3 or 0)
        v.label=text(box,0,0,width,"CENTER")
        v.label:ClearAllPoints();v.label:SetPoint("CENTER",bg,"CENTER")
    elseif kind and kind~="trial" then
        if kind=="buff" or kind=="debuff" or kind=="enchant" then
            box:SetFrameLevel(f:GetFrameLevel()+18)
            v.originalAlpha={}
            v.art=fill(box,1,1,1,1)
            v.plate=rect(box,0,0,1,12,.012,.026,.045,.87)
            v.plate:SetDrawLayer("ARTWORK")
            v.duration=text(box,0,0,30,"CENTER")
            v.stack=text(box,0,0,30,"RIGHT")
        elseif kind=="action" or kind=="stance" or kind=="pet" then
            v.timer=text(box,0,0,46,"CENTER","GameFontNormal")
            v.timer:ClearAllPoints();v.timer:SetPoint("CENTER")
            v.shade=fill(box,.012,.02,.036,1);v.shade:Hide()
        end
        v.progress=rect(box,0,0,1,3,.3,.95,.8);v.progress:SetDrawLayer("OVERLAY")
        v.progress:ClearAllPoints();v.progress:SetPoint("BOTTOMLEFT");v.progress:Hide()
    end
    return v
end
function UI.auraChrome(v,restore)
    local f,id=v.source,v.spec.name
    if restore then
        for part,alpha in pairs(v.originalAlpha) do part:SetAlpha(alpha);v.originalAlpha[part]=nil end
        return
    end
    local function dim(part)
        if part and part.GetAlpha and part.SetAlpha then
            if v.originalAlpha[part]==nil then v.originalAlpha[part]=part:GetAlpha() end
            if part:GetAlpha()~=0 then part:SetAlpha(0) end
        end
    end
    dim(f.duiHost);dim(f.duiSkin);dim(_G[id.."Border"]);dim(_G[id.."Duration"]);dim(_G[id.."Count"])
    local cd=_G[id.."Cooldown"] or f.cooldown
    if cd then dim(cd);dim(cd._duiAuraText) end
end
local function applySkin(v)
    local c=palette[db.hud.accent]
    local bad=v.spec.kind=="debuff"
    for i,t in ipairs(v.edge) do
        if i==1 then t:SetTexture(bad and 1 or c[3],bad and .2 or c[4],bad and .25 or c[5],.95)
        else t:SetTexture(.012,.026,.045,.93) end
        show(t,v.spec.kind~="map" and (i==1 or not db.hud.minimal))
    end
    if v.art then
        local a=db.hud.auraStyle
        local tint=palette[a.accent-1] or c
        local z=a.zoom/100
        if v.art.SetTexCoord then v.art:SetTexCoord(z,1-z,z,1-z) end
        for i,t in ipairs(v.edge) do
            local full=a.style==2 or i==1 and a.style==1
            if full then t:SetTexture(bad and 1 or tint[3],bad and .22 or tint[4],bad and .25 or tint[5],.95)
            else t:SetTexture(.01,.02,.04,.95) end
            show(t,a.style~=4)
        end
        local size=math.min(a.size,math.floor(v.source:GetWidth()/2.3))
        size=math.max(8,size)
        local w=v.source:GetWidth()-2
        v.plate:ClearAllPoints();v.plate:SetPoint("BOTTOM",0,2);v.plate:SetSize(w,size+2)
        v.duration:ClearAllPoints();v.duration:SetPoint("BOTTOM",0,2);v.duration:SetSize(w,size+2)
        v.stack:ClearAllPoints();v.stack:SetPoint("TOPRIGHT",-2,-1);v.stack:SetSize(w,size+2)
        panelFont(v.duration,a,size,true);panelFont(v.stack,a,size,true)
        v.progress:SetHeight(2)
    end
    if v.back then v.back:Show();v.back:SetTexture(.02,.04,.07,db.hud.minimal and .2 or .82) end
    v.box:Show()
end
local function updateSkin(v,now)
    local f,s=v.source,v.spec
    if not f:IsVisible() then return end
    local k,i=s.kind,s.index
    if k=="map" then
        local x,y
        if GetPlayerMapPosition then x,y=GetPlayerMapPosition("player") end
        v.label:SetText(x and y and (x>0 or y>0) and ("%.1f  %.1f"):format(x*100,y*100) or (GetGameTime and ("%02d:%02d"):format(GetGameTime()) or ""))
    elseif k=="bags" then
        local n=0
        if GetContainerNumFreeSlots then
            for bag=0,4 do n=n+(GetContainerNumFreeSlots(bag) or 0) end
        end
        v.label:SetText(n>0 and mint..n or "|cffff705e0")
    elseif v.progress then
        local start,duration,remaining
        local aura=k=="buff" or k=="debuff"
        local stacks,artwork
        if aura then
            local query=k=="buff" and UnitBuff or UnitDebuff
            local index=f.GetID and f:GetID() or 0
            local name,_,art,count,_,d,expires,_,_,_,spell=query(UnitHasVehicleUI and UnitHasVehicleUI("player") and "vehicle" or "player",index>0 and index or i)
            stacks=count
            if name then artwork=UI.auraArt(art,spell,name) end
            duration=d;remaining=expires and expires-now
        elseif k=="pet" and GetPetActionCooldown then start,duration=GetPetActionCooldown(i)
        elseif k=="stance" and GetShapeshiftFormCooldown then start,duration=GetShapeshiftFormCooldown(i)
        elseif k=="action" and type(f.action)=="number" and f.action>0 then start,duration=GetActionCooldown(f.action)
        elseif k=="enchant" and GetWeaponEnchantInfo then
            local _,a,left,_,b,right=GetWeaponEnchantInfo()
            stacks=i==1 and left or right
            remaining=(i==1 and a or i==2 and b or 0)/1000
            v.longest=math.max(v.longest or 0,remaining);duration=v.longest
        end
        if start and duration then remaining=start+duration-now end
        local active=duration and duration>1.5 and remaining and remaining>0
        if v.art then
            local style=db.hud.auraStyle
            local native=f.icon or _G[s.name.."Icon"]
            local tex=artwork or (native and native.GetTexture and native:GetTexture())
            if tex then v.art:SetTexture(tex) end
            show(v.art,tex);UI.auraChrome(v,false)
            local timed=active and style.timers
            show(v.plate,timed);show(v.duration,timed)
            if timed then
                local label=remaining>=3600 and math.ceil(remaining/3600).."h" or clockText(remaining)
                v.duration:SetText(label)
                if v.duration.SetTextColor then
                    if remaining<=5 then v.duration:SetTextColor(1,.45,.4) else v.duration:SetTextColor(1,1,1) end
                end
            end
            v.stack:SetText(style.stacks and stacks and stacks>1 and tostring(stacks) or "")
            if v.stack.SetTextColor then v.stack:SetTextColor(1,.81,.39) end
        end
        show(v.progress,active and (not v.art or db.hud.auraStyle.line))
        if v.timer then
            local on=active and db.hud.cleanTimers
            show(v.shade,on)
            UI.cooldownIcon(v,now,on and remaining or 0,duration,nil,nil,nil,db.hud.cleanTimers and (f.action or i))
            v.timer:SetText(on and gold..clockText(remaining) or "")
        end
        if active then
            v.progress:SetWidth(math.max(1,f:GetWidth()*clamp(remaining/duration,0,1)))
            if k=="debuff" or (aura and remaining<=3) then v.progress:SetTexture(1,.25,.28,.98)
            elseif aura or k=="enchant" then v.progress:SetTexture(.28,.92,.72,.98)
            else v.progress:SetTexture(1,.65,.23,.98) end
        end
    end
end
local nextScan,nextPaint=0,0
local function paintControls(force)
    local now=GetTime()
    if not force and (not db.hud.replace or now<nextPaint) then return end
    nextPaint=now+.25
    if force or (now>=nextScan and not locked()) then
        nextScan=now+2
        for _,spec in ipairs(skinList) do
            local f=_G[spec.name]
            if f and f.CreateTexture then
                local v=skins[f]
                if replacing(spec.group) and not (spec.group=="Bags and menu" and UI.menuActive) and not (spec.kind=="map" and UI.mapState) then
                    if not v and not locked() then
                        local ok,result=pcall(newSkin,f,spec)
                        if ok then v=result else skins[f]=nil;report(spec.name,result) end
                    end
                    if v and (force or not v.on) then v.on=true;applySkin(v) end
                elseif v then
                    if v.art and v.on then UI.auraChrome(v,true) end
                    v.on=false;v.box:Hide();if v.back then v.back:Hide() end
                end
            end
        end
    end
    for _,v in pairs(skins) do
        if v.on and v.spec.kind then
            local ok,err=pcall(updateSkin,v,now)
            if not ok then report(v.spec.name,err) end
        end
    end
end
do
local colors={{.026,.041,.067},{.014,.105,.125},{.12,.071,.036},{.085,.044,.14}}
local history,watched,dimmed={}, {}, {}
local view,offset,dirty,expiry=nil,0,true,0
local friends,guild={},{}
local function short(name) return name and (name:match("^[^-]+") or name):lower() end
function UI.social()
    friends={};guild={}
    if GetNumFriends and GetFriendInfo then
        for i=1,GetNumFriends() do
            local name=GetFriendInfo(i)
            if name then friends[short(name)]=true end
        end
    end
    if GetNumGuildMembers and GetGuildRosterInfo then
        for i=1,(GetNumGuildMembers(true) or 0) do
            local name=GetGuildRosterInfo(i)
            if name then guild[short(name)]=true end
        end
    end
    dirty=true
end
local function authorColor(name,c)
    local key=short(name)
    local n=17
    for i=1,#key do n=(n*131+key:byte(i))%65521 end
    local tone=friends[key] and c.friendColor or guild[key] and c.guildColor
    if tone then
        local p=palette[tone]
        local function tint(v,div)
            local d=c.unique and ((math.floor(n/div)%23)-11)*2 or 0
            return clamp(math.floor(v*255)+d,48,255)
        end
        return ("|cff%02x%02x%02x"):format(tint(p[3],1),tint(p[4],23),tint(p[5],529))
    end
    if not c.unique then return "|cffededef" end
    local function channel(phase) return math.floor(195+59*math.sin(n*2.39996323+phase)) end
    return ("|cff%02x%02x%02x"):format(channel(0),channel(2.094),channel(4.189))
end
local function clean(t) return (t:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")) end
local tierPattern="[Tt][Oo][Rr][Mm][Ee][Nn][Tt]%s+([IVXLCDMivxlcdm%d]+)%f[^%w]"
local function abbreviate(s)
    return (s:gsub(tierPattern,function(tier) return "T"..tier:upper() end))
end
local function parts(msg,c)
    local items={}
    local function add(s)
        if s and s:find("%S") then items[#items+1]=s end
    end
    local a,b,name=msg:find("|Hplayer:([^:|]+)[^|]*|h.-|h")
    if not a then
        -- Some channel formatters emit a colored [Name]: without a player link.
        local lead,rest=msg:match("^([^:]-)(:.*)$")
        if lead then
            local prefix,n=clean(lead):match("^(.-)%[([%a\128-\255][%a\128-\255%-]*)%]%s*$")
            if n and not prefix:gsub("%[[^%]]+%]",""):find("%S") then
                msg=prefix.."|Hplayer:"..n.."|h["..n.."]|h"..rest
                a,b,name=msg:find("|Hplayer:([^:|]+)[^|]*|h.-|h")
            end
        end
    end
    local before=a and msg:sub(1,a-1) or msg
    local x,y=before:lower():find("|hchannel:[^|]*|h%[[^%]]-world[^%]]*%]|h")
    if not x then x,y=before:lower():find("|hchannel:[^|]*|h%[w%d+%]|h") end
    if not x then x,y=before:lower():find("%[%s*%d*%.?%s*world%s*%]") end
    if not x then
        local left,right=before:lower():find("%[w%d+%]")
        if left and not before:sub(1,left-1):find(":",1,true) then x,y=left,right end
    end
    if x then
        local prefix=clean(before:sub(1,x-1))
        add(c.shortTags and abbreviate(prefix) or prefix,false)
        local world=clean(before:sub(x,y))
        local channel=world:match(":%s*(%d+)|h") or world:match("%[%s*(%d+)") or world:match("%[[Ww](%d+)%]")
        if c.shortTags then world=world:gsub("%[[^%]]+%]","[W"..(channel or "").."]",1) end
        if channel and not world:find("|H",1,true) then
            world="|Hchannel:CHANNEL:"..channel.."|h"..world.."|h"
        end
        add(palette[c.worldColor][2]..world.."|r",true)
        before=before:sub(y+1)
    end
    if c.shortTags and a then before=abbreviate(clean(before)) end
    if not a and x then
        local prefix,rest=before:match("^([^:]-)(:.*)$")
        if prefix and c.shortTags then
            local tag,tail=clean(prefix):match("^%s*(%[[Tt][Oo][Rr][Mm][Ee][Nn][Tt]%s+[%dIVXLCDMivxlcdm]+%])%s*(%[.-%])%s*$")
            if tag then add(abbreviate(tag));before=tail..rest end
        end
        local l,r,n=before:find("^%s*%[([^%]]+)%]")
        if l then
            if n:match("^[%a\128-\255][%a\128-\255%-]*$") and before:sub(r+1):match("^%s*:") then
                add(authorColor(n,c).."|Hplayer:"..n.."|h["..n.."]|h|r",true)
            else add(authorColor(n,c).."["..n.."]|r",true) end
            before=before:sub(r+1)
        end
    end
    if a then
        add(clean(before),false)
        local player=clean(msg:sub(a,b))
        if c.shortTags then
            player=player:gsub("(|h)(.-)(|h)$",function(start,label,stop) return start..abbreviate(label)..stop end)
        end
        add(authorColor(name,c)..player.."|r",true)
        before=msg:sub(b+1):gsub("^|r","")
        if c.shortTags then
            local p=before:match("^%s*:?%s*|c%x%x%x%x%x%x%x%x%["..tierPattern.."%]")
                or before:match("^%s*%["..tierPattern.."%]")
            if p then before=before:gsub(tierPattern,"T"..p:upper(),1) end
        end
    end
    return items,before
end
local matchesTab
local function inTab(rec)
    return (view.cfg.all or not rec.id or rec.id==1) and matchesTab(rec.msg)
end
local function remember(id,msg,r,g,b)
    if type(msg)~="string" or not db or not db.hud then return end
    local c=db.hud.chat
    if not c.enabled or (id~=1 and not c.all) then return end
    -- Inline prestige textures can remain visible after their message fades.
    if msg:find("|T",1,true) then
        msg=msg:gsub("|T([^|]-)|t ?",function(texture)
            if texture:lower():find("projectebonhold\\assets\\ranks\\",1,true) then return "" end
        end)
    end
    local now=GetTime()
    local last=history[#history]
    if last and last.id~=id and last.msg==msg and now-last.time<.1 then return end
    history[#history+1]={msg=msg,r=r or 1,g=g or 1,b=b or 1,time=now,id=id}
    local evicted=#history>300 and table.remove(history,1)
    if not view or not view.cfg then dirty=true;return end
    if inTab(history[#history]) then
        if offset>0 then offset=math.min(offset+1,#history-1) end
        dirty=true
    elseif evicted and inTab(evicted) then dirty=true end
end
local function listen(f,id)
    if not f or watched[f] or not f.AddMessage then return end
    hooksecurefunc(f,"AddMessage",function(_,msg,r,g,b) remember(id,msg,r,g,b) end)
    watched[f]=true
    if id==1 and f.GetNumMessages and f.GetMessageInfo then
        local count=f:GetNumMessages()
        for i=math.max(1,count-99),count do remember(id,f:GetMessageInfo(i)) end
    end
end
local input
local function releaseInput()
    if not input then return end
    local s=input;input=nil
    local e=s.box
    if s.initialized and e.SetAttribute and s.sticky then e:SetAttribute("stickyType",s.sticky) end
    e:ClearAllPoints()
    if s.parent and e:GetParent()~=s.parent then e:SetParent(s.parent) end
    for _,p in ipairs(s.points) do e:SetPoint(unpack(p)) end
    e:SetFrameStrata(s.strata);e:SetFrameLevel(s.level)
    e:SetAlpha(s.alpha);e:SetFont(unpack(s.font));e:SetTextColor(unpack(s.color))
    for tex,alpha in pairs(s.textures) do tex:SetAlpha(alpha) end
end
local function positionInput(e)
    e:ClearAllPoints()
    -- The patched client parents the edit box to its scrolling chat frame.
    -- Anchors alone cannot escape that frame's inherited alpha or visibility.
    if e:GetParent()~=UIParent then e:SetParent(UIParent) end
    e:SetPoint("TOPLEFT",view.entry,"TOPLEFT",0,0)
    e:SetPoint("BOTTOMRIGHT",view.entry,"BOTTOMRIGHT",-view.routeWidth-6,0)
    e:SetFrameStrata("DIALOG");e:SetFrameLevel(view:GetFrameLevel()+12)
    e:SetAlpha(1);e:SetTextColor(1,1,1,1)
    panelFont(e,view.cfg,math.max(13,view.cfg.size),false)
end
local function attachInput()
    -- Keep WoW's edit handlers, cursor, IME, history, channel parsing and secure send path.
    local e=ChatFrame1.editBox or ChatFrame1EditBox or ChatFrameEditBox
    local active=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if active and active.chatFrame and active.chatFrame.isDocked and not active.chatFrame.isTemporary then e=active end
    if not e then error("No chat edit box available") end
    if input and input.box~=e then releaseInput() end
    if not input then
        local s={box=e,parent=e:GetParent(),points={},textures={},level=e:GetFrameLevel(),strata=e:GetFrameStrata(),
            sticky=e.GetAttribute and e:GetAttribute("stickyType"),
            alpha=e:GetAlpha(),font={e:GetFont()},color={e:GetTextColor()}}
        for i=1,e:GetNumPoints() do s.points[i]={e:GetPoint(i)} end
        if e.GetRegions then
            for _,r in ipairs({e:GetRegions()}) do
                if r:GetObjectType()=="Texture" then s.textures[r]=r:GetAlpha() end
            end
        end
        input=s
        for tex in pairs(s.textures) do tex:SetAlpha(0) end
    end
    positionInput(e)
end
local routes={SAY="Local",PARTY="Party",PARTY_LEADER="Party",RAID="Raid",RAID_LEADER="Raid",
    GUILD="Guild",OFFICER="Officer",YELL="Yell",BATTLEGROUND="BG",RAID_WARNING="Raid warn",
    INSTANCE_CHAT="Instance",EMOTE="Emote"}
local function chatAttr(box,key)
    if box.GetAttribute then return box:GetAttribute(key) end
    return box[key]
end
local function destination(box,active)
    local kind=active and chatAttr(box,"chatType") or "SAY"
    local target=kind=="CHANNEL" and chatAttr(box,"channelTarget") or
        kind=="WHISPER" and chatAttr(box,"tellTarget") or nil
    if view.routeKind==kind and view.routeTarget==target then return end
    view.routeKind=kind;view.routeTarget=target
    local name=routes[kind] or kind
    local color=mint
    if kind=="CHANNEL" then
        local id=tonumber(target)
        local title
        if target and GetChannelName then
            local ok,n,s=pcall(GetChannelName,id or target)
            if ok and tonumber(n) and tonumber(n)>0 then id=tonumber(n);title=s end
        end
        if not title and not tonumber(target) then title=target end
        if not title and id and id==view.worldID then title="World" end
        if title and title:lower()=="world" then title="World" end
        name=id and (title and id..". "..title or "Channel "..id) or title or "Channel"
        color=palette[view.cfg.worldColor][2]
    elseif kind=="WHISPER" then
        name=target and "To "..target or "Whisper";color=palette[4][2]
    elseif kind~="SAY" then color=gold end
    caption(view.route,color..name.."|r","Sending to "..name,"Click to choose where to send your message.")
end
local function inputState()
    local current=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if not input or (current and current~=input.box and current.chatFrame and current.chatFrame.isDocked and not current.chatFrame.isTemporary)
        or (not current and ChatFrame1.editBox and input.box~=ChatFrame1.editBox) then attachInput() end
    local box=input.box
    local active=box:IsShown() and (current==box or (not ChatEdit_GetActiveWindow and (not box.HasFocus or box:HasFocus())))
    if box:GetParent()~=UIParent then positionInput(box) end
    if active then
        local _,relative=box:GetPoint(1)
        if relative~=view.entry or not view.typing then positionInput(box) end
        if box:GetAlpha()<1 then box:SetAlpha(1) end
        if box.GetEffectiveAlpha and box:GetEffectiveAlpha()<.1 then error("Chat input visibility blocked") end
        local r,g,b,a=box:GetTextColor()
        if (a and a<.99) or math.min(r,g,b)<.85 then box:SetTextColor(1,1,1,1) end
    end
    if not active and (view.typing or not input.initialized) and box.SetAttribute and not UI.saved then
        -- Only reset an idle composer. Native replies and slash commands keep their destination.
        box:SetAttribute("stickyType","SAY")
        box:SetAttribute("chatType","SAY")
        input.initialized=true
    end
    destination(box,active)
    if view.typing~=active then
        dirty=true
        view.entry:SetFrameStrata("DIALOG")
        view.entry:SetFrameLevel(view:GetFrameLevel()+(active and 1 or 14))
    end
    if view.typing==active and view.entryAccent==view.cfg.accent then return end
    view.entryAccent=view.cfg.accent
    view.typing=active
    show(view.prompt,not active)
    view.entry.bg:SetTexture(.025,.045,.072,active and .98 or .78)
    local accent=palette[view.cfg.accent]
    view.entry.rule:SetTexture(accent[3],accent[4],accent[5],active and 1 or .4)
end
local function reveal()
    for f,state in pairs(dimmed) do
        f:SetAlpha(state.alpha)
        if state.mouse~=nil then f:EnableMouse(state.mouse) end
        if state.restoreShown then f:Show() end
        dimmed[f]=nil
    end
end
local function dim(f)
    if not f or not f.GetAlpha then return end
    if not dimmed[f] then
        local s={alpha=f:GetAlpha()}
        if f.IsMouseEnabled then s.mouse=f:IsMouseEnabled() and true or false;f:EnableMouse(false) end
        dimmed[f]=s
    end
    if f:GetAlpha()~=0 then f:SetAlpha(0) end
    -- The old client can draw inline icons even at zero frame alpha.
    -- Only hide the message frame after the edit box is independent.
    if f==ChatFrame1 and f:IsShown() then
        dimmed[f].restoreShown=true;f:Hide()
    end
end
local hover
local function endItem(owner)
    if not hover or (owner and hover.owner~=owner) then return end
    hover=nil
    if GameTooltip.IsOwned and GameTooltip:IsOwned(owner or UIParent) then GameTooltip:Hide() end
end
local function scrollChat(_,d)
    if hover then endItem(hover.owner) end
    offset=clamp(offset+d*2,0,300)
    view.browseUntil=GetTime()+30;dirty=true
end
local function refreshItem()
    local h=hover
    if not h then return end
    local id=h.id:match("^item:(%d+)")
    local info=GetItemInfo and {GetItemInfo(h.id)} or {}
    if not info[1] and id and GetItemInfo then info={GetItemInfo(tonumber(id))} end
    local tip=GameTooltip
    tip:SetOwner(h.owner,"ANCHOR_CURSOR")
    if tip.ClearLines then tip:ClearLines() end
    local function loadLink(value)
        if not value or not pcall(tip.SetHyperlink,tip,value) then return false end
        return not tip.NumLines or tip:NumLines()>0
    end
    local ok=loadLink(h.raw) or loadLink(h.id)
    if not ok and id then ok=loadLink("item:"..id) end
    if not ok and tip.SetText then
        tip:SetText(info[1] or h.name or "Item")
        tip:AddLine("Waiting for item details",.7,.85,1)
    end
    tip:Show()
    if h.owner.icon and info[10] then h.owner.icon:SetTexture(info[10]) end
    h.due=GetTime()+.25
    h.ready=ok and (info[1] or not GetItemInfo)
end
local function hoverItem(owner,id,raw,name)
    if not id or not id:match("^item:") then return end
    hover={owner=owner,id=id,raw=raw,name=name,untilTime=GetTime()+5}
    refreshItem()
end
local function beginMessage(channel,kind,recipient,draft)
    if UI.saved or UI.unlocked or not input then return end
    local e=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    local opening=not e or not e:IsShown()
    if opening then
        if ChatFrame_OpenChat then ChatFrame_OpenChat("",ChatFrame1) end
        e=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() or input.box
    end
    -- Focus handlers can restore the sticky Say route. Select the destination last.
    e:Show();e:SetFocus()
    if (channel or kind or opening) and e.SetAttribute then
        if channel then e:SetAttribute("channelTarget",tonumber(channel)) end
        if recipient then e:SetAttribute("tellTarget",recipient) end
        e:SetAttribute("chatType",channel and "CHANNEL" or kind or "SAY")
        if ChatEdit_UpdateHeader then ChatEdit_UpdateHeader(e) end
    end
    if draft and draft~="" and e:GetText()=="" then e:SetText(draft) end
    inputState()
end
local function routeMenu()
    if UI.saved or UI.unlocked or not input then return end
    if not EasyMenu then say("The game channel menu is unavailable.");return end
    if not view.dropdown then
        view.dropdown=CreateFrame("Frame","EchoLedgerChatChannels",UIParent,"UIDropDownMenuTemplate")
    end
    local draft=view.menuDraft or (view.typing and input.box:GetText())
    view.menuDraft=nil
    local items={{text="Send to",isTitle=true,notCheckable=true}}
    local function option(title,kind,id,recipient)
        local checked=view.routeKind==kind and (not id or tonumber(view.routeTarget)==id)
            and (not recipient or view.routeTarget==recipient)
        items[#items+1]={text=title,checked=checked,func=function()
            if CloseDropDownMenus then CloseDropDownMenus() end
            beginMessage(id,kind,recipient,draft)
        end}
    end
    option("Local (Say)","SAY");option("Yell","YELL");option("Emote","EMOTE")
    local raid=GetNumRaidMembers and GetNumRaidMembers()>0
    if raid or GetNumPartyMembers and GetNumPartyMembers()>0 then option("Party","PARTY") end
    if raid then
        option("Raid","RAID")
        if IsRaidLeader and IsRaidLeader() or IsRaidOfficer and IsRaidOfficer() then
            option("Raid warning","RAID_WARNING")
        end
    end
    if IsInGuild and IsInGuild() then
        option("Guild","GUILD")
        if IsGuildLeader and IsGuildLeader() or CanEditOfficerNote and CanEditOfficerNote() then
            option("Officer","OFFICER")
        end
    end
    if IsInInstance and select(2,IsInInstance())=="pvp" then option("Battleground","BATTLEGROUND") end
    local seen={}
    local function whisper(name)
        if name and name~="" and not seen[name] and name~=UnitName("player") then
            seen[name]=true;option("Whisper "..name,"WHISPER",nil,name)
        end
    end
    if UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") then whisper(UnitName("target")) end
    if view.routeKind=="WHISPER" then whisper(view.routeTarget) end
    if ChatEdit_GetLastTellTarget then whisper(ChatEdit_GetLastTellTarget()) end
    local channels={}
    if GetChannelList then
        local list={GetChannelList()}
        local i=1
        while i<=#list do
            local id,name=tonumber(list[i]),list[i+1]
            if id and id>0 and type(name)=="string" and name~="" then channels[id]=name end
            i=i+2
            if type(list[i])=="boolean" or list[i]==nil or type(list[i+1])=="number" then i=i+1 end
        end
    end
    if GetChannelName then
        for slot=1,(MAX_WOW_CHAT_CHANNELS or 10) do
            local id,name=GetChannelName(slot)
            if tonumber(id) and tonumber(id)>0 and name and name~="" then channels[tonumber(id)]=name end
        end
    end
    local ids={}
    for id in pairs(channels) do ids[#ids+1]=id end
    table.sort(ids)
    if #ids>0 then items[#items+1]={text="Joined channels",isTitle=true,notCheckable=true} end
    for _,id in ipairs(ids) do option(id..". "..channels[id],"CHANNEL",id) end
    if CloseDropDownMenus then CloseDropDownMenus() end
    EasyMenu(items,view.dropdown,"cursor",0,0,"MENU")
end
local function segment(parent)
    local t=CreateFrame("ScrollingMessageFrame",nil,parent)
    t:SetFading(false);t:SetMaxLines(60);t:SetJustifyH("LEFT")
    if t.SetJustifyV then t:SetJustifyV("TOP") end
    if t.SetHyperlinksEnabled then t:SetHyperlinksEnabled(true) end
    -- 3.3.5 registers link scripts even on clients without the enable setter.
    t:SetScript("OnHyperlinkClick",function(self,link,label,button)
        local channel=link and link:lower():match("^channel:channel:(%d+)$")
        if channel and button~="RightButton" and not (IsModifiedClick and IsModifiedClick("CHATLINK")) then
            local tag=(label or ""):lower()
            if tag:find("world",1,true) or tag:find("[w"..channel.."]",1,true) then
                view.worldID=tonumber(channel)
            end
            beginMessage(channel);return
        end
        if link and link:match("^player:") and not (IsModifiedClick and IsModifiedClick("CHATLINK")) then
            local name,lineID=link:match("^player:([^:|]+):?(%d*)")
            if name then UI.playerMenu(name,lineID~="" and lineID or nil);return end
        end
        if link and link:match("^item:") and IsModifiedClick and IsModifiedClick("CHATLINK")
            and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then
            local item=label and label:match("(|c%x%x%x%x%x%x%x%x|Hitem:.-|h.-|h|r)") or
                label and label:match("(|Hitem:.-|h.-|h)")
            if not item and GetItemInfo then item=select(2,GetItemInfo(link)) end
            if item and ChatEdit_InsertLink(item) then return end
        end
        if ChatFrame_OnHyperlinkShow then ChatFrame_OnHyperlinkShow(ChatFrame1,link,label,button)
        elseif SetItemRef then SetItemRef(link,label,button,ChatFrame1) end
    end)
    pcall(t.SetScript,t,"OnHyperlinkEnter",hoverItem)
    local function leave(self) endItem(self) end
    pcall(t.SetScript,t,"OnHyperlinkLeave",leave)
    t:SetScript("OnHide",leave)
    t:EnableMouseWheel(true);t:SetScript("OnMouseWheel",scrollChat)
    return t
end
local function itemLinks(rec)
    if rec.links then return rec.links end
    local links={}
    for id,label in rec.msg:gmatch("|H(item:[^|]+)|h(.-)|h") do
        links[#links+1]={id=id,name=clean(label),raw="|H"..id.."|h"..label.."|h"}
    end
    rec.links=links
    return links
end
local function itemChip(f)
    local b=button(f,0,0,100,function(self)
        local link=self.link
        if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink and ChatEdit_InsertLink(link.raw) then return end
        if SetItemRef then SetItemRef(link.id,link.raw,"LeftButton",ChatFrame1)
        elseif ChatFrame_OnHyperlinkShow then ChatFrame_OnHyperlinkShow(ChatFrame1,link.id,link.raw,"LeftButton") end
    end)
    fill(b,.055,.11,.17,.98)
    b.icon=rect(b,2,2,18,18,1,1,1);b.icon:SetDrawLayer("ARTWORK")
    b.label:ClearAllPoints();b.label:SetPoint("LEFT",24,0);b.label:SetJustifyH("LEFT")
    if b.label.SetWordWrap then b.label:SetWordWrap(false) end
    b:SetScript("OnEnter",function(self)
        hoverItem(self,self.link.id,self.link.raw,self.link.name)
    end)
    b:SetScript("OnLeave",endItem);b:SetScript("OnHide",endItem)
    b:SetFrameLevel(f:GetFrameLevel()+6)
    b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",scrollChat)
    return b
end
local function displayMessage(rec,c)
    local prefix,body=parts(rec.msg,c)
    local lead=""
    for _,v in ipairs(prefix) do
        if lead~="" and not lead:match("%s$") then lead=lead.." " end
        lead=lead..v
    end
    return lead..body
end
local function placeLink(f,line,b,c,full,start,label,width,height)
    local probe=f.senderMeasure or f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    f.senderMeasure=probe;probe:Hide();panelFont(probe,c,c.size,false)
    local prefix=clean(full:sub(1,start-1)):gsub("|H[^|]*|h(.-)|h","%1")
    probe:SetText(".");local dot=probe:GetStringWidth()
    probe:SetText(prefix..".");local left=math.max(0,probe:GetStringWidth()-dot)
    probe:SetText(clean(label));local span=probe:GetStringWidth()
    b:ClearAllPoints();b:SetPoint("TOPLEFT",line,"TOPLEFT",left,0)
    b:SetSize(math.max(1,math.min(span,width-left)),math.min(height,c.size+3))
    b:EnableMouse(true);show(b,left<width and span>0)
end
local function channelHit(f,line,c,full,width,height)
    local b=line.channel
    if b then b:Hide() end
    local start,_,number,label=full:find("|Hchannel:[Cc][Hh][Aa][Nn][Nn][Ee][Ll]:(%d+)[^|]*|h(.-)|h")
    local sender=full:find("|Hplayer:",1,true)
    if not start or (sender and start>sender) or not tonumber(number) or tonumber(number)<1 then return end
    if not b then
        b=CreateFrame("Button",nil,line);line.channel=b
        b:SetFrameLevel(f:GetFrameLevel()+8);b:RegisterForClicks("LeftButtonUp")
        UI.highlight(b);b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",scrollChat)
        b:SetScript("OnEnter",function(self) UI.hover(self,true) end)
        b:SetScript("OnLeave",function(self) UI.hover(self,false) end)
        b:SetScript("OnMouseDown",function(self)
            self.pressed=self.id
            self.draft=input and view.typing and input.box:GetText() or nil
        end)
        b:SetScript("OnClick",function(self)
            local target,draft=self.pressed or self.id,self.draft
            self.pressed=nil;self.draft=nil
            if target~=self.id then return end
            if self.world then view.worldID=target end
            beginMessage(target,nil,nil,draft)
        end)
    end
    b.id=tonumber(number)
    b.world=label:lower():find("world",1,true) or label:lower():find("[w"..number.."]",1,true)
    placeLink(f,line,b,c,full,start,label,width,height)
end
local function drawRow(f,index,rec,bottom,c)
    local row=f.rows[index]
    if not row then row={};f.rows[index]=row end
    local full=displayMessage(rec,c)
    local width=c.width-20
    local m=f.measure
    m:SetWidth(width-2);m:SetText(full)
    local height=math.max(c.size+2,math.ceil(m:GetStringHeight())+2)
    local links=itemLinks(rec)
    local strip=#links>0 and 24 or 0
    local top=c.tabs and 29 or 6
    if bottom+height+strip>c.height-top and index>1 then return end
    if strip>0 then
        local pitch=math.min(235,math.floor(width/#links))
        for i,link in ipairs(links) do
            local chip=row[i+1] or itemChip(f);row[i+1]=chip
            chip.link=link;chip:ClearAllPoints();chip:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10+(i-1)*pitch,bottom)
            chip:SetWidth(pitch-3);chip.label:SetWidth(math.max(1,pitch-29))
            local info=GetItemInfo and {GetItemInfo(link.id)} or {}
            local raw,icon=info[2],info[10]
            local itemID=tonumber(link.id:match("^item:(%d+)"))
            chip.icon:SetTexture(icon or (itemID and GetItemIcon and GetItemIcon(itemID)) or "Interface\\Icons\\INV_Misc_Bag_08")
            chip.label:SetText((raw and raw:match("^|c%x%x%x%x%x%x%x%x") or mint)..link.name.."|r")
            chip:EnableMouse(true);chip:Show()
        end
        bottom=bottom+strip
    end
    height=math.min(height,c.height-39-top-strip)
    local line=row[1]
    if not line then
        line=segment(f);row[1]=line
        if line.SetInsertMode then line:SetInsertMode("TOP") end
    end
    line:Clear();line:ClearAllPoints()
    line:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10,bottom)
    line:SetSize(width,height)
    panelFont(line,c,c.size,false)
    if line.SetShadowOffset then line:SetShadowOffset(c.shadow and 1 or 0,c.shadow and -1 or 0) end
    if line.SetShadowColor then line:SetShadowColor(0,0,0,c.shadow and .8 or 0) end
    line:AddMessage(full,rec.r,rec.g,rec.b)
    -- Some clients paint player hyperlinks but never dispatch OnHyperlinkClick.
    if line.sender then line.sender:Hide() end
    local start,_,link,name,label=full:find("|H(player:([^:|]+)[^|]*)|h(.-)|h")
    if start then
        local b=line.sender
        if not b then
            b=CreateFrame("Button",nil,line);line.sender=b
            b:SetFrameLevel(f:GetFrameLevel()+7);b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            UI.highlight(b)
            b:SetScript("OnEnter",function(self) UI.hover(self,true) end)
            b:SetScript("OnLeave",function(self) UI.hover(self,false) end)
            b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",scrollChat)
            b:SetScript("OnClick",function(self,mouse)
                if self.down and self.down~=self.link then self.down=nil;return end
                self.down=nil
                if IsModifiedClick and IsModifiedClick("CHATLINK") then
                    if ChatFrame_OnHyperlinkShow then ChatFrame_OnHyperlinkShow(ChatFrame1,self.link,self.label,mouse)
                    elseif SetItemRef then SetItemRef(self.link,self.label,mouse,ChatFrame1) end
                else UI.playerMenu(self.author,self.link:match("^player:[^:]+:(%d+)")) end
            end)
            b:SetScript("OnMouseDown",function(self) self.down=self.link end)
        end
        b.link=link;b.author=name;b.label=label
        placeLink(f,line,b,c,full,start,label,width,height)
    end
    channelHit(f,line,c,full,width,height)
    line:EnableMouse(strip>0 or not (UI.saved or UI.unlocked));line:Show()
    return bottom+height+c.spacing
end
matchesTab=function(msg)
    if not view.cfg.tabs or not view.filter or view.filter==1 then return true end
    if view.filter==2 then
        local lower=msg:lower()
        return lower:find("%[%s*%d*%.?%s*world%s*%]") or lower:find("%[w%d+%]")
    end
    local name=msg:match("|Hplayer:([^:|]+)")
    if not name then return false end
    if view.filter==3 then return friends[short(name)] end
    return guild[short(name)]
end
local function renderChat(now)
    local c=view.cfg
    if hover and (now>hover.untilTime+25 or (hover.owner.IsMouseOver and not hover.owner:IsMouseOver())) then endItem(hover.owner) end
    if hover then
        if not hover.ready and now>=hover.due and now<hover.untilTime then refreshItem() end
        return
    end
    if not dirty and now<expiry then return end
    dirty=false;expiry=now+3600
    for i,b in ipairs(view.filters) do
        local selected=i==view.filter
        caption(b,(selected and palette[c.accent][2] or muted)..b.title,b.tip,b.hint)
        show(b.mark,selected)
    end
    for _,row in ipairs(view.rows) do for _,part in pairs(row) do part:Hide() end end
    local bottom,index=39,1
    local list=history
    if UI.sample or c.ghost then
        list={{msg="|Hchannel:CHANNEL:6|h[6. World]|h |Hplayer:Kora|h[Kora]|h: Ready for another run?",time=now,r=.9,g=.9,b=.95},
            {msg="[Torment X] |Hplayer:Talun|h[Talun]|h: On my way.",time=now,r=.8,g=.9,b=1}}
    end
    -- Only scrollback needs the total match count and oldest-page measurements.
    local filtered
    if offset>0 then
        filtered={}
        for i=#list,1,-1 do
            if inTab(list[i]) then filtered[#filtered+1]=list[i] end
        end
        local page,used=0,0
        local space=c.height-39-(c.tabs and 29 or 6)
        for i=#filtered,1,-1 do
            view.measure:SetWidth(c.width-22);view.measure:SetText(displayMessage(filtered[i],c))
            local need=math.max(c.size+2,math.ceil(view.measure:GetStringHeight())+2)
            if #itemLinks(filtered[i])>0 then need=need+24 end
            if page>0 and used+need>space then break end
            used=used+need+c.spacing;page=page+1
        end
        offset=clamp(offset,0,math.max(0,#filtered-page))
    end
    local browsing=offset>0 or now<(view.browseUntil or 0) or UI.sample or view.typing
    if browsing and offset==0 and now<(view.browseUntil or 0) then expiry=view.browseUntil end
    for i=1+offset,#(filtered or list) do
        local rec=filtered and filtered[i] or list[#list-i+1]
        if filtered or inTab(rec) then
            if c.fade and not browsing then
                if now>=rec.time+c.seconds then break end
                expiry=math.min(expiry,rec.time+c.seconds)
            end
            bottom=drawRow(view,index,rec,bottom,c)
            index=index+1
            if not bottom or bottom>=c.height-10 then break end
        end
    end
    if index==1 and browsing then
        drawRow(view,1,{msg=muted.."No messages in this tab.",r=1,g=1,b=1},39,c)
    end
end
function UI.chatLayout(c)
    if hover then endItem(hover.owner) end
    if UI.peek and not c.enabled then
        c=setmetatable({enabled=true,hideOld=false,ghost=true},{__index=c,__newindex=c})
    end
    if not c.enabled then
        offset=0;releaseInput();reveal()
        if view then view:Hide() end
        return
    end
    if not ChatFrame1 or not ChatFrame1.AddMessage then return end
    listen(ChatFrame1,1)
    if c.all then for i=3,(NUM_CHAT_WINDOWS or 10) do listen(_G["ChatFrame"..i],i) end end
    if not view then
        view=base("chat");UI.widgets.chat=nil
        view.rows={};view.measure=view:CreateFontString(nil,"OVERLAY","GameFontNormal")
        view.measure:Hide();if view.measure.SetWordWrap then view.measure:SetWordWrap(true) end
        view:EnableMouseWheel(true);view:SetScript("OnMouseWheel",scrollChat)
        view.filters={};view.filter=1
        view.head=CreateFrame("Frame",nil,view)
        view.head:SetPoint("TOPLEFT");view.head:SetPoint("TOPRIGHT");view.head:SetHeight(24)
        fill(view.head,.045,.072,.10,.95)
        for i,label in ipairs({"All","World","Friends","Guild"}) do
            local b=button(view.head,0,1,62,function()
                if hover then endItem(hover.owner) end
                view.filter=i;offset=0;view.browseUntil=GetTime()+30;dirty=true
            end)
            b.title=label;b.mark=rect(b,0,21,62,2,.3,.85,.77)
            caption(b,label,i==1 and "All messages" or i==2 and "World channel" or "Messages from "..label)
            view.filters[i]=b
        end
        view.entry=CreateFrame("Button",nil,view)
        local e=view.entry
        e:SetPoint("BOTTOMLEFT",view,"BOTTOMLEFT",0,0);e:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",0,0);e:SetHeight(32)
        e.bg=fill(e,.025,.045,.072,.85)
        e.rule=e:CreateTexture(nil,"ARTWORK");e.rule:SetPoint("TOPLEFT");e.rule:SetPoint("TOPRIGHT");e.rule:SetHeight(1)
        view.prompt=text(e,12,7,210)
        view.prompt:SetText(muted.."Click or press Enter to chat")
        view.route=button(e,4,5,96,routeMenu,true)
        view.route.keepColor=true
        view.route:SetScript("OnMouseDown",function()
            view.menuDraft=input and view.typing and input.box:GetText() or nil
        end)
        fill(view.route,.069,.136,.19,.98)
        caption(view.route,mint.."Local|r","Local Say","Choose a chat channel.")
        view.route.arrow=text(view.route,0,0,14,"CENTER")
        view.route.arrow:ClearAllPoints();view.route.arrow:SetPoint("RIGHT",-3,0)
        view.route.arrow:SetText(muted.."v")
        e:SetScript("OnClick",function() beginMessage() end)
    end
    view:SetSize(c.width,c.height);decorate(view,c)
    view.routeWidth=math.min(132,math.floor(c.width*.34))
    view.route:SetWidth(view.routeWidth);view.route.label:SetWidth(view.routeWidth-18)
    view.entryAccent=nil;view.routeKind=nil
    local free=c.width-view.routeWidth-22
    view.prompt:SetWidth(free)
    view.prompt:SetText(muted..(free<225 and "Click to chat" or "Click or press Enter to chat"))
    view.route:EnableMouse(not UI.saved and not UI.unlocked)
    view.entry:EnableMouse(not UI.saved and not UI.unlocked)
    if c.ghost then releaseInput() else attachInput();inputState() end
    show(view.head,c.tabs)
    local tint=palette[c.accent]
    for i,b in ipairs(view.filters) do
        local width=math.floor(c.width/4)
        b:ClearAllPoints();b:SetPoint("TOPLEFT",(i-1)*width,-1)
        b:SetWidth(width);b.label:SetWidth(width)
        b.mark:SetWidth(width);b.mark:SetTexture(tint[3],tint[4],tint[5],.95)
    end
    local bg=colors[c.theme]
    view.bg:SetTexture(bg[1],bg[2],bg[3],c.alpha/100)
    local color=palette[c.accent]
    for _,edge in ipairs(view.trim) do edge:SetTexture(color[3],color[4],color[5],.65) end
    panelFont(view.measure,c,c.size,false)
    view:Show();dirty=true
    renderChat(GetTime())
    if not c.hideOld then reveal() end
end
function UI.chatTick()
    if not view or not view.cfg.enabled or not view:IsShown() then return end
    local c=view.cfg
    if not c.ghost then inputState() end;renderChat(GetTime())
    if c.hideOld and input and input.box:GetParent()==UIParent then
        dim(ChatFrame1);dim(ChatFrame1Tab);dim(ChatFrame1ButtonFrame);dim(ChatFrame1Background)
        dim(ChatFrameMenuButton)
        for i=2,(NUM_CHAT_WINDOWS or 10) do
            local f=_G["ChatFrame"..i]
            if f and f.isDocked then dim(_G["ChatFrame"..i.."Tab"]) end
        end
        dim(ChatFrame1UpButton);dim(ChatFrame1DownButton);dim(ChatFrame1BottomButton)
        dim(ChatFrame1 and ChatFrame1._dragonUIBgFrame)
    end
end
function UI.chatFailed(err)
    reveal();pcall(releaseInput)
    if view then view:Hide() end
    report("Chat",err)
end
end
local function buildRow(key,f,c)
    f.cfg=c
    actionLayout(key)
    decorate(f,c)
    f.bg:SetTexture(.025,.038,.06,UI.minimal(c) and 0 or c.shade/100)
    local a=palette[c.accent-1] or palette[db.hud.accent]
    for _,edge in ipairs(f.trim) do
        edge:SetTexture(a[3],a[4],a[5],.64)
        show(edge,c.stroke and not UI.minimal(c))
    end
    if not c.hidden then
        f:Show()
        actionUpdate(f,GetTime())
        if f.IsShown and not f:IsShown() then error("row hidden") end
        local p=secure[key]
        if not (locked() or UI.saved or UI.unlocked) and (not p or not p.committed or (p.IsShown and not p:IsShown())) then
            error("click layer unavailable")
        end
    end
end
local function applyBars()
    local previews=arrangeBars()
    if not (UI.saved or UI.unlocked) and not locked() and ClearOverrideBindings then
        for key,panel in pairs(secure) do
            if key:match("^totem") or panel.bound then ClearOverrideBindings(panel);panel.bound=nil end
        end
    end
    UI.barFallback={}
    for i=1,6 do
        local key="bar"..i
        local f,c=UI.widgets[key],previews[i] or UI.previewCfg(cfg(key))
        local ok,err=pcall(buildRow,key,f,c)
        if not ok then
            UI.barFallback[i]=true
            report(barNames[i].." bar",err)
        end
    end
    if not locked() and not (UI.saved or UI.unlocked) then
        for i=1,6 do
            local key="bar"..i
            if UI.barFallback[i] then
                local f,p=UI.widgets[key],secure[key]
                f:Hide()
                if p then
                    p:Hide();p.committed=false
                    if p.bound and ClearOverrideBindings then ClearOverrideBindings(p);p.bound=nil end
                end
            end
        end
    end
end
do
local shortcuts={
    {"CharacterMicroButton","Character","INV_Chest_Chain_05"},
    {"SpellbookMicroButton","Spellbook","INV_Misc_Book_09"},
    {"TalentMicroButton","Talents","Ability_Marksmanship"},
    {"AchievementMicroButton","Achievements","Achievement_General"},
    {"QuestLogMicroButton","Quests","INV_Misc_Note_06"},
    {"SocialsMicroButton","Social","INV_Misc_GroupLooking"},
    {"EchoJournalMicroButton","Echo journal","Spell_Arcane_Arcane01"},
    {"LFDMicroButton","Group finder","INV_Misc_Eye_01"},
    {"ToolbeltMicroButton","Toolbelt","INV_Misc_Wrench_01"},
    {"MainMenuMicroButton","Game menu","INV_Gizmo_02"},
    {"HelpMicroButton","Help","INV_Misc_QuestionMark"},
    {"MainMenuBarBackpackButton","Inventory","INV_Misc_Bag_08"},
    {"EchoLedgerGroupShortcut","Party & Raid","INV_BannerPVP_01"}
}
UI.shortcuts=shortcuts
for i,s in ipairs(shortcuts) do table.insert(UI.lookTargets,{"menu"..i,s[2],"Menu"}) end
-- Each override inherits the remaining menu settings, even after a preset change.
function UI.tileOptions(c,i)
    return setmetatable({},{
        __index=function(_,k)
            local opt=c.items[i]
            if opt and opt[k]~=nil then return opt[k] end
            return c[k]
        end,
        __newindex=function(_,k,v)
            c.items[i]=c.items[i] or {};c.items[i][k]=v
        end
    })
end
local tiles={}
local captions={"Character","Spells","Talents","Feats","Quests","Social","Echoes","Dungeons","Tools","Menu","Help","Bags","Party"}
local function characterWindow()
    if ToggleCharacter then ToggleCharacter("PaperDollFrame")
    elseif CharacterFrame then
        if CharacterFrame:IsShown() then HideUIPanel(CharacterFrame) else ShowUIPanel(CharacterFrame) end
    end
end
local function well(f)
    local bg=fill(f,.018,.028,.046,.99)
    local icon=f:CreateTexture(nil,"ARTWORK")
    icon:SetPoint("TOPLEFT",3,-3);icon:SetPoint("BOTTOMRIGHT",-3,3)
    if icon.SetTexCoord then icon:SetTexCoord(.07,.93,.07,.93) end
    local stripe=f:CreateTexture(nil,"OVERLAY")
    stripe:SetPoint("BOTTOMLEFT",2,1);stripe:SetPoint("BOTTOMRIGHT",-2,1);stripe:SetHeight(2)
    return icon,stripe,bg
end
local function newTile(i,s)
    local f=frame("EchoLedgerMenuTile"..i)
    f:SetFrameStrata("MEDIUM");f:RegisterForDrag("LeftButton")
    f.icon,f.edge,f.back=well(f)
    f.bg=f.back;f.menuIndex=i
    f.hoverFill=fill(f,.25,.58,.9,.18);f.hoverFill:SetDrawLayer("BORDER")
    UI.highlight(f,f.edge,f.hoverFill)
    f.title=text(f,0,0,66,"CENTER")
    f.title:ClearAllPoints();f.title:SetPoint("BOTTOM",0,2)
    if f.title.SetWordWrap then f.title:SetWordWrap(false) end
    UI.fonts[f.title]=nil;f.title:SetText(captions[i])
    f.icon:SetTexture("Interface\\Icons\\"..s[3])
    f:SetScript("OnDragStart",function() UI.startMove(f) end)
    f:SetScript("OnDragStop",function() UI.finishMove(f) end)
    UI.bindSelect(f,"menu",function(_,key)
        if key=="RightButton" and (UI.unlocked or UI.saved) and not locked() then
            UI.remember();UI.setDock(f);db.hud.shortcuts.offsets[i]=nil;UI.updateExtras(true);UI.sync()
        end
    end)
    local direct=i==1 and characterWindow or i==10 and UI.gameWindow or i==3 and UI.talentWindow
        or i==8 and function(_,mouse) UI.dungeonClick(mouse) end
        or i==12 and function() UI.toggleBags() end
        or i==13 and function() UI.toggleGroup() end
    local b=CreateFrame("Button",nil,UIParent,not direct and "SecureActionButtonTemplate" or nil)
    if direct then b:SetScript("OnClick",direct) end
    b:SetFrameStrata("MEDIUM");b:SetFrameLevel(f:GetFrameLevel()+3)
    b:SetClampedToScreen(true);b:RegisterForClicks("AnyUp")
    if not direct then b:SetAttribute("type","click") end
    local function menuHelp(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(s[2])
        if i==8 then GameTooltip:AddLine("Left-click for the game finder. Right-click for the Ledger browser and Solo.",.7,.85,1) end
        if UI.saved or UI.unlocked then GameTooltip:AddLine("Drag to move. Right-click to dock.",.7,.85,1) end
        GameTooltip:Show()
    end
    local function hover(self) UI.hover(f,true);UI.helpEnter(self,menuHelp) end
    local function leave(self) UI.hover(f,false);UI.clearHelp(self) end
    b:SetScript("OnHide",function() UI.hover(f,false,true);UI.clearHelp(b) end)
    b:SetScript("OnEnter",hover);b:SetScript("OnLeave",leave)
    f:SetScript("OnEnter",hover);f:SetScript("OnLeave",leave)
    if i==12 then
        f.count=text(f,1,1,32,"RIGHT")
        f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-2,0)
    end
    f.hit=b;f.direct=direct
    f.afterMove=function()
        db.hud.shortcuts.offsets[i]={x=f.cfg.x,y=f.cfg.y}
        if UI.unlocked then b.cfg=f.cfg;place(b) end
    end
    tiles[i]=f
    return f
end
local function capacity()
    local free,total=0,0
    for bag=0,4 do
        if GetContainerNumFreeSlots then free=free+(GetContainerNumFreeSlots(bag) or 0) end
        if GetContainerNumSlots then total=total+(GetContainerNumSlots(bag) or 0) end
    end
    return free,total
end
-- Group only immediately neighboring manual tiles. Work on temporary
-- geometry so switching alignment off restores the original free positions.
local function alignMenu(layout,c,sw,sh,gap)
    if not c.align or db.hud.edgeSnap<=0 then return end
    local tolerance=math.min(10,db.hud.edgeSnap)
    local list={}
    for i,box in pairs(layout) do
        local pin=c.offsets[i]
        if pin and not pin.free and not c.muted[i] then
            box.pw=box.w*box.opt.scale;box.ph=box.h*box.opt.scale
            box.cx=box.x*sw;box.bottom=box.y*sh+box.ph
            list[#list+1]=box
        end
    end
    table.sort(list,function(a,b) return a.cx<b.cx end)
    for i,first in ipairs(list) do
        if not first.aligned then
            local row={first}
            local last=first
            local width=first.pw
            local bottom=first.bottom
            local height=first.ph
            for j=i+1,#list do
                local box=list[j]
                local dx=box.cx-last.cx-(box.pw+last.pw)/2
                if not box.aligned and math.abs(box.bottom-first.bottom)<=tolerance
                    and dx<=gap+tolerance and dx>=-math.max(tolerance,math.min(box.pw,last.pw)*.4) then
                    row[#row+1]=box;last=box
                    width=width+gap+box.pw;bottom=bottom+box.bottom;height=math.max(height,box.ph)
                end
            end
            if #row>1 and width<=sw then
                local edge=clamp(first.cx-first.pw/2,0,sw-width)
                bottom=clamp(math.floor(bottom/#row+.5),height,sh)
                for _,box in ipairs(row) do
                    box.aligned=true
                    box.x=(edge+box.pw/2)/sw;box.y=(bottom-box.ph)/sh
                    edge=edge+box.pw+gap
                end
            end
        end
    end
end
local function menu(force)
    local c=db.hud.shortcuts
    local on=c.enabled and replacing("Bags and menu") and CharacterMicroButton and MainMenuBarBackpackButton and true or false
    if not force and on==UI.menuActive then return end
    local targets={}
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local rows,layout={},{}
    local gap=c.gap*c.scale
    for i,s in ipairs(shortcuts) do
        if (UI.peek or (on and not c.muted[i])) and (_G[s[1]] or i==8 or i==10 or i==3 or i==13) then
            local opt=UI.tileOptions(c,i)
            local w=opt.style==2 and opt.size or math.max(opt.width,opt.style==1 and opt.size or 1)
            local h=opt.style==1 and opt.size+opt.labelSize+7 or opt.style==3 and math.max(opt.textHeight,opt.labelSize+6) or opt.size
            local pin=c.offsets[i]
            local box={opt=opt,w=w,h=h};layout[i]=box
            if pin then box.x=pin.x;box.y=pin.y
            else
                local row=rows[#rows]
                if not row or #row>=c.columns or row.w+gap+w*opt.scale>sw*.34 then
                    row={w=0,h=0};rows[#rows+1]=row
                end
                row[#row+1]=box
                row.w=row.w+(#row>1 and gap or 0)+w*opt.scale
                row.h=math.max(row.h,h*opt.scale)
            end
        end
    end
    local bottom=9
    for _,row in ipairs(rows) do
        local x=sw-9-row.w
        for _,box in ipairs(row) do
            local scale=box.opt.scale
            box.x=(x+box.w*scale/2)/sw;box.y=1-(bottom+box.h*scale)/sh
            x=x+box.w*scale+gap
        end
        bottom=bottom+row.h+gap
    end
    alignMenu(layout,c,sw,sh,gap)
    for i,s in ipairs(shortcuts) do
        local src=_G[s[1]]
        local f=tiles[i]
        if on and src then targets[src]=s[1] end
        local box=layout[i]
        if box then
            f=f or newTile(i,s)
            local opt=box.opt
            local width,height,scale,size=box.w,box.h,opt.scale,opt.size
            local tint=palette[opt.accent-1] or palette[db.hud.accent]
            f.cfg={scale=scale,x=box.x,y=box.y}
            f:SetSize(width,height);f.title:SetSize(width-2,opt.labelSize+5);place(f);f:SetAlpha((not on or c.muted[i]) and .72 or opt.opacity/100)
            local fontSize=opt.labelSize
            if opt.style~=2 then
                fontSize=math.max(9,math.min(fontSize,math.floor((width-6)/(.58*#captions[i]))))
            end
            panelFont(f.title,opt,fontSize,opt.outline)
            local ink=UI.tint(opt.textColor)
            f.title:SetText((ink and ink[2] or UI.buttonColor or opt.colored and tint[2] or "|cffffffff")..captions[i].."|r")
            if f.icon.SetTexCoord then local z=opt.crop/100;f.icon:SetTexCoord(z,1-z,z,1-z) end
            UI.previewTag(f,not on or c.muted[i])
            f.back:SetTexture(.035,.058,.086,.98)
            f.icon:ClearAllPoints();f.icon:SetPoint("TOP",0,-3);f.icon:SetSize(size-6,size-6)
            f.title:ClearAllPoints()
            if opt.style==3 then f.title:SetPoint("CENTER",0,1) else f.title:SetPoint("BOTTOM",0,2) end
            show(f.title,opt.style~=2);show(f.icon,opt.style~=3)
            if f.count then show(f.count,opt.style~=3 and opt.freeSpace) end
            UI.surface(f,"menu"..i)
            show(f.edge,opt.stripe and db.hud.surfaces["menu"..i].preset==1)
            f.edge:SetTexture(tint[3],tint[4],tint[5],.95)
            f:EnableMouse(UI.unlocked or UI.saved~=nil);f:Show()
            local b=f.hit
            if b.preview then UnregisterStateDriver(b,"visibility");b.preview=nil end
            if UI.saved or UI.unlocked then
                if b.committed and RegisterStateDriver and UnregisterStateDriver then
                    RegisterStateDriver(b,"visibility","[combat] show; hide");b.preview=true
                else b:Hide() end
            else
                b.cfg=f.cfg;b:SetSize(width,height);place(b)
                if not f.direct then b:SetAttribute("clickbutton",src) end
                b:Show();b.committed=true
            end
        elseif f then
            if f.hit.preview then UnregisterStateDriver(f.hit,"visibility");f.hit.preview=nil end
            f:Hide();f.hit:Hide();f.hit.committed=nil
        end
    end
    UI.menuTargets=targets;UI.menuActive=on
end
local bags,bagKeys
-- Keep integer groups exact when space permits. Compact labels never use scientific notation.
function UI.amount(n,room)
    local digits=("%.0f"):format(n)
    local full=digits:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
    if n<1000000 and #full<=room then return full,full end
    local groups={}
    local left=n
    for i,unit in ipairs({"t","b","m","k",""}) do
        local base=1000^(5-i)
        local part=math.floor(left/base)
        if part>0 then groups[#groups+1]=("%.0f"):format(part)..unit end
        left=left%base
    end
    local exact=table.concat(groups," ")
    if n>=1000000 and #exact<=room then return exact,full end
    if n<1000 then return digits,full end
    local places=room>=6 and 2 or room>=5 and 1 or 0
    local index=1
    while index<4 and n>=1000^index*(1000-.5/10^places) do index=index+1 end
    local short=(("%."..places.."f"):format(n/1000^index)):gsub("(%..-)0+$","%1"):gsub("%.$","")
    return short..("kmbt"):sub(index,index),full
end
function UI.cash(copper,room)
    local g,full=UI.amount(math.floor(copper/10000),math.max(3,room-9))
    if g:find("[kmbt]$") then g=g.." " end
    local s,c=math.floor(copper/100)%100,copper%100
    local label=("|cffffce7d%sg|r |cffd1deeb%02ds|r |cfff19a62%02dc|r"):format(g,s,c)
    return label,#g+9,("%sg %02ds %02dc"):format(full,s,c)
end
local function bagButton(parent,x,y,w,label,fn,right)
    local b=button(parent,x,y,w,fn,right)
    b.bg=fill(b,.075,.122,.18,.99)
    caption(b,label,label)
    return b
end
-- Measure adjacent controls only when scaling or starting an edge drag.
-- All measurements use UIParent units, including individually scaled menu tiles.
local function bagBounds(f)
    local l,r,b,t=screenRect(f)
    if not l then return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local tolerance=math.max(8,db.hud.edgeSnap+db.hud.barGap)
    local box={left=l,right=r,bottom=b,top=t,sw=sw,sh=sh,minX=0,maxX=sw}
    local function avoid(control)
        local left,right,bottom,top=screenRect(control)
        if not left or math.min(t,top)-math.max(b,bottom)<1 then return end
        if left>=r-2 and left-r<=tolerance then
            box.maxX=math.min(box.maxX,r,left)
            box.pinRight=true
        elseif right<=l+2 and l-right<=tolerance then
            box.minX=math.max(box.minX,l,right)
            box.pinLeft=true
        end
    end
    for i=1,6 do avoid(UI.widgets["bar"..i]) end
    for _,tile in pairs(tiles) do avoid(tile) end
    if b<=tolerance then box.pinBottom=true end
    return box
end
local function bagZoom(delta)
    UI.remember()
    local c=db.hud.inventory
    c.scale=delta==0 and 100 or clamp(c.scale+delta,55,150)
    UI.refreshBags();UI.sync(true)
end
local function turnPage(d)
    if bags and bags.pages and bags.pages>1 then
        bags.page=((bags.page or 1)-1+d)%bags.pages+1
        UI.refreshBags()
    end
end
local function itemHover(b)
    if not b.link then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    GameTooltip:SetBagItem(b.bag,b.slot)
    if GameTooltip.AddLine then
        if b.favorite then GameTooltip:AddLine("Pinned  /  "..b.pinSource,.98,.79,.32) end
        if bags.pinning then
            GameTooltip:AddLine("Left-click to "..(b.favorite and "unpin" or "pin").." this item, all stacks",.54,.9,1)
            if b.pinType then
                GameTooltip:AddLine("Right-click to "..(b.typePinned and "unpin " or "pin ")..b.pinLabel,.54,.9,1)
                if b.typeOverride then GameTooltip:AddLine("Shift-right-click to reset the type",.68,.74,.84) end
            end
            if b.pinOverride then GameTooltip:AddLine("Shift-click to follow the type rule",.68,.74,.84) end
        end
    end
    GameTooltip:Show()
    if IsModifiedClick and IsModifiedClick("COMPAREITEMS") and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem() end
end
-- Only the overlay handles pinning. Ordinary slot clicks stay on the native template.
local function itemKey(link)
    return link and tonumber(tostring(link):match("item:(%d+)"))
end
-- Count by item ID across the entire carried inventory, even when closed.
-- Slot moves, stack merges, and splitting have no effect on acquisition rank.
local totals
local function deferLoot(delay)
    UI.lootAttempts=(UI.lootAttempts or 0)+1
    if UI.lootAttempts<=5 then UI.lootDelay=delay*UI.lootAttempts end
end
function UI.trackLoot()
    if not GetContainerNumSlots or not GetContainerItemInfo then return end
    if CursorHasItem and CursorHasItem() then deferLoot(.3);return end
    local current={}
    for bag=0,4 do
        for slot=1,GetContainerNumSlots(bag) or 0 do
            local texture,n,busy,_,_,_,link=GetContainerItemInfo(bag,slot)
            if busy then deferLoot(.3);return end
            if texture then
                local id=itemKey(link) or (GetContainerItemID and GetContainerItemID(bag,slot))
                    or (GetContainerItemLink and itemKey(GetContainerItemLink(bag,slot)))
                if not id then deferLoot(1);return end
                current[id]=(current[id] or 0)+(n or 1)
            end
        end
    end
    local history=(UI.saved or db).bagHistory
    local changed=false
    if totals then
        for id,n in pairs(current) do
            if n>(totals[id] or 0) then
                if not changed then history.seq=history.seq+1;changed=true end
                history.rank[id]=history.seq
            end
        end
    end
    for id in pairs(history.rank) do if not current[id] then history.rank[id]=nil end end
    totals=current
    if changed and bags and bags:IsShown() and db.hud.inventory.order==5 then
        bags.page=1;UI.bagDirty=true
    end
end
local function pinClick(self,mouse,resetRule)
    local slot=self.slotButton
    if not bags.pinning then say("Favorite protected. Use Pins to unmark it first.");return end
    local id=slot.itemID
    if not id then say("Waiting for item data.");return end
    local liveID=GetContainerItemID and GetContainerItemID(slot.bag,slot.slot)
        or (GetContainerItemLink and itemKey(GetContainerItemLink(slot.bag,slot.slot)))
    if (GetContainerItemID or GetContainerItemLink) and liveID~=id then UI.refreshBags();return end
    local profile=UI.saved or db
    local reset=resetRule or IsShiftKeyDown and IsShiftKeyDown()
    if mouse=="RightButton" then
        if not slot.pinType then say("Waiting for item type.");return end
        if reset then
            profile.favoriteTypes[slot.pinType]=nil
            say("Restored default for "..slot.pinLabel..".")
        else
            local enable=not slot.typePinned
            profile.favoriteTypes[slot.pinType]=enable
            say((enable and "Pinned " or "Unpinned ")..slot.pinLabel..". Individual item rules take priority.")
        end
    elseif reset then
        profile.favoriteItems[id]=nil
    else
        -- Explicit pins survive food, type, and profile layout changes.
        profile.favoriteItems[id]=not slot.favorite
    end
    bags.signature=nil
    UI.refreshBags()
end
local function makeItem(parent,bag,index)
    -- One permanent identity per container slot, independent of sorting and pages.
    -- Leave OnClick, drag, split and auto-loot handling in Blizzard's XML.
    -- Calling the same handlers from addon Lua loses the trusted item-use path.
    local id="EchoLedgerBagSlot"..(bag<0 and "Keys" or bag).."_"..index
    local b=CreateFrame("Button",id,parent,"ContainerFrameItemButtonTemplate")
    b.bag=bag;b.slot=index;b:SetID(index);b:SetSize(37,37)
    local rim=_G[id.."NormalTexture"]
    if rim then rim:Hide() end
    -- The parent stores the bag ID used by WoW’s item click handlers.
    b.base=fill(b,.05,.08,.115,1)
    b.icon=rect(b,1,1,35,35,1,1,1);b.icon:SetDrawLayer("ARTWORK")
    if b.icon.SetTexCoord then b.icon:SetTexCoord(.055,.945,.055,.945) end
    b.stack=text(b,0,0,35,"RIGHT","GameFontNormal")
    b.stack:ClearAllPoints();b.stack:SetPoint("BOTTOMRIGHT",-1,1)
    if b.stack.SetShadowOffset then b.stack:SetShadowOffset(1,-1) end
    UI.highlight(b)
    function b:GetBag() return self.bag end
    function b:GetItem() return self.link end
    function b:IsQuestItem()
        return GetContainerItemQuestInfo and GetContainerItemQuestInfo(self.bag,self.slot)
    end
    function b:MatchesSearch()
        return bags.query=="" or (self.search and self.search:find(bags.query,1,true))
    end
    b.star=text(b,1,0,20,"LEFT","GameFontNormal");b.star:SetText(gold.."*")
    local guard=CreateFrame("Button",nil,b)
    b.guard=guard;guard.slotButton=b;guard:SetAllPoints(b);guard:Hide()
    guard:RegisterForClicks("LeftButtonUp","RightButtonUp")
    guard:SetScript("OnClick",pinClick)
    guard:SetScript("OnEnter",function() UI.hover(b,true);itemHover(b) end)
    guard:SetScript("OnLeave",function() UI.hover(b,false);if GameTooltip:IsOwned(b) then GameTooltip:Hide() end end)
    guard:EnableMouseWheel(true);guard:SetScript("OnMouseWheel",function(_,d) turnPage(-d) end)
    b:SetScript("OnEnter",function(self) UI.hover(self,true);itemHover(self) end);b.UpdateTooltip=itemHover
    if b.HookScript then
        b:HookScript("OnLeave",function(self) UI.hover(self,false) end)
        b:HookScript("OnHide",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d) turnPage(-d) end)
    return b
end
-- Use the client sorter so stack merges, specialty bags and locked slots
-- follow DragonUI's own rules. Never sort in response to BAG_UPDATE.
function UI.sortBags(auto)
    local sort=DragonUI and DragonUI.SortPlayerBags or SlashCmdList.DRAGONUI_SORT
    local why
    if type(sort)~="function" then why="Enable DragonUI bag sorting first."
    elseif locked() or UI.saved or UI.unlocked then why="Sort outside combat with the layout locked."
    elseif UI.merchant or (MerchantFrame and MerchantFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown())
        or (MailFrame and MailFrame:IsShown()) or (BankFrame and BankFrame:IsShown())
        or (AuctionFrame and AuctionFrame:IsShown()) or (GuildBankFrame and GuildBankFrame:IsShown())
        or (LootFrame and LootFrame:IsShown()) then why="Close the transaction or loot window first."
    elseif (GetCursorInfo and GetCursorInfo()) or (CursorHasItem and CursorHasItem()) then why="Clear the cursor first."
    elseif bags and (bags.pinning or bags.moving) then why="Finish pinning or moving first." end
    if why then if not auto then say(why) end;return end
    for bag=0,4 do
        for i=1,GetContainerNumSlots(bag) or 0 do
            local _,_,busy=GetContainerItemInfo(bag,i)
            if busy then if not auto then say("Wait for items to unlock.") end;return end
        end
    end
    local ok,err=pcall(sort)
    if not ok then report("Bag sort",err) end
end
local function inventoryFrame()
    local f=frame("EchoLedgerInventory")
    f:SetFrameStrata("HIGH");f:EnableMouse(true);f:SetResizable(true);f:SetMinResize(396,280)
    f:SetSize(520,510);f:Hide()
    f.tiles={};f.containers={};f.query="";f.filter=1;f.page=1
    f.bg=fill(f,.02,.034,.054,.99);f.band=rect(f,0,0,520,36,.05,.09,.13,1)
    f.rule=rect(f,0,0,520,2,.25,.8,.67);f.rule:SetDrawLayer("ARTWORK")
    local head=CreateFrame("Frame",nil,f)
    head:SetPoint("TOPLEFT");head:SetPoint("TOPRIGHT");head:SetHeight(36)
    f.header=head
    f.label=text(head,13,9,220,nil,"GameFontNormal")
    f.organize=bagButton(head,161,7,60,"Sort",function(_,mouse)
        if mouse=="RightButton" then
            UI.remember();local c=db.hud.inventory;c.autoSort=not c.autoSort;UI.refreshBags();UI.sync()
        else UI.sortBags(false) end
    end,true)
    f.organize:RegisterForClicks("LeftButtonUp","RightButtonUp")
    f.settings=UI.cog(head,224,7,"Inventory")
    f.help=UI.helpButton(f,head,250,7,1)
    f.zoomOut=UI.iconButton(head,134,7,23,"minus",function() bagZoom(-5) end,"Scale down","Reduce bag size by 5%")
    f.reset=bagButton(head,79,7,52,"100%",function() bagZoom(0) end,true)
    UI.permanentScale(f.reset,"inventory","Bags",function() bagZoom(0) end)
    f.zoomIn=UI.iconButton(head,53,7,23,"plus",function() bagZoom(5) end,"Scale up","Increase bag size by 5%")
    f.close=UI.iconButton(head,10,7,26,"close",function() f:Hide() end,"Close inventory")
    head:EnableMouse(true);head:RegisterForDrag("LeftButton");UI.bindSelect(head,"bags")
    head:EnableMouseWheel(true);head:SetScript("OnMouseWheel",function(_,d) bagZoom(d>0 and 5 or -5) end)
    local function start(dir)
        UI.remember();UI.dragged=true;f.moving=true
        if dir then
            f.sizing=dir
            local box=bagBounds(f)
            if box and f.SetMaxResize then
                local limit=box.sw
                if dir:find("RIGHT") then limit=box.maxX-box.left
                elseif dir:find("LEFT") then limit=box.right-box.minX end
                f:SetMaxResize(math.max(396,limit/f:GetScale()),math.max(280,box.sh/f:GetScale()))
            end
            f:StartSizing(dir)
        else f:StartMoving() end
    end
    local function stop()
        if not f.moving then return end
        local resizing=f.sizing
        f.sizing=nil;f:StopMovingOrSizing();f.moving=nil
        if resizing and f.SetMaxResize then f:SetMaxResize(10000,10000) end
        local c=db.hud.inventory
        c.width=math.floor(f:GetWidth()+.5);c.height=math.floor(f:GetHeight()+.5)
        local x,y=f:GetCenter()
        if x then
            c.x=x*f:GetScale()/UIParent:GetWidth()
            c.y=1-(y+c.height/2)*f:GetScale()/UIParent:GetHeight()
            if not resizing and not locked() then
                local p={x=c.x,y=c.y,scale=f:GetScale()}
                UI.dockDrop(f,p);c.x=p.x;c.y=p.y
            end
        end
        UI.refreshBags();UI.sync(resizing~=nil)
    end
    head:SetScript("OnDragStart",function() start(false) end)
    head:SetScript("OnDragStop",stop)
    UI.resizeEdges(f,start,stop)
    f:SetScript("OnHide",function()
        UI.bagRetry=nil;UI.pendingItems=nil
        f.pinning=false
        if f.pins then f.pins.search:ClearFocus();f.pins:Hide();f.pins.cover:Hide() end
        stop();f.search:ClearFocus()
    end)
    f:SetScript("OnSizeChanged",function() if f.moving then UI.bagDirty=true end end)
    f.searchBG=rect(f,12,44,260,26,.075,.116,.16,.99)
    f.prompt=text(f,20,48,150);f.prompt:SetText(muted.."Search items")
    local search=CreateFrame("EditBox",nil,f)
    f.search=search;search:SetAutoFocus(false);search:SetFontObject(GameFontHighlight)
    search:SetMaxLetters(80);search:SetPoint("TOPLEFT",20,-44);search:SetHeight(26)
    search:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:SetScript("OnTextChanged",function(self)
        f.query=(self:GetText() or ""):lower();f.page=1;f.signature=nil;UI.bagDirty=true
        show(f.prompt,f.query=="")
    end)
    f.clear=UI.iconButton(f,199,46,22,"close",function() search:SetText("");search:ClearFocus() end,"Clear search")
    f.sort=bagButton(f,86,46,105,"Category",function(_,mouse)
        UI.remember();local c=db.hud.inventory;c.order=mouse=="RightButton" and 5 or c.order%5+1;f.page=1;UI.refreshBags();UI.sync()
    end,true)
    f.sort:RegisterForClicks("LeftButtonUp","RightButtonUp")
    f.view=bagButton(f,12,46,70,"Icons",function()
        UI.remember();local c=db.hud.inventory;c.view=3-c.view;f.page=1;UI.refreshBags();UI.sync()
    end,true)
    local grid=CreateFrame("Frame",nil,f)
    f.itemFrame=grid;grid:SetPoint("TOPLEFT",12,-79);grid.items={}
    f.money=text(f,0,0,170,"RIGHT");f.money:ClearAllPoints();f.money:SetPoint("BOTTOMRIGHT",-37,7)
    local moneyTip=CreateFrame("Frame",nil,f)
    moneyTip:SetAllPoints(f.money);moneyTip:EnableMouse(true)
    moneyTip:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(f.money.full or "Money");GameTooltip:Show()
    end)
    moneyTip:SetScript("OnLeave",function() GameTooltip:Hide() end)
    f.filters={}
    for i,tag in ipairs({"All","0","1","2","3","4","Key"}) do
        local b=bagButton(f,0,0,26,tag,function()
            f.bag=i==7 and (KEYRING_CONTAINER or -2) or i-2
            f.page=1;f.filter=1;f.signature=nil;UI.refreshBags()
        end)
        b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",12+(i-1)*28,6)
        b.tip=i==1 and "All bags" or i==2 and "Backpack" or i==7 and "Keyring" or "Bag "..(i-2)
        f.filters[i]=b
    end
    f.bag=-1
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) turnPage(-d) end)
    if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerInventory") end
    return f
end
local bagTabs={"Main","Gear","Use","Quest","Other","Slots","Fav","Pins"}
-- The organizer has no container actions. Its rows refer to real slots only
-- for tooltips and for validating the saved item ID when a rule is changed.
do
local groups={"All","Gear","Use","Quest","Other"}
local states={"All items","Pinned","Unpinned","Exceptions"}
local function buildPins(f)
    local cover=CreateFrame("Frame",nil,f)
    cover:SetAllPoints(f);cover:SetFrameStrata("DIALOG");cover:SetFrameLevel(f:GetFrameLevel()+30)
    cover:EnableMouse(true);fill(cover,.01,.018,.036,.87)
    local p=CreateFrame("Frame",nil,f)
    p.cover=cover
    f.pins=p;p.rows={};p.groups={};p.states={};p.category=1;p.state=1;p.query="";p.page=1
    p:SetFrameStrata("DIALOG");p:SetFrameLevel(f:GetFrameLevel()+32)
    p:SetPoint("CENTER",f,"CENTER");p:SetClampedToScreen(true);p:EnableMouse(true)
    fill(p,.019,.032,.055,1)
    p.edge=rect(p,0,0,560,2,.34,.82,.74)
    p.title=text(p,14,10,415,"LEFT","GameFontNormal")
    p.done=bagButton(p,12,8,72,"Done",function()
        f.pinning=false;p.search:ClearFocus();p:Hide();p.cover:Hide();UI.refreshBags()
    end,true)
    local search=CreateFrame("EditBox",nil,p);p.search=search
    search:SetAutoFocus(false);search:SetFontObject(GameFontHighlight)
    search:SetTextInsets(10,6,0,0);search:SetMaxLetters(80)
    search:SetPoint("TOPLEFT",14,-39);search:SetSize(476,27)
    fill(search,.054,.096,.145,1)
    p.hint=text(search,10,4,375);p.hint:SetText(muted.."Search item name, type or item ID")
    local function filter()
        p.query=(search:GetText() or ""):lower():match("^%s*(.-)%s*$")
        show(p.hint,p.query=="");p.page=1;UI.drawPins(f)
    end
    search:SetScript("OnTextChanged",filter)
    search:SetScript("OnEnterPressed",function() search:ClearFocus() end)
    search:SetScript("OnEscapePressed",function()
        if p.query~="" then search:SetText("");filter() else search:ClearFocus() end
    end)
    bagButton(p,495,41,51,"Clear",function() search:SetText("");filter();search:ClearFocus() end)
    for i,name in ipairs(groups) do
        p.groups[i]=bagButton(p,14+(i-1)*107,74,104,name,function()
            p.category=i;p.page=1;UI.drawPins(f)
        end)
    end
    for i,name in ipairs(states) do
        p.states[i]=bagButton(p,14+(i-1)*134,101,131,name,function()
            p.state=i;p.page=1;UI.drawPins(f)
        end)
    end
    local function turn(d)
        p.page=clamp(p.page+d,1,p.pages or 1);UI.drawPins(f)
    end
    p:EnableMouseWheel(true);p:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
    p.prev=bagButton(p,0,0,60,"< Prev",function() turn(-1) end)
    p.next=bagButton(p,0,0,60,"Next >",function() turn(1) end)
    p.prev:ClearAllPoints();p.prev:SetPoint("BOTTOMLEFT",14,34)
    p.next:ClearAllPoints();p.next:SetPoint("BOTTOMRIGHT",-14,34)
    p.pageText=text(p,0,0,360,"CENTER");p.pageText:ClearAllPoints();p.pageText:SetPoint("BOTTOM",0,36)
    p.note=text(p,0,0,540,"CENTER");p.note:ClearAllPoints();p.note:SetPoint("BOTTOM",0,9)
    p.note:SetText(muted.."Item beats type. Auto clears the item rule. Shift-click resets a type.")
    p.empty=text(p,14,158,532,"CENTER");p.empty:SetText(muted.."No matching items in these bags.")
    return p
end
local function newRow(p,i)
    local row=CreateFrame("Frame",nil,p)
    row:SetSize(532,40);row:SetPoint("TOPLEFT",14,-130-(i-1)*43)
    row.bg=fill(row,.04,.07,.10,1)
    row.mark=rect(row,0,0,3,40,.35,.85,.75)
    row.icon=rect(row,8,4,32,32,1,1,1);row.icon:SetDrawLayer("ARTWORK")
    if row.icon.SetTexCoord then row.icon:SetTexCoord(.06,.94,.06,.94) end
    row.name=text(row,47,2,246);row.detail=text(row,47,20,246)
    if row.name.SetWordWrap then row.name:SetWordWrap(false);row.detail:SetWordWrap(false) end
    local hit=CreateFrame("Button",nil,row)
    hit:SetSize(295,40);hit:SetPoint("TOPLEFT");hit:RegisterForClicks("LeftButtonUp","RightButtonUp")
    hit:SetScript("OnEnter",function() if row.slotButton then itemHover(row.slotButton) end end)
    hit:SetScript("OnLeave",function()
        if row.slotButton and GameTooltip:IsOwned(row.slotButton) then GameTooltip:Hide() end
    end)
    local function editRule(mouse,reset)
        local b=row.slotButton
        if not b or not bags.pinning or not p:IsShown() then return end
        if row.identity~=b.itemID then UI.refreshBags();return end
        if GameTooltip.Hide then GameTooltip:Hide() end
        pinClick(row,mouse,reset)
    end
    hit:SetScript("OnClick",function(_,mouse) editRule(mouse) end)
    row.item=bagButton(row,296,9,69,"Pin",function() editRule("LeftButton") end)
    row.kind=bagButton(row,369,9,96,"Pin type",function() editRule("RightButton") end)
    row.auto=bagButton(row,469,9,57,"Auto",function() editRule("LeftButton",true) end)
    row.item.keepColor=true;row.kind.keepColor=true
    return row
end
function UI.drawPins(f)
    if not f.pinning then if f.pins then f.pins:Hide();f.pins.cover:Hide() end;return end
    local p=f.pins or buildPins(f)
    p.cover:Show()
    local accent=palette[db.hud.inventory.accent-1] or palette[db.hud.accent]
    p.edge:SetTexture(accent[3],accent[4],accent[5],1)
    local n=clamp(math.floor((f:GetHeight()-195)/43),4,12)
    local height=195+n*43
    p:SetSize(560,height)
    p:SetScale(math.min(1,(UIParent:GetWidth()-20)/(560*f:GetScale()),(UIParent:GetHeight()-20)/(height*f:GetScale())))
    local entries,list={},{}
    local total,pinned=0,0
    for _,b in pairs(f.itemFrame.items) do
        if b.itemID and b.link then
            local r=entries[b.itemID]
            if not r then
                r={slot=b,count=0};entries[b.itemID]=r;total=total+1
                if b.favorite then pinned=pinned+1 end
                local state=p.state==1 or p.state==2 and b.favorite or p.state==3 and not b.favorite or p.state==4 and b.pinOverride
                if state and (p.category==1 or p.category==b.itemGroup) and
                    (p.query=="" or (b.search.." "..(b.pinLabel or ""):lower().." "..b.itemID):find(p.query,1,true)) then
                    list[#list+1]=r
                end
            end
            r.count=r.count+math.max(1,b.count)
        end
    end
    table.sort(list,function(a,b)
        if a.slot.search==b.slot.search then return a.slot.itemID<b.slot.itemID end
        return a.slot.search<b.slot.search
    end)
    p.title:SetText(accent[2].."FAVORITES  |r"..gold..pinned.." / "..total.." pinned|r  "..muted..(f.bag==-1 and "All bags" or f.bag<0 and "Keys" or "Bag "..f.bag))
    for i,b in ipairs(p.groups) do b.bg:SetTexture(.06,i==p.category and .28 or .11,i==p.category and .35 or .17,1) end
    for i,b in ipairs(p.states) do b.bg:SetTexture(.06,i==p.state and .28 or .11,i==p.state and .35 or .17,1) end
    p.pages=math.max(1,math.ceil(#list/n));p.page=clamp(p.page,1,p.pages)
    p.pageText:SetText(#list.." items    "..muted.."Page "..p.page.." / "..p.pages)
    show(p.empty,#list==0);show(p.prev,p.page>1);show(p.next,p.page<p.pages)
    for i=1,math.max(#p.rows,n) do
        local r=i<=n and list[(p.page-1)*n+i]
        local row=p.rows[i]
        if r then
            if not row then row=newRow(p,i);p.rows[i]=row end
            local b=r.slot
            row.slotButton=b;row.identity=b.itemID
            row.icon:SetTexture(b.bagArt)
            row.name:SetText((b.favorite and gold or "|cffe6f4ff")..b.itemName.."|r"..(r.count>1 and muted.." x"..r.count or ""))
            local status=b.pinOverride and (b.favorite and "Pinned" or "Excluded") or b.typePinned and "Type pin" or "Default"
            row.detail:SetText(muted..status.."  /  "..(b.pinLabel or "Loading"))
            show(row.mark,b.favorite)
            caption(row.item,b.favorite and gold.."Unpin" or mint.."Pin","All copies of "..b.itemName,"Includes future pickups.")
            caption(row.kind,b.typePinned and gold.."Unpin type" or mint.."Pin type",b.pinLabel or "Loading","Individual item rules take priority. Shift-click restores the default.")
            caption(row.auto,"Auto","Follow the type rule","Remove this item's explicit pin or exclusion.")
            show(row.auto,b.pinOverride);show(row.kind,b.pinType~=nil)
            row:Show()
        elseif row then row.slotButton=nil;row:Hide() end
    end
    p:Show()
end
end
local function bagGrid(f,v,c,color)
    local grid=f.itemFrame
    local inset=30
    local merchant=UI.merchant or (MerchantFrame and MerchantFrame:IsShown())
    local width,height=grid:GetWidth(),grid:GetHeight()-inset
    if width<180 or height<42 then resetGrid(v,grid);return end
    if not v.tabs then
        local tabs=CreateFrame("Frame",nil,f)
        v.tabs=tabs;v.filter=1
        tabs:SetPoint("TOPLEFT",grid,"TOPLEFT",0,0);tabs:SetHeight(25)
        tabs:SetFrameLevel(f:GetFrameLevel()+9)
        for i,name in ipairs(bagTabs) do
            local b=button(tabs,0,0,52,function()
                if i==8 then
                    f.pinning=not f.pinning
                    if f.pinning then
                        f.search:ClearFocus()
                        if f.filter==7 then f.filter=1 end
                        if f.pins then f.pins.page=1 end
                    elseif f.pins then f.pins.search:ClearFocus() end
                else f.pinning=false;v.filter=i end
                v.page=1;UI.refreshBags()
            end)
            tabs[i]=b;b.bg=fill(b,.05,.09,.13,1)
        end
        local pager=CreateFrame("Frame",nil,f)
        v.pager=pager;pager:SetFrameLevel(f:GetFrameLevel()+9);pager:SetHeight(24)
        fill(pager,.045,.086,.125,.99)
        local function turn(d)
            if not v.pages then return end
            v.page=(v.page-1+d)%v.pages+1;UI.refreshBags()
        end
        pager.prev=button(pager,0,0,62,function() turn(-1) end)
        pager.next=button(pager,0,0,62,function() turn(1) end,true)
        caption(pager.prev,mint.."< Prev","Previous page")
        caption(pager.next,mint.."Next >","Next page")
        v.pageText=text(pager,0,0,140,"CENTER");v.pageText:ClearAllPoints();v.pageText:SetPoint("CENTER")
        tabs:EnableMouseWheel(true);tabs:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
        pager:EnableMouseWheel(true);pager:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
        v.none=text(tabs,0,48,180,"CENTER")
        v.none:SetText(muted.."No matching items")
    end
    local tabs=v.tabs;tabs:Show();tabs:SetWidth(width)
    if not c.grid and v.filter~=7 then v.filter=1 end
    local size=math.floor(width/(c.grid and #bagTabs or 3))
    for i,name in ipairs(bagTabs) do
        local b=tabs[i];local active=f.pinning and i==8 or not f.pinning and i==v.filter
        local position=c.grid and i or i==1 and 1 or i==7 and 2 or 3
        b:ClearAllPoints();b:SetPoint("TOPLEFT",(position-1)*size,0)
        show(b,c.grid or i==1 or i>=7)
        b:SetWidth(size-2);b.label:SetWidth(size-2)
        b.bg:SetTexture(.05,active and .21 or .09,active and .28 or .13,1)
        local label=i==8 and f.pinning and "Done" or name
        caption(b,(active and color[2] or muted)..label,i==7 and "Favorites" or label,
            i==8 and "Open the favorites organizer. Search items and set pins by item or type."
            or i==7 and "Favorites are protected at merchants. Set food rules under Inventory."
            or i==6 and "Real bag order, including empty slots" or "Filter the item grid")
    end
    local favorites=0
    local rows,signature={}, {width,height,c.gap,v.filter,c.size,c.columns,c.order,c.view,c.skin,c.accent,db.hud.accent,
        tostring(c.emptySlots),tostring(c.quality),tostring(c.levels),tostring(c.match),v.page or 1}
    for _,slot in pairs(grid.items) do
        local bag=slot:GetBag()
        if f.bag==-1 or f.bag==bag then
            local link=slot:GetItem()
            local group,q,name,level=6,0,"",0
            local food,loading=false,false
            slot.pinType=nil;slot.pinLabel=nil
            if link then
                local label,_,quality,ilvl,_,kind,subtype,_,equip=GetItemInfo(link)
                loading=not label or not slot.itemID
                if kind and kind~="" and subtype and subtype~="" then
                    slot.pinType=kind.."/"..subtype
                    slot.pinLabel=kind.." / "..subtype
                end
                food=c.food and (subtype=="Food & Drink" or subtype=="Food and Drink" or subtype=="Food" or subtype=="Drink") or false
                if loading then
                    UI.pendingItems=UI.pendingItems or {}
                    if slot.itemID then UI.pendingItems[slot.itemID]=true end
                    local attempts=UI.bagAttempts or 0
                    if attempts<5 then UI.bagRetry=UI.bagRetry or (.5*2^attempts) end
                end
                name=label or tostring(link):match("%[(.-)%]") or "Loading"
                q=quality or 0;level=ilvl or 0
                if kind=="Quest" or (slot.IsQuestItem and slot:IsQuestItem()) then group=4
                elseif equip and equip~="" then group=2
                elseif kind=="Consumable" or kind=="Recipe" then group=3
                else group=5 end
            end
            slot.search=name:lower();slot.itemName=name;slot.itemGroup=group
            local id=bag*1000+slot:GetID()
            local profile=UI.saved or db
            local pinned=profile.favoriteItems[slot.itemID]
            local rule=profile.favoriteTypes[slot.pinType]
            local rank=c.order==5 and profile.bagHistory.rank[slot.itemID] or 0
            slot.typePinned=rule==true or (rule==nil and food)
            slot.pinOverride=pinned~=nil
            slot.typeOverride=rule~=nil
            slot.pinSource=pinned==true and "All copies of this item" or slot.pinLabel or "Food & drink"
            slot.favorite=pinned==true or (pinned==nil and slot.typePinned)
            if slot.favorite then favorites=favorites+1 end
            show(slot.star,slot.favorite)
            show(slot.guard,link and (f.pinning or merchant and (slot.favorite or loading)))
            local visible=v.filter==6 or group==v.filter or (v.filter==1 and (group~=6 or c.emptySlots))
            if v.filter==7 then visible=slot.favorite
            elseif slot.favorite and v.filter~=6 then visible=false end
            if visible and c.match and slot.MatchesSearch and not slot:MatchesSearch() then visible=false end
            slot:SetAlpha((c.match or slot:MatchesSearch()) and 1 or .28)
            signature[#signature+1]=id.."/"..group.."/"..q.."/"..name.."/"..level.."/"..rank..(visible and "+" or "-")
            if visible then rows[#rows+1]={b=slot,id=id,rank=rank,group=group,q=q,name=name,level=level}
            elseif slot:IsShown() then slot:Hide() end
        end
    end
    local favLabel=size>=62 and ("Fav "..favorites) or "Fav"
    caption(tabs[7],(v.filter==7 and color[2] or gold)..favLabel,"Favorites",
        favorites.." pinned stacks in these bags. Use Pins to edit.")
    v.none:SetText(muted..(v.filter==7 and f.query=="" and "No favorites here. Use Pins to add items." or "No matching items"))
    local stamp=table.concat(signature,":")
    if v.signature==stamp then return end
    v.signature=stamp
    for _,tile in ipairs(v.tiles) do tile:Hide() end
    show(v.none,#rows==0);v.none:SetWidth(width)
    table.sort(rows,function(a,b)
        if v.filter~=6 and c.order~=4 then
            if (a.group==6)~=(b.group==6) then return b.group==6 end
            if c.order==5 and a.rank~=b.rank then return a.rank>b.rank end
            if c.order==1 and a.group~=b.group then return a.group<b.group end
            if c.order==3 and a.name~=b.name then return a.name<b.name end
            if a.q~=b.q then return a.q>b.q end
        end
        return a.id<b.id
    end)
    local list=c.view==2
    local maxCols=math.max(1,math.floor(width/(list and 148 or 22+c.gap)))
    local cols=c.columns==0 and math.floor(width/(list and 198 or c.size+c.gap)) or c.columns
    cols=clamp(cols,1,maxCols)
    local cell=math.floor(width/cols)
    local iconSize=math.min(c.size,cell-c.gap,list and 44 or 70,height-25)
    local pitch=iconSize+c.gap
    local lines=math.max(1,math.floor(height/pitch))
    if #rows>lines*cols then lines=math.max(1,math.floor((height-25)/pitch)) end
    local per=lines*cols
    v.pages=math.max(1,math.ceil(#rows/per))
    v.page=clamp(v.page or 1,1,v.pages)
    show(v.pager,v.pages>1)
    v.pager:SetWidth(width);v.pager:ClearAllPoints();v.pager:SetPoint("TOPLEFT",grid,"TOPLEFT",0,-height-inset+25)
    v.pageText:SetText(color[2]..v.page.." / "..v.pages.."|r   "..#rows.." slots")
    local first=(v.page-1)*per
    for i,r in ipairs(rows) do
        local slot=r.b
        local n=i-first-1
        if n<0 or n>=per then slot:Hide()
        else
            local x=(n%cols)*cell+(list and 0 or math.floor((cell-iconSize)/2))
            local y=inset+math.floor(n/cols)*pitch
            local scale=iconSize/math.max(1,slot:GetWidth())
            slot:ClearAllPoints();slot:SetScale(scale)
            slot:SetPoint("TOPLEFT",grid,"TOPLEFT",x/scale,-y/scale)
            slot:Show()
            local tile=v.tiles[n+1]
            if not tile then
                tile=CreateFrame("Frame",nil,grid);v.tiles[n+1]=tile
                tile:EnableMouse(false);tile:SetFrameLevel(f:GetFrameLevel()+7)
                tile.stripe=rect(tile,0,0,20,2,1,1,1)
                tile.stripe:ClearAllPoints();tile.stripe:SetPoint("BOTTOMLEFT")
                tile.bg=rect(tile,0,0,20,20,.06,.105,.15,.93)
                tile.label=text(tile,0,0,80)
                if tile.label.SetWordWrap then tile.label:SetWordWrap(false) end
                tile.ilvl=text(tile,1,0,30,"LEFT")
            end
            tile:ClearAllPoints();tile:SetPoint("TOPLEFT",grid,"TOPLEFT",x,-y)
            tile:SetSize(iconSize,iconSize)
            local qr,qg,qb=color[3],color[4],color[5]
            if c.quality and GetItemQualityColor and r.group~=6 then qr,qg,qb=GetItemQualityColor(r.q) end
            tile.stripe:SetTexture(qr,qg,qb,1);tile.stripe:SetWidth(iconSize)
            show(tile.stripe,c.quality and r.group~=6)
            show(tile.bg,list);show(tile.label,list)
            if list then
                local w=cell-iconSize-c.gap
                tile.bg:ClearAllPoints();tile.bg:SetPoint("TOPLEFT",iconSize,0);tile.bg:SetSize(w,iconSize)
                tile.label:ClearAllPoints();tile.label:SetPoint("LEFT",iconSize+6,0);tile.label:SetWidth(w-10)
                if tile.label.SetTextColor then tile.label:SetTextColor(qr,qg,qb) end
                tile.label:SetText(r.group==6 and "Empty" or r.name)
            end
            tile.ilvl:SetText(c.levels and r.group==2 and r.level>0 and gold..r.level or "")
            tile:Show()
        end
    end
end
local function readContents(f,c)
    local grid=f.itemFrame
    local keys=KEYRING_CONTAINER or -2
    for _,bag in ipairs({0,1,2,3,4,keys}) do
        local count=GetContainerNumSlots(bag) or 0
        local parent=f.containers[bag]
        if not parent then
            parent=CreateFrame("Frame",nil,grid);parent:SetAllPoints(grid);parent:SetID(bag)
            f.containers[bag]=parent;parent.slots={}
        end
        local include=f.bag==bag or (f.bag==-1 and bag~=keys)
        for index=1,math.max(#parent.slots,count) do
            local b=parent.slots[index]
            local key=bag*1000+index
            if include and index<=count then
                if not b then b=makeItem(parent,bag,index);parent.slots[index]=b end
                grid.items[key]=b
                local icon,n,busy,_,_,_,link=GetContainerItemInfo(bag,index)
                if icon and not link and GetContainerItemLink then link=GetContainerItemLink(bag,index) end
                b.itemID=icon and (itemKey(link) or (GetContainerItemID and GetContainerItemID(bag,index))) or nil
                b.link=link or (b.itemID and "item:"..b.itemID) or (icon and ("Slot "..index) or nil)
                b.count=n or 0;b.bagArt=icon
                b.base:SetTexture(.095,.145,.20,icon and .98 or math.max(.08,c.empty/100))
                show(b.icon,icon)
                if icon then b.icon:SetTexture(icon) end
                if b.icon.SetDesaturated then b.icon:SetDesaturated(busy and true or false) end
                b.stack:SetText(n and n>1 and tostring(n) or "")
            elseif b then
                b:Hide();grid.items[key]=nil
            end
        end
    end
end
function UI.refreshBagMoney()
    local f=bags
    if not f or not f:IsShown() then return end
    local money=GetMoney and GetMoney() or 0
    local label,_,full=UI.cash(money,20)
    f.money:SetText(label);f.money.full=full
end
local function paintInventory()
    local f=bags
    if not f or not f:IsShown() then return end
    local c=db.hud.inventory
    UI.pendingItems=nil
    if not c.enabled then f:Hide();return end
    local width,height=c.width,c.height
    if f.moving then width,height=f:GetWidth(),f:GetHeight()
    else
        local scale=c.scale/100
        if c.fit then scale=math.min(scale,(UIParent:GetWidth()-20)/width,(UIParent:GetHeight()-25)/height) end
        -- Scale away from a neighboring rail instead of expanding over its
        -- buttons. Preserve free placement when there is no adjacent rail.
        if f.cfg and f.cfg.scale~=scale and f.cfg.x==c.x and f.cfg.y==c.y then
            local box=bagBounds(f)
            if box then
                local w,h=width*scale,height*scale
                if box.pinRight then c.x=math.max(w/2,box.maxX-w/2)/box.sw
                elseif box.pinLeft then c.x=math.min(box.sw-w/2,box.minX+w/2)/box.sw end
                if box.pinBottom then c.y=math.max(0,1-(box.bottom+h)/box.sh) end
            end
        end
        f:SetSize(width,height);f.cfg={x=c.x,y=c.y,scale=scale};place(f)
    end
    local color=palette[c.accent-1] or palette[db.hud.accent]
    local bg=({{.021,.034,.054},{.062,.026,.097},{.016,.068,.064},{.035,.035,.038},{.085,.045,.02},{.02,.067,.095},{.095,.019,.036}})[c.skin]
    f.bg:SetTexture(bg[1],bg[2],bg[3],c.opacity/100)
    UI.surface(f,"inventory")
    f.band:SetTexture(bg[1]+.035,bg[2]+.045,bg[3]+.055,.99)
    f.band:SetWidth(width);f.rule:SetWidth(width);f.rule:SetTexture(color[3],color[4],color[5],.95)
    local free,total=capacity()
    f.label:SetWidth(width-289)
    caption(f.organize,c.autoSort and mint.."Auto" or "Sort","Sort all carried bags now",
        "Right-click to toggle sorting on open. Moves actual items. Slots shows the result.")
    local title=not c.capacity and "BAGS" or width<475 and "" or width<540 and "BAGS" or "INVENTORY"
    local space=c.capacity and ((title~="" and "  " or "")..(free<5 and "|cffff8870" or muted)..free.."/"..total..(width>=440 and " free" or "")) or ""
    f.label:SetText(color[2]..title.."|r"..space)
    caption(f.reset,color[2]..math.floor(f:GetScale()*100+.5).."%","Scale bags","Right-click for slider. Left-click resets. Scroll to scale.")
    f.searchBG:SetWidth(width-210);f.search:SetWidth(width-247)
    caption(f.sort,color[2]..({"Category","Quality","Name","Bag slot","Newest"})[c.order],"Cycle display order","Right-click for Newest. Slots always shows physical order.")
    caption(f.view,color[2]..(c.view==1 and "Icons" or "List"),"Switch icons / list")
    f.itemFrame:SetSize(width-24,height-117)
    UI.refreshBagMoney()
    for i,b in ipairs(f.filters) do
        local active=f.bag==(i==7 and (KEYRING_CONTAINER or -2) or i-2)
        b.bg:SetTexture(active and .12 or .05,active and .26 or .09,active and .33 or .13,1)
    end
    readContents(f,c)
    bagGrid(f,f,c,color)
    if not UI.pendingItems then UI.bagRetry=nil;UI.bagAttempts=0 end
    UI.drawPins(f)
end
function UI.refreshBags()
    UI.bagDirty=false
    local ok,err=pcall(paintInventory)
    if not ok then
        if bags then bags:Hide() end
        report("Inventory",err)
    end
end
function UI.toggleBags(bag,force)
    if not db.hud.inventory.enabled or not GetContainerItemInfo then
        if ToggleBackpack then ToggleBackpack() end
        return
    end
    bag=bag or -1
    if bags and bags:IsShown() and not force and (bag==-1 or bag==bags.bag) then bags:Hide();return end
    UI.bagAttempts=0;UI.bagRetry=nil
    bags=bags or inventoryFrame()
    local sortOnOpen=not bags:IsShown() and bag==-1 and not force and db.hud.inventory.autoSort
    bags.bag=bag;bags.filter=1;bags.page=1;bags.signature=nil;bags.pinning=false
    bags.search:SetText("");bags:Show()
    if sortOnOpen then UI.sortBags(true) end
    UI.refreshBags()
end
function UI.openPins()
    if not db.hud.inventory.enabled or not GetContainerItemInfo then
        say("Enable Custom inventory to manage pins.");return
    end
    UI.toggleBags(-1,true)
    if bags and bags:IsShown() then bags.pinning=true;UI.refreshBags() end
end
local function bindBags(enabled)
    if not GetBindingKey or not SetOverrideBindingClick or not ClearOverrideBindings or not GetContainerItemInfo then return end
    if not bagKeys then
        bagKeys=CreateFrame("Button","EchoLedgerBagKey",UIParent)
        bagKeys:RegisterForClicks("AnyUp")
        bagKeys:SetScript("OnClick",function(_,mouse)
            local number=tonumber(mouse:match("^Bag(%d)$"))
            UI.toggleBags(number or (mouse=="Keys" and (KEYRING_CONTAINER or -2) or -1))
        end)
    end
    local stamp=tostring(enabled)
    for _,binding in ipairs({"TOGGLEBACKPACK","OPENALLBAGS","TOGGLEBAG1","TOGGLEBAG2","TOGGLEBAG3","TOGGLEBAG4","TOGGLEKEYRING"}) do
        stamp=stamp..":"..table.concat({GetBindingKey(binding)},",")
    end
    if stamp==bagKeys.stamp then return end
    bagKeys.stamp=stamp
    ClearOverrideBindings(bagKeys)
    if enabled then
        for binding,mouse in pairs({TOGGLEBACKPACK="LeftButton",OPENALLBAGS="LeftButton",
            TOGGLEBAG1="Bag1",TOGGLEBAG2="Bag2",TOGGLEBAG3="Bag3",TOGGLEBAG4="Bag4",TOGGLEKEYRING="Keys"}) do
            for _,key in ipairs({GetBindingKey(binding)}) do
                SetOverrideBindingClick(bagKeys,false,key,"EchoLedgerBagKey",mouse)
            end
        end
    end
end
function UI.alignDroppedMenu()
    if db.hud.shortcuts.align and not locked() then menu(true) end
end
function UI.updateExtras(force)
    if locked() then UI.pending=true;return end
    local ok,err=pcall(menu,force)
    if not ok then
        UI.menuActive=false;UI.menuTargets={}
        for _,tile in pairs(tiles) do tile:Hide();tile.hit:Hide() end
        report("Menu buttons",err)
    end
    if tiles[12] then local free=capacity();tiles[12].count:SetText(gold..free) end
    local enabled=db.hud.inventory.enabled
    if force or UI.rebindBags then
        UI.rebindBags=false
        local bound,problem=pcall(bindBags,enabled)
        if not bound then report("Bag shortcuts",problem) end
    end
    if enabled and GetContainerItemInfo then
        -- Other addons can auto-open their inventory at merchants or banks.
        -- Never borrow their frames, children or layout. Leave bank windows alone.
        for i=1,2 do
            local other=_G["DragonUI_BagsterFrame"..i]
            if other and not other.isBank and other.itemFrame and other:IsShown() then
                if HideUIPanel then HideUIPanel(other) else other:Hide() end
                if not bags or not bags:IsShown() then UI.toggleBags(-1,true) end
            end
        end
    end
    if force then UI.refreshBags() end
end
end
-- Preserve the actual minimap, its tracking pins, mouse handlers and zoom.
do
    local corners={"BOTTOMLEFT","BOTTOMRIGHT","TOPLEFT","TOPRIGHT"}
    local saved
    function UI.finderEye(reset)
        if locked() then return end
        local eye=MiniMapLFGFrame
        local anchor=not reset and UI.mapState and corners[db.hud.dungeons.eye]
        if saved and (not anchor or eye~=saved.frame) then
            local o=saved.frame
            o:ClearAllPoints();o:SetParent(saved.parent);o:SetFrameStrata(saved.strata);o:SetFrameLevel(saved.level)
            for _,p in ipairs(saved.points) do o:SetPoint(unpack(p)) end
            saved=nil
        end
        if not anchor or not eye or not eye.GetNumPoints or not eye:GetParent() then return end
        local m=UI.widgets.map
        local x,y=anchor:find("LEFT") and 4 or -4,anchor:find("TOP") and -4 or 4
        if not saved then
            saved={frame=eye,parent=eye:GetParent(),points={},strata=eye:GetFrameStrata(),level=eye:GetFrameLevel()}
            for i=1,eye:GetNumPoints() do saved.points[i]={eye:GetPoint(i)} end
        else
            local a,r,b,dx,dy=eye:GetPoint(1)
            if a==anchor and r==Minimap and b==a and dx==x and dy==y and eye:GetParent()==m then return end
        end
        eye:ClearAllPoints();eye:SetParent(m);eye:SetFrameStrata(m:GetFrameStrata());eye:SetFrameLevel(m:GetFrameLevel()+5)
        eye:SetPoint(anchor,Minimap,anchor,x,y)
    end
end
-- Instance objectives arrive as snapshots, including an explicit hidden snapshot.
do
    local panel,data,subscribed,request,parked,holder
    -- Same currency textures as ProjectEbonhold.InstanceTracker.
    local art={"Interface\\Icons\\inv_10_jewelcrafting3_soulcage_frost","Interface\\Icons\\inv_112_arcane_orb"}
    local names={"Soul Shards","Orbs of Lost Memories"}
    local function leaveReward(b)
        if b.tip and b.tip.owner==b then b.tip.owner=nil;b.tip:Hide() end
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    local function rewardHover(b)
        if b.itemID and GameTooltip.SetHyperlink then
            GameTooltip:SetOwner(b,"ANCHOR_LEFT")
            local ok=pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..b.itemID)
            if ok and (not GameTooltip.NumLines or GameTooltip:NumLines()>0) then
                GameTooltip:Show();return
            end
            GameTooltip:Hide()
        end
        local tip=b.tip
        tip.owner=b;tip.title:SetText(b.title);tip.detail:SetText(b.detail)
        tip:ClearAllPoints();tip:SetPoint("BOTTOM",b,"TOP",0,5);tip:Show()
    end
    local function rewardCell(f)
        local b=CreateFrame("Frame",nil,f)
        b:EnableMouse(true);b.tip=f.rewardTip
        b.icon=rect(b,0,1,20,20,1,1,1);b.icon:SetDrawLayer("ARTWORK")
        b.label=text(b,25,2,70,"LEFT","GameFontNormal")
        b:SetScript("OnEnter",rewardHover);b:SetScript("OnLeave",leaveReward)
        b:SetScript("OnHide",leaveReward)
        return b
    end
    local function cell(b,x,y,w,icon,label,title,detail,id)
        b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",x,y);b:SetSize(w,22)
        b.icon:SetTexture(icon);b.label:SetWidth(w-25);b.label:SetText(label)
        b.title=title;b.detail=detail;b.itemID=id;b:Show()
        if b.tip.owner==b or GameTooltip:IsOwned(b) then rewardHover(b) end
    end
    local function cacheReward(f)
        local b=f.cache
        local id=b.itemID
        local info=GetItemInfo and {GetItemInfo(id)} or {}
        local texture=info[10] or (GetItemIcon and GetItemIcon(id))
        local level=b.ilvl>0 and "  i"..b.ilvl or ""
        local title=info[1] or "Dungeon cache"
        cell(b,8,29,f:GetWidth()-16,texture or "Interface\\Icons\\INV_Crate_03",
            gold..title..level,gold..title,"Item #"..id..level,id)
        if info[1] and texture then b.retries=0 end
    end
    local sample={name="Gnomeregan",soulShards=8,orbs=3,bosses={
        {name="Grubbis",dead=true,looted=true},{name="Viscous Fallout",dead=true},
        {name="Electrocutioner 6000"},{name="Crowd Pummeler 9-60"},{name="Mekgineer Thermaplugg"}}}
    local function release()
        if parked and not locked() then
            if parked.f:GetParent()==holder then parked.f:SetParent(parked.parent) end
            parked=nil
        end
    end
    -- The built-in tracker can be collapsed or localized. Identify its
    -- frame through the module rather than inspecting every HUD child.
    local function findNative()
        local tracker=ProjectEbonhold and ProjectEbonhold.InstanceTracker
        local f=tracker and tracker.GetFrame and tracker.GetFrame() or ProjectEbonholdInstanceTracker
        if f and f.GetParent and f:GetParent() and f.SetParent and
            not (f.IsProtected and f:IsProtected()) then return f end
    end
    local function build()
        local f=frame("EchoLedgerDungeonProgress")
        f.rows={};f:EnableMouse(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function()
            if not f.linked and not locked() then UI.remember();f.dragging=true;f:StartMoving() end
        end)
        f:SetScript("OnDragStop",function()
            if not f.dragging then return end
            f:StopMovingOrSizing();f.dragging=nil;pos(f);place(f)
        end)
        f:SetScript("OnMouseUp",function(_,key)
            if key=="RightButton" and not locked() then UI.openPage("Dungeons") end
        end)
        fill(f,.026,.043,.066,.96);f.header=rect(f,0,0,260,24,.065,.105,.15)
        f.title=text(f,8,3,179,"LEFT","GameFontNormal")
        f.count=text(f,187,3,44,"RIGHT","GameFontNormal")
        f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-29,-3)
        f.mini=button(f,2,1,24,function()
            UI.remember();f.cfg.collapsed=not f.cfg.collapsed;UI.drawRun()
        end,true)
        f.track=rect(f,0,24,260,3,.12,.20,.27)
        f.progress=rect(f,0,24,1,3,.27,.87,.72)
        local tip=CreateFrame("Frame",nil,f)
        tip:Hide();tip:SetFrameStrata("TOOLTIP");tip:SetSize(224,49);tip:SetClampedToScreen(true)
        tip:EnableMouse(false);fill(tip,.025,.048,.075,.99);rect(tip,0,0,224,2,.34,.81,.93)
        tip.title=text(tip,9,6,206,"LEFT","GameFontNormal")
        tip.detail=text(tip,9,25,206)
        f.rewardTip=tip
        f.loot=text(f,0,0,246,"LEFT")
        f.loot:ClearAllPoints();f.loot:SetPoint("BOTTOMLEFT",8,5)
        f.shards=rewardCell(f);f.orbs=rewardCell(f);f.cache=rewardCell(f)
        return f
    end
    -- Reuse one non-interactive preview. Mouse wheel stays on the boss row.
    local drops
    local perPage=10
    local quality={[0]="|cffaaaaaa","|cfff5f8ff","|cff67ee68","|cff6ab1ff","|cffc68bff","|cffffa04b","|cffffdc80","|cffffdc80"}
    local function lootKey(name)
        return (name:lower():gsub("[^a-z0-9]",""))
    end
    -- The installed Adventure Journal may vary drops by Torment and
    -- realm release. Read its data without opening it or changing filters.
    local function patchAllows(condition,release)
        if not condition or not release then return true end
        local neg,op,n=condition:match("^(!?)(%d+):(%d+)$")
        if not op then return true end
        local current,threshold=release-1,tonumber(n)
        local match=({["0"]=current==threshold,["1"]=current>threshold,["2"]=current<threshold,
                      ["3"]=current>=threshold,["4"]=current<=threshold})[op]
        return match==nil or match~=(neg=="!")
    end
    local function journalDrops(b)
        local journal=ProjectEbonhold and ProjectEbonhold.JournalData
        if not journal or not journal.items then return end
        local zone,name=lootKey(b.instance),lootKey(b.boss)
        local list=b.raid and journal.raids or journal.dungeons
        local boss
        for _,instance in ipairs(list or {}) do
            if lootKey(instance.name)==zone then
                for _,entry in ipairs(instance.bosses) do
                    if lootKey(entry.name)==name then boss=entry;break end
                end
                if boss then break end
            end
        end
        if not boss or not boss.loot or #boss.loot==0 then return end
        local finder=ProjectEbonhold.RaidFinder
        local release=finder and finder.GetRelease and finder.GetRelease()
        local level=clamp(b.torment or 0,0,10)
        local seen,items={},{}
        for _,row in ipairs(boss.loot) do
            local id,drop=row[1],row[2]
            if type(drop)=="table" then drop=drop[level+1] end
            local item=journal.items[id]
            if item and drop and not seen[id] and patchAllows(row[3],release) then
                seen[id]=true
                items[#items+1]={name=item[1],quality=item[2],itemID=id,
                    chance=type(drop)=="number" and drop.."%" or tostring(drop)}
            end
        end
        return items
    end
    local function createDrops()
        local t=CreateFrame("Frame",nil,UIParent)
        t:Hide();t:SetFrameStrata("TOOLTIP");t:SetClampedToScreen(true);t:EnableMouse(false)
        fill(t,.021,.036,.056,.99);rect(t,0,0,392,27,.055,.103,.154)
        rect(t,0,26,392,1,.29,.80,.89)
        t.title=text(t,9,4,311,"LEFT","GameFontNormal")
        text(t,320,4,62,"RIGHT"):SetText(muted.."Chance")
        t.footer=text(t,0,0,374,"LEFT")
        t.footer:ClearAllPoints();t.footer:SetPoint("BOTTOMLEFT",9,4)
        t.rows={}
        for i=1,perPage do
            local y=30+(i-1)*23
            if i%2==0 then rect(t,0,y,392,23,.042,.071,.104) end
            local icon=rect(t,9,y+2,19,19,1,1,1);icon:SetDrawLayer("ARTWORK")
            local label=text(t,35,y+2,288)
            UI.fonts[label]=nil
            t.rows[i]={icon=icon,label=label,chance=text(t,324,y+2,58,"RIGHT")}
        end
        return t
    end
    local function drawDrops(t)
        local n=#t.items
        local first=(t.page-1)*perPage
        t:SetSize(392,56+math.min(perPage,n-first)*23)
        for i,row in ipairs(t.rows) do
            local item=t.items[first+i]
            show(row.icon,item);show(row.label,item);show(row.chance,item)
            if item then
                if item.itemID and not item.texture and GetItemIcon then
                    local ok,icon=pcall(GetItemIcon,item.itemID)
                    if ok then item.texture=icon end
                end
                row.icon:SetTexture(item.texture or "Interface\\Icons\\"..(item.icon or "INV_Misc_Bag_08"))
                row.label:SetFont(fontRoot.."consola.ttf",clamp(math.floor(470/#item.name),10,13),"")
                row.label:SetText((quality[item.quality] or muted)..item.name)
                row.chance:SetText(gold..item.chance)
            end
        end
        local note=n==0 and "No drops listed for this encounter" or
            n.." possible drops"..(t.pages>1 and "    Scroll   "..t.page.."/"..t.pages or "")
        t.footer:SetText(muted..note.."    "..t.source)
    end
    local function hideDrops(b)
        if drops and drops.owner==b then
            drops:Hide();drops.owner=nil;drops.items=nil
        end
        b.wash:Hide()
    end
    local function bossHover(b)
        if not b.boss then return end
        drops=drops or createDrops()
        local t=drops
        if t.owner then hideDrops(t.owner) end
        panel.dropPreview=t;t.owner=b;t.page=1
        t.shift=not not UI.buttonHelp()
        local ok,items
        if not t.shift then ok,items=pcall(journalDrops,b) end
        if ok and items then
            t.items=items;t.source="Journal  "..((b.torment or 0)>0 and "T"..b.torment or "Normal")
        else
            t.items={};t.source="Ebonhold DB"
            local k=lootKey(b.boss)
            local dbLoot=EchoLedgerBossDrops or {}
            local packed=dbLoot[k] or dbLoot[k..":"..lootKey(b.instance)] or ""
            for q,icon,name,chance in packed:gmatch("(%d)~([^~]+)~([^~]+)~([^;]+)") do
                t.items[#t.items+1]={quality=tonumber(q),icon=icon,name=name,chance=chance.."%"}
            end
        end
        t.pages=math.max(1,math.ceil(#t.items/perPage))
        t.title:SetText(mint..b.boss);drawDrops(t)
        t:ClearAllPoints()
        local left=b.GetLeft and b:GetLeft()
        if left and left*b:GetEffectiveScale()/UIParent:GetEffectiveScale()<405 then
            t:SetPoint("TOPLEFT",b,"TOPRIGHT",10,5)
        else t:SetPoint("TOPRIGHT",b,"TOPLEFT",-10,5) end
        b.wash:Show();t:Show()
    end
    function UI.dropModifier()
        if drops and drops.owner and drops.shift~=(not not UI.buttonHelp()) then
            bossHover(drops.owner)
        end
    end
    local function bossHit(f,y)
        local b=CreateFrame("Frame",nil,f)
        b:SetPoint("TOPLEFT",4,-y);b:SetHeight(19)
        b:EnableMouse(true);b:EnableMouseWheel(true)
        b.wash=fill(b,.29,.76,.98,.14);b.wash:Hide()
        b:SetScript("OnEnter",bossHover)
        b:SetScript("OnLeave",hideDrops);b:SetScript("OnHide",hideDrops)
        b:SetScript("OnMouseWheel",function(self,d)
            if drops and drops.owner==self and drops.pages>1 then
                local p=clamp(drops.page+(d<0 and 1 or -1),1,drops.pages)
                if p~=drops.page then drops.page=p;drawDrops(drops) end
            end
        end)
        return b
    end
    local function useQuestSlot(q,active)
        if not q or not q.cfg or (not not q.runSlot)==active then return end
        q.runSlot=active
        if active then q:Hide()
        elseif not q.cfg.hidden then
            q.due=0
            drawWidget("quests",q,GetTime())
        end
    end
    function UI.drawRun()
        local c=db.hud.dungeons.tracker
        local demo=UI.saved and UI.runPreview and not data
        local v=data or demo and sample
        local q=UI.widgets.quests
        if not c.enabled or not v or not (db.hud.replace or demo) then
            if drops and drops.owner then hideDrops(drops.owner) end
            if panel then panel:Hide() end
            useQuestSlot(q,false)
            release();return
        end
        panel=panel or build()
        local f=panel
        f.cfg=c
        local linked=c.questSlot and q and q.cfg and not q.cfg.hidden and not q.cfg.ghost or false
        f.linked=linked
        local width=linked and math.max(210,q.cfg.width) or 260
        f.header:SetWidth(width);f.track:SetWidth(width);f.title:SetWidth(width-81)
        f.loot:SetWidth(width-14)
        local n,done=#v.bosses,0
        local rows=not c.collapsed
        for i,b in ipairs(v.bosses) do
            if b.dead then done=done+1 end
            if rows then
                local row=f.rows[i]
                if not row then
                    local y=30+(i-1)*19
                    row={name=text(f,8,y,195),state=text(f,205,y,48,"RIGHT"),hit=bossHit(f,y)}
                    row.state:ClearAllPoints();row.state:SetPoint("TOPRIGHT",-7,-y)
                    f.rows[i]=row
                end
                local hit=row.hit
                if hit.boss~=b.name or hit.instance~=v.name or hit.raid~=v.raid or hit.torment~=v.torment then
                    hit.boss=b.name;hit.instance=v.name;hit.raid=v.raid;hit.torment=v.torment
                    if drops and drops.owner==hit then bossHover(hit) end
                end
                hit:SetWidth(width-62)
                row.name:SetWidth(width-65)
                row.name:SetText((b.dead and muted or "|cffe6f4ff")..b.name)
                row.state:SetText(b.looted and muted.."Looted" or b.dead and mint.."Down" or gold.."Alive")
            end
        end
        for i,row in ipairs(f.rows) do
            local visible=rows and i<=n
            if not visible then hideDrops(row.hit) end
            show(row.name,visible);show(row.state,visible);show(row.hit,visible)
        end
        f.title:SetText(mint..(v.name~="" and v.name or "Bosses"))
        f.count:SetText((done==n and mint or gold)..done.."/"..n)
        f.progress:SetWidth(math.max(1,width*done/n));show(f.progress,done>0)
        caption(f.mini,rows and "-" or "+","Toggle boss list",linked and "Follows Quests. Right-click the header for settings." or "Drag the header to move. Right-click for settings.")
        local rewards=c.rewards
        local cache=rewards and (v.cacheItem or 0)>0
        local currencies=rewards and not v.alreadyPaid
        f:SetSize(width,(rows and 34+19*n or 27)+(rewards and 28 or 0)+(cache and 25 or 0))
        show(f.loot,rewards and (v.alreadyPaid or width>=268))
        if not currencies then f.shards:Hide();f.orbs:Hide() end
        if rewards then
            f.loot:SetText(v.alreadyPaid and muted.."Rewards claimed" or gold.."Rewards")
            if currencies then
                local x=width>=268 and 72 or 8
                local w=(width-x-6)/2
                local function currency(b,i,left,tint,short,amount)
                    local label=(w>=98 and amount<1000 and short.." " or "")..number(amount)
                    cell(b,left,3,w,art[i],tint..label,tint..names[i],(demo and "Preview" or "Dungeon reward").."   x"..amount)
                end
                currency(f.shards,1,x,"|cff81d8ff","Shards",v.soulShards or 0)
                currency(f.orbs,2,x+w,"|cffd1a2ff","Orbs",v.orbs or 0)
            end
        end
        if cache then
            f.cache.itemID=v.cacheItem;f.cache.ilvl=v.cacheItemLevel or 0;f.cache.retries=6
            cacheReward(f)
        else f.cache.retries=0;f.cache:Hide() end
        if linked then
            f:SetScale(q:GetScale()*c.scale)
            f:ClearAllPoints();f:SetPoint("TOPRIGHT",q,"TOPRIGHT",0,0)
        elseif not f.dragging then place(f) end
        useQuestSlot(q,linked)
        UI.previewTag(f,demo);f:Show()
    end
    local function receive(v)
        if v and not v.hidden and IsInInstance and IsInInstance()==false then return end
        request=nil
        data=nil;UI.bossNames=nil
        if v and not v.hidden and v.bosses and #v.bosses>0 then
            data=v;UI.bossNames={}
            for _,b in ipairs(v.bosses) do
                local name=b.name:match("^%s*(.-)%s*$")
                if name~="" then UI.bossNames[name]=true end
            end
        end
        UI.drawRun()
    end
    function UI.watchRun(reset)
        if reset then receive(nil);request={due=0,tries=0} end
        local d=EbonAPI and EbonAPI.Decoders
        if not subscribed and d and d.subscribe then
            local ok,result=pcall(d.subscribe,1293,receive)
            subscribed=ok and result
            if subscribed and not data then request={due=0,tries=0} end
        end
    end
    function UI.runTick()
        if not subscribed and EbonAPI and EbonAPI.Decoders then UI.watchRun() end
        if request and subscribed and GetTime()>=request.due then
            local action=EbonAPI and EbonAPI.Actions and EbonAPI.Actions.RequestInstanceTracker
            if not IsInInstance or not IsInInstance() then
                request=nil
            elseif action then
                -- Schedule first because the decoder can respond synchronously.
                request.tries=request.tries+1
                request.due=GetTime()+5*request.tries
                if request.tries>=3 then request=nil end
                pcall(action)
            end
        end
        if data and panel and panel:IsShown() and (panel.cache.retries or 0)>0 then
            panel.cache.retries=panel.cache.retries-1;cacheReward(panel)
        end
        if locked() then return end
        UI.finderEye()
        if not data or not panel or not panel:IsShown() then release();return end
        if not parked then
            local ok,f=pcall(findNative)
            if ok and f then
                if not holder then holder=CreateFrame("Frame",nil,UIParent);holder:Hide() end
                parked={f=f,parent=f:GetParent()};f:SetParent(holder)
            end
        end
    end
end
function UI.releaseMap()
    UI.finderEye(true)
    local s=UI.mapState
    if not s then return end
    local m=s.frame
    m:ClearAllPoints();m:SetParent(s.parent);m:SetScale(s.scale);m:SetSize(s.w,s.h)
    m:SetFrameStrata(s.strata);m:SetFrameLevel(s.level)
    for _,p in ipairs(s.points) do m:SetPoint(unpack(p)) end
    if s.mask and m.SetMaskTexture then m:SetMaskTexture(s.mask) end
    UI.mapState=nil
end
function UI.mountMap(f)
    local m,c=Minimap,f.cfg
    if not m or not m.GetNumPoints or not m.GetParent or not m:GetParent() then return end
    if not UI.mapState then
        local mod=DragonUI and DragonUI.MinimapModule
        local s={frame=m,parent=m:GetParent(),points={},scale=m:GetScale(),w=m:GetWidth(),h=m:GetHeight(),
            strata=m:GetFrameStrata(),level=m:GetFrameLevel(),mask=m.GetMaskTexture and m:GetMaskTexture()
                or mod and mod.activeMask or "Textures\\MinimapMask"}
        for i=1,m:GetNumPoints() do s.points[i]={m:GetPoint(i)} end
        UI.mapState=s
    end
    m:ClearAllPoints();m:SetParent(f);m:SetScale(1);m:SetSize(c.size,c.size)
    m:SetFrameStrata(f:GetFrameStrata());m:SetFrameLevel(f:GetFrameLevel()+1)
    m:SetPoint("TOPLEFT",f,"TOPLEFT",3,-f.inset)
    UI.finderEye()
    if m.SetMaskTexture then m:SetMaskTexture(c.shape==1 and "Interface\\Buttons\\WHITE8X8" or "Textures\\MinimapMask") end
end
function UI.worldBuild(key)
    local f=base(key)
    f:SetFrameStrata("MEDIUM")
    f.band=rect(f,0,0,200,23,.06,.12,.17,.98)
    f.title=text(f,7,2,170,"LEFT","GameFontNormal")
    f.detail=text(f,0,0,180,"CENTER")
    f.detail:ClearAllPoints();f.detail:SetPoint("BOTTOM",0,2)
    if key=="map" then
        f.time=text(f,0,0,48,"RIGHT");f.time:ClearAllPoints();f.time:SetPoint("TOPRIGHT",-6,-2)
        f.cover=CreateFrame("Frame",nil,f);f.cover:SetAllPoints(f);f.cover:EnableMouse(true)
        f.cover:SetFrameLevel(f:GetFrameLevel()+8);f.cover:RegisterForDrag("LeftButton")
        UI.bindSelect(f.cover,key)
        f.cover:SetScript("OnDragStart",function() UI.startMove(f) end)
        f.cover:SetScript("OnDragStop",function() UI.finishMove(f) end)
        f.cover:EnableMouseWheel(true)
        f.cover:SetScript("OnMouseWheel",function(_,d)
            if locked() then return end
            UI.remember();f.cfg.size=clamp(f.cfg.size+8*d,100,360)
            UI.worldLayout(f);UI.surface(f,"map");UI.layoutRun();UI.sync()
        end)
    else
        f.funds={}
        for i,art in ipairs({"inv_soulash","inv_10_jewelcrafting3_soulcage_frost"}) do
            local cell=CreateFrame("Frame",nil,f)
            f.funds[i]=cell;cell:EnableMouse(false)
            cell.bg=fill(cell,.048,.083,.12,.92)
            cell.icon=rect(cell,0,0,24,24,1,1,1)
            cell.icon:SetDrawLayer("ARTWORK");cell.icon:SetTexture("Interface\\Icons\\"..art)
            if cell.icon.SetTexCoord then cell.icon:SetTexCoord(.07,.93,.07,.93) end
            cell.caption=text(cell,0,0,80)
            cell.value=text(cell,0,0,80,"LEFT","GameFontNormal")
        end
        f.bonusText=text(f,0,0,100,"RIGHT")
        f.coins=text(f,0,0,200,"CENTER","GameFontNormal")
        f:SetScript("OnEnter",function()
            if UI.saved or UI.unlocked then return end
            GameTooltip:SetOwner(f,"ANCHOR_TOP")
            GameTooltip:SetText(f.title:GetText() or "Torment")
            if f.cfg.ash then GameTooltip:AddLine("Soul Ash   "..(f.funds[1].full or "—")) end
            if f.cfg.shards then GameTooltip:AddLine("Soul Shards   "..(f.funds[2].full or "—")) end
            if f.cfg.coins and f.coins.full then GameTooltip:AddLine("Money   "..f.coins.full) end
            if f.cfg.rez then GameTooltip:AddLine(f.count:GetText() or "") end
            if f.cfg.bonus then
                GameTooltip:AddLine(f.detail:GetText() or "")
                if (f.bonusText:GetText() or "")~="" then GameTooltip:AddLine(f.bonusText:GetText()) end
            end
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave",function() if GameTooltip:IsOwned(f) then GameTooltip:Hide() end end)
        f.accent=rect(f,0,0,3,23,.4,.9,.8);f.accent:SetDrawLayer("BORDER")
        f.count=text(f,0,0,66,"RIGHT");f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-7,-2)
        f.track=rect(f,6,50,180,5,.11,.17,.24,1)
        f.fill=rect(f,6,50,1,5,.25,.8,.67,1);f.fill:SetDrawLayer("BORDER")
        f.percent=text(f,0,0,100,"CENTER","GameFontNormal")
        local function action(label,x,fn)
            local b=button(f,x,0,68,function()
                if not (UI.saved or UI.unlocked or locked()) then fn() end
            end)
            b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",x,4)
            fill(b,.055,.098,.15,.96);caption(b,"|cffbad8ed"..label,label)
            return b
        end
        f.tier=action("Torment",5,function()
            if ProjectEbonhold and ProjectEbonhold.ToggleHardmodeFrame then ProjectEbonhold.ToggleHardmodeFrame()
            elseif ProjectEbonholdPlayerRunFrame and ProjectEbonholdPlayerRunFrame.hardmodeButton then ProjectEbonholdPlayerRunFrame.hardmodeButton:Click() end
        end)
        f.echoes=action("Echoes",79,function()
            local p=ProjectEbonhold and ProjectEbonhold.PlayerRunUI
            if p and p.ToggleEmpowerment then p.ToggleEmpowerment() end
        end)
        f.eye=action("Reaper",153,function()
            local r=ProjectEbonhold and ProjectEbonhold.Reaper
            if r and r.AskSummon then r.AskSummon() end
        end)
    end
end
function UI.layoutRun(deferDraw)
    local f,map=UI.widgets.run,UI.widgets.map
    local c=f.cfg
    local width=c.width
    if c.dock and not map.cfg.hidden and UI.mapState then
        -- Both panels are children of UIParent. Fit in screen units, keeping
        -- enough local space for the five balances even on a small map.
        local span=map:GetWidth()*map:GetScale()
        local scale=math.min(c.scale or 1,span/226)
        width=span/scale
        f:SetScale(scale)
        f:ClearAllPoints();f:SetPoint("TOP",map,"BOTTOM",0,0)
    else
        place(f)
    end
    UI.worldLayout(f,width)
    UI.surface(f,"run")
    if not deferDraw and not c.hidden then UI.drawWorld(f,GetTime()) end
end
function UI.worldLayout(f,fitWidth)
    local c=f.cfg
    local map=f.key=="map"
    local a=palette[c.accent]
    local width=map and c.size+6 or fitWidth or c.width
    local mini=UI.minimal(c)
    local bar=not mini and (not map or c.zone or c.clock)
    f.band:SetWidth(width);show(f.band,bar)
    show(f.title,not map or (bar and c.zone))
    f.title:SetWidth(width-(map and (c.clock and 60 or 14) or c.rez and 78 or 14))
    f.detail:SetWidth(width-12)
    panelFont(f.title,c,c.fontSize,true);panelFont(f.detail,c,c.fontSize,false)
    if map then
        f.inset=bar and 23 or 3
        f:SetSize(width,c.size+f.inset+(c.coords and 22 or 3))
        show(f.time,bar and c.clock);show(f.detail,c.coords)
        show(f.cover,UI.saved or UI.unlocked)
        if not locked() then
            if c.hidden then UI.releaseMap()
            else
                local ok,err=pcall(UI.mountMap,f)
                if not ok then UI.releaseMap();report("Minimap",err) end
            end
        else UI.pending=true end
    else
        local strip=c.compact and (c.ash or c.shards or c.coins)
        local controls=c.buttons and not mini and not strip
        local top=not strip and c.gauge and c.barHeight+2 or 0
        local barHeight=strip and math.max(13,c.barHeight) or c.barHeight
        f.strip=strip
        show(f.percent,strip and c.gauge)
        if strip and c.gauge then
            f.percent:ClearAllPoints();f.percent:SetPoint("TOPLEFT",2,-24);f.percent:SetSize(width-4,barHeight)
            panelFont(f.percent,c,math.min(13,barHeight-2),true)
        end
        local head=23
        local y=strip and top+1 or top+head+4
        show(f.title,not strip);show(f.band,not mini and not strip)
        f:EnableMouse(strip or UI.saved~=nil or UI.unlocked)
        for _,t in ipairs({f.track,f.fill}) do
            t:ClearAllPoints();t:SetPoint("TOPLEFT",2,strip and -24 or -1);t:SetSize(width-4,barHeight)
        end
        show(f.track,c.gauge);f.fill:Hide()
        f.band:ClearAllPoints();f.band:SetPoint("TOPLEFT",0,-top);f.band:SetHeight(head)
        f.accent:ClearAllPoints();f.accent:SetPoint("TOPLEFT",0,-top);f.accent:SetHeight(head)
        f.title:ClearAllPoints();f.title:SetPoint("TOPLEFT",7,-top);f.title:SetHeight(head)
        f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-7,-top);f.count:SetHeight(head)
        show(f.count,c.rez and not strip);show(f.accent,not mini and not strip)
        f.accent:SetTexture(a[3],a[4],a[5],1)
        panelFont(f.count,c,math.min(14,c.fontSize),false)
        local both=c.ash and c.shards
        local coins=strip and c.coins and (c.ash or c.shards) and math.floor(width*.46) or 0
        local span=width-coins
        local first=math.floor((span-16)*(strip and .59 or .56))
        local labels=c.labels and not mini and not strip
        local tall=labels and not c.compact
        local h=tall and math.max(41,c.fontSize+30) or (c.compact and 22 or 27)
        for i,cell in ipairs(f.funds) do
            local on=(i==1 and c.ash) or (i==2 and c.shards)
            show(cell,on)
            if on then
                local w=both and (i==1 and first or span-16-first) or span-12
                cell:ClearAllPoints();cell:SetPoint("TOPLEFT",both and i==2 and first+10 or 6,-y)
                cell:SetSize(w,h)
                local icon=strip and 14 or tall and 25 or 17
                cell.icon:ClearAllPoints();cell.icon:SetPoint("LEFT",strip and 1 or 5,0);cell.icon:SetSize(icon,icon)
                show(cell.bg,not mini and not strip)
                local x=icon+(strip and 3 or 10)
                show(cell.caption,labels)
                cell.caption:ClearAllPoints();cell.caption:SetPoint("TOPLEFT",x,tall and -2 or 0);cell.caption:SetHeight(tall and 15 or h)
                cell.caption:SetWidth(w-x-3)
                cell.caption:SetText((i==1 and a[2] or "|cff8bcaff")..(tall and (i==1 and "SOUL ASH" or "SHARDS") or (i==1 and "Ash" or "Sh")))
                panelFont(cell.caption,c,math.min(13,math.max(10,c.fontSize-2)),false)
                if labels and not tall then x=x+(i==1 and 25 or 18) end
                cell.room=w-x-(strip and 0 or 3);cell.lastRoom=nil
                cell.value:ClearAllPoints();cell.value:SetPoint("TOPLEFT",x,tall and -17 or 0)
                cell.value:SetSize(cell.room,tall and h-17 or h)
                cell.valueSize=strip and math.min(c.fontSize,math.floor(width/17)) or math.min(tall and 20 or 16,c.fontSize+(tall and 4 or 1))
            end
        end
        if not strip and (c.ash or c.shards) then y=y+h+5 end
        show(f.coins,c.coins)
        if c.coins then
            local line=strip and h or 22
            f.coins:ClearAllPoints();f.coins:SetPoint("TOPRIGHT",-6,-y)
            f.coins:SetSize(coins>0 and coins or width-12,line)
            f.coins.lastCash=nil

            if not strip then y=y+line end
        end
        f.detail:ClearAllPoints();f.detail:SetPoint("TOPLEFT",6,-y)
        f.detail:SetJustifyH("LEFT")
        f.bonusText:ClearAllPoints();f.bonusText:SetPoint("TOPRIGHT",-6,-y)
        panelFont(f.detail,c,math.min(13,c.fontSize),false)
        panelFont(f.bonusText,c,math.min(13,c.fontSize),false)
        show(f.detail,c.bonus and not strip);show(f.bonusText,c.bonus and not strip)
        if strip then y=y+h-2+(c.gauge and barHeight+2 or 0) elseif c.bonus then y=y+21 end
        local w=(width-16)/3
        for i,b in ipairs({f.tier,f.echoes,f.eye}) do
            b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",5+(i-1)*(w+3),4)
            b:SetWidth(w);b.label:SetWidth(w);show(b,controls)
            b:EnableMouse(not (UI.saved or UI.unlocked))
        end
        f:SetSize(width,y+(controls and 29 or 4))
    end
    for _,edge in ipairs(f.trim) do
        edge:SetTexture(a[3],a[4],a[5],.85);show(edge,c.border and not mini)
    end
    f.due=0
end
function UI.drawWorld(f,now)
    if f.due and now<f.due then return end
    f.due=now+.25
    local c=f.cfg
    local tint=palette[c.accent]
    if f.key=="map" then
        show(f,UI.mapState or UI.saved)
        UI.previewTag(f,c.ghost or not UI.mapState)
        f.title:SetText(tint[2]..(GetMinimapZoneText and GetMinimapZoneText() or "Minimap"))
        f.time:SetText(GetGameTime and ("%02d:%02d"):format(GetGameTime()) or "")
        local x,y
        if GetPlayerMapPosition then x,y=GetPlayerMapPosition("player") end
        f.detail:SetText(x and y and (x>0 or y>0) and ("%.1f   /   %.1f"):format(x*100,y*100) or "—")
        return
    end
    local src=ProjectEbonholdPlayerRunFrame
    local mock=UI.sample or c.ghost or (UI.saved and not (src and src.hardmodeTierText))
    show(f,UI.runReady or mock)
    UI.previewTag(f,mock)
    if not mock and (not src or not UI.runReady) then return end
    local function read(t) return t and t.GetText and t:GetText() or "" end
    local function balance(cell,v)
        if cell.last==v and cell.lastRoom==cell.room and cell.lastSize==cell.valueSize and cell.lastCompact==c.compact then return end
        cell.last,cell.lastRoom,cell.lastSize,cell.lastCompact=v,cell.room,cell.valueSize,c.compact
        local size=cell.valueSize
        local label,full="—","—"
        local amount=tonumber(v) or tonumber((tostring(v):gsub("[, ]","")))
        if amount then
            local room=math.floor(cell.room/(.57*size))
            if amount>=1000000 then room=math.max(room,math.floor(cell.room/(.62*9))) end
            label,full=UI.amount(amount,room)
        end
        cell.full=full
        size=math.max(9,math.min(size,math.floor(cell.room/(.62*#label))))
        panelFont(cell.value,c,size,true)
        cell.value:SetText(label)
    end
    local data=src and src.currentData or {}
    local ash=mock and 12822 or src.currentSoulPoints or data.soulPoints
    local shards=mock and 16 or src.currentSoulShards or data.soulShards
    if c.ash then balance(f.funds[1],ash) end
    if c.shards then balance(f.funds[2],shards) end
    if c.coins then
        local cash=mock and 864709 or (GetMoney and GetMoney() or 0)
        if f.coins.lastCash~=cash then
            f.coins.lastCash=cash
            local label,length,full=UI.cash(cash,math.floor(f.coins:GetWidth()/(9*.64)))
            f.coins.full=full
            local size=math.floor(f.coins:GetWidth()/(length*.64))
            panelFont(f.coins,c,math.max(9,math.min(size,c.fontSize,15)),true)
            f.coins:SetText(label)
        end
    end
    local tier=mock and "Torment IV" or read(src.hardmodeTierText)
    f.title:SetText(tier~="" and tier or "Torment")
    f.count:SetText(muted.."Rez |r"..(mock and "0" or read(src.freeRezText)))
    local pct=mock and .64 or clamp(tonumber(src.gaugeTarget) or 0,0,1)
    if f.strip and c.gauge then
        local value=not mock and src.gaugeTarget==nil and "—" or ("%d%%"):format(math.floor(pct*100+.5))
        if f.percent.last~=value then f.percent:SetText(value);f.percent.last=value end
    end
    show(f.fill,c.gauge and pct>0)
    if c.gauge and pct>0 then
        f.fill:SetWidth(math.max(1,(f:GetWidth()-4)*pct));paint(f.fill,tint[3],tint[4],tint[5],.95)
    end
    local status=mock and "+12%" or read(src.bracketSuggestedText):gsub("|T.-|t%s*","")
    local extra=mock and "+25%" or read(src.multiplierText)
    local catchup=mock and "" or read(src.catchupText)
    local function useful(s)
        local raw=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
        return raw~="" and raw~="+0%" and raw~="0%"
    end
    local bonus=useful(extra) and muted.."Ash |r"..extra or ""
    if useful(catchup) then bonus=bonus..muted.."  Catch-up |r"..catchup end
    local chars=#bonus:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    local right=math.min(f:GetWidth()-80,math.ceil(chars*math.min(13,c.fontSize)*.58)+3)
    panelFont(f.bonusText,c,math.max(9,math.min(13,c.fontSize,math.floor(right/(.58*math.max(1,chars))))),false)
    f.bonusText:SetWidth(right);f.bonusText:SetText(bonus)
    f.detail:SetWidth(f:GetWidth()-right-14)
    if status=="" or status:match("^%+[%d%.]+%%$") then
        local gain=useful(status) and ("  "..tint[2]..status.."|r") or ""
        status=muted.."Gauge |r"..math.floor(pct*100+.5).."%"..gain
    end
    f.detail:SetText(status)
end
do
local function counts()
    local n=GetNumRaidMembers and GetNumRaidMembers() or 0
    local p=GetNumPartyMembers and GetNumPartyMembers() or 0
    return n==0 and p>0 and p+1 or 0,n
end
local function token(key,i)
    if key=="raid" then return "raid"..i end
    return i==1 and "player" or "party"..(i-1)
end
local function enabled(c)
    return c.mode==2 or (c.mode==1 and db.hud.replace)
end
-- Finder reads client state only. Queue changes stay in the native UI.
do
    local panel
    local function readAPI(fn,...)
        if type(fn)~="function" then return nil end
        local ok,a,b,c,d,e,g,h,i,j,k,l,m,n=pcall(fn,...)
        if ok then return a,b,c,d,e,g,h,i,j,k,l,m,n end
    end
    function UI.nativeFinder()
        if locked() then say("Open the dungeon finder after combat.");return end
        if LFDParentFrame and LFDParentFrame:IsShown() then return end
        if ToggleLFDParentFrame and pcall(ToggleLFDParentFrame) then return end
        if LFDMicroButton and LFDMicroButton.Click and pcall(LFDMicroButton.Click,LFDMicroButton) then return end
        if LFDParentFrame and ShowUIPanel and pcall(ShowUIPanel,LFDParentFrame) then return end
        say("Dungeon finder unavailable. Try the game's Dungeon Finder key.")
    end
    function UI.dungeonClick(mouse)
        if mouse=="RightButton" then UI.toggleDungeons()
        else UI.nativeFinder() end
    end
    local modes={queued="Queued",proposal="Group found",rolecheck="Role check",listed="Listed",
        lfgparty="Dungeon group",abandonedInDungeon="In dungeon"}
    local function status(f)
        local mode=readAPI(GetLFGMode)
        local _,tank,heal,damage=readAPI(GetLFGRoles)
        local roles=(tank and "Tank " or "")..(heal and "Heal " or "")..(damage and "DPS" or "")
        local raid=readAPI(GetNumRaidMembers) or 0
        local size=raid>0 and raid or (readAPI(GetNumPartyMembers) or 0)+1
        local title=modes[mode] or mode or (GetLFGMode and "Not queued" or "Queue unknown")
        local name,kind,_,difficulty=readAPI(GetInstanceInfo)
        local info=(kind=="party" or kind=="raid") and ((name or "Instance").."  "..(difficulty or ""))
            or (roles~="" and "Roles  "..roles or "Choose roles in the game finder")
        if mode=="queued" then
            local ok,_,t,h,d,_,where,avg,_,_,_,wait,start=readAPI(GetLFGQueueStats)
            if ok then
                if type(start)=="number" then title=title.."  "..timeLabel(math.max(0,GetTime()-start)) end
                local eta=type(wait)=="number" and wait>=0 and wait or avg
                if type(eta)=="number" and eta>=0 then title=title.."   Est. "..timeLabel(eta) end
                if t and h and d then info=("Needed   %s tank   %s heal   %s DPS"):format(t,h,d)
                elseif where and where~="" then info=where end
            end
        elseif mode=="proposal" then info="Respond in the game's ready dialog"
        elseif mode=="rolecheck" then info="Confirm your role in the game finder" end
        f.status:SetText(mint..title)
        f.group:SetText(gold..(raid>0 and "Raid " or "Party ")..size)
        f.info:SetText(info)
        f.roles:SetText(muted..roles)
    end
    local function catalog(f)
        local list=readAPI(GetLFDChoiceOrder,{})
        if type(list)~="table" or #list==0 then list=LFDDungeonList or {} end
        local seen,rows={},{}
        local function add(id,random)
            if type(id)~="number" or id<=0 or seen[id] then return end
            local name,_,lo,hi,_,_,_,_,_,_,difficulty,_,desc=readAPI(GetLFGDungeonInfo,id)
            if not name or name=="" then return end
            seen[id]=true
            local level=tonumber(lo) or 0
            local cap=tonumber(hi) or 0
            local range=level>0 and ("Lv "..level..(cap>level and "-"..cap or cap==level and "" or "+")) or ""
            local label=random and "Random" or difficulty==2 and "Heroic" or "Dungeon"
            rows[#rows+1]={id=id,name=name,low=level,high=cap,range=range,label=label,desc=desc}
        end
        for i=1,readAPI(GetNumRandomDungeons) or 0 do add((readAPI(GetLFGRandomDungeonInfo,i)),true) end
        for _,id in ipairs(list) do add(id) end
        f.catalog=rows
    end
    local function locks()
        local rows={}
        for i=1,readAPI(GetNumSavedInstances) or 0 do
            local name,_,reset,difficulty,locked,extended,_,raid,maxPlayers,diff=readAPI(GetSavedInstanceInfo,i)
            if name and (locked or extended or locked==nil) then
                local sec=tonumber(reset) or 0
                rows[#rows+1]={name=name,low=sec,label=raid and "Raid" or "Dungeon",desc=diff or "",
                    range=sec>0 and ("%dh %02dm"):format(math.floor(sec/3600),math.floor(sec/60)%60) or "Expired"}
            end
        end
        return rows
    end
    local tabs={"Browse","Favorites","Lockouts"}
    local function renderList(f)
        local query=(f.search:GetText() or ""):lower()
        local saved=f.tab==3
        local level=readAPI(UnitLevel,"player") or 0
        local rows={}
        for _,v in ipairs(saved and locks() or f.catalog) do
            local fits=level<=0 or (level>=v.low and (v.high<=0 or level<=v.high))
            if (saved or ((not f.level or fits) and (f.tab==1 or f.pins[v.id])))
                and (v.name.." "..v.label):lower():find(query,1,true) then rows[#rows+1]=v end
        end
        table.sort(rows,function(a,b)
            if not saved and f.cfg.pins and f.pins[a.id]~=f.pins[b.id] then return f.pins[a.id]==true end
            if a.low~=b.low then return a.low<b.low end
            if a.name~=b.name then return a.name<b.name end
            return (a.id or 0)<(b.id or 0)
        end)
        f.pages=math.max(1,math.ceil(#rows/#f.rows))
        f.page=clamp(f.page,1,f.pages)
        f.count:SetText(("%d / %d   (%d)"):format(f.page,f.pages,#rows))
        f.empty:SetText(query~="" and "No matches" or saved and "No lockouts reported" or f.tab==2 and "Click a dungeon to save it here" or
            #f.catalog==0 and "Open Game finder, then refresh" or "Try turning off My level")
        show(f.empty,#rows==0)
        for i,b in ipairs(f.tabs) do caption(b,(i==f.tab and mint or muted)..tabs[i],tabs[i]);show(b.line,i==f.tab) end
        caption(f.filter,saved and "Reset in" or f.level and mint.."My level" or "All levels",saved and "Time until reset" or "Toggle level range filter")
        for i,b in ipairs(f.rows) do
            local v=rows[(f.page-1)*#f.rows+i]
            b.entry=v;show(b,v~=nil)
            if v then
                local starred=v.id and f.pins[v.id]
                b.tag:SetText(saved and muted.."ID" or starred and gold.."*" or muted.."+")
                b.name:SetText(v.name);b.kind:SetText(muted..v.label);b.range:SetText(gold..v.range)
                local hint=v.desc or ""
                if v.id then
                    local card=readAPI(EbonAPI and EbonAPI.ClientData and EbonAPI.ClientData.Dungeon,v.id)
                    local door=card and card.doors and card.doors[1]
                    if door and tonumber(door.x) and tonumber(door.y) then
                        local scale=tonumber(door.x)<=1 and tonumber(door.y)<=1 and 100 or 1
                        hint=hint..("\nEntrance   %s  %.1f, %.1f"):format(door.file or "",door.x*scale,door.y*scale)
                    end
                    hint=hint..(starred and "\nClick to remove from favorites" or "\nClick to favorite").."\nRight-click to open the game finder"
                end
                caption(b,"",v.name,hint)
            end
        end
    end
    local function build()
        local f=frame("EchoLedgerDungeons")
        f:Hide();f:SetFrameStrata("HIGH");f:EnableMouse(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function() f:StartMoving() end)
        f:SetScript("OnDragStop",function()
            f:StopMovingOrSizing();pos(f)
            if not locked() then UI.dockDrop(f,f.cfg);place(f);UI.followDocks() end
        end)
        fill(f,.026,.043,.066,.98);rect(f,0,0,404,28,.065,.105,.15);rect(f,0,27,404,1,.28,.8,.71)
        text(f,9,5,72,nil,"GameFontNormal"):SetText(mint.."DUNGEONS")
        f.group=text(f,82,5,65)
        f.status=text(f,12,35,290);f.roles=text(f,286,35,106,"RIGHT");f.info=text(f,12,56,380)
        local function btn(parent,x,y,w,label,fn,tip)
            local b=button(parent,x,y,w,fn);fill(b,.07,.124,.18,1);caption(b,label,tip or label);return b
        end
        local function finderMode(mode)
            if locked() then say("Change finder mode after combat.");return end
            local state=readAPI(GetLFGMode)
            if state and state~="" and state~="none" then say("Finish or leave the active finder session first.");return end
            if mode==1 and ((readAPI(GetNumPartyMembers) or 0)>0 or (readAPI(GetNumRaidMembers) or 0)>0) then
                say("Leave your group before choosing Solo.");return
            end
            local action=EbonAPI and EbonAPI.Actions and EbonAPI.Actions.SetFinderMode
            local result=readAPI(action,mode)
            if type(result)=="table" and result.sent then
                say((mode==1 and "Solo" or "Group").." requested. Check the mode before joining.")
            else
                say("Mode change unavailable. Select it in the game finder.")
            end
            UI.nativeFinder()
        end
        f.solo=btn(f,148,3,49,mint.."Solo",function() finderMode(1) end,"Request solo mode and open the finder")
        f.partyMode=btn(f,200,3,56,"Group",function() finderMode(0) end,"Restore group mode and open the finder")
        f.finder=btn(f,259,3,70,gold.."Finder",UI.nativeFinder,"Choose roles, difficulty and queue in the game")
        btn(f,367,3,30,"X",function() f:Hide() end,"Close")
        local body=CreateFrame("Frame",nil,f);f.body=body
        body:SetPoint("TOPLEFT",0,-83);body:SetSize(404,302)
        function f:collapse(small)
            self:SetSize(404,small and 82 or 385);show(body,not small)
            caption(self.mini,small and "+" or "-",small and "Expand" or "Keep status visible")
            if small then self.search:ClearFocus() end
        end
        f.mini=btn(f,332,3,31,"-",function() f:collapse(body:IsShown()) end)
        local function refresh()
            if f.tab==3 then readAPI(RequestRaidInfo) else catalog(f) end
            renderList(f)
        end
        f.tabs={}
        for i,label in ipairs(tabs) do
            local b=btn(body,10+(i-1)*129,0,126,label,function() f.tab=i;f.page=1;f.search:SetText("");refresh() end)
            b.line=rect(b,0,21,126,2,.28,.8,.71);b.line:SetDrawLayer("ARTWORK")
            f.tabs[i]=b
        end
        local q=CreateFrame("EditBox",nil,body);f.search=q
        q:SetPoint("TOPLEFT",10,-31);q:SetSize(255,22);q:SetAutoFocus(false);q:SetMaxLetters(42)
        q:SetFontObject(GameFontHighlight);q:SetTextInsets(7,6,0,0);fill(q,.059,.089,.125)
        local hint=text(q,7,2,235);hint:SetText(muted.."Search by name or type")
        q:SetScript("OnTextChanged",function() show(hint,(q:GetText() or "")=="");f.page=1;renderList(f) end)
        q:SetScript("OnEscapePressed",function() q:SetText("");q:ClearFocus() end)
        q:SetScript("OnEnterPressed",function() q:ClearFocus() end)
        f:SetScript("OnHide",function() q:ClearFocus() end)
        f.filter=btn(body,269,31,125,"",function() if f.tab~=3 then f.level=not f.level;f.page=1;renderList(f) end end)
        f.empty=text(body,10,140,384,"CENTER");f.rows={}
        for i=1,8 do
            local b=btn(body,10,60+(i-1)*25,384,"",function(self,mouse)
                local v=self.entry
                if not v or not v.id then return end
                if mouse=="RightButton" then UI.nativeFinder();return end
                f.pins[v.id]=not f.pins[v.id] or nil;renderList(f)
            end)
            b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b.tag=text(b,3,2,21,"CENTER");b.name=text(b,28,2,194);b.kind=text(b,225,2,68)
            b.range=text(b,294,2,83,"RIGHT");f.rows[i]=b
        end
        local function page(d) f.page=f.page+d;renderList(f) end
        body:EnableMouseWheel(true);body:SetScript("OnMouseWheel",function(_,d) page(d>0 and -1 or 1) end)
        btn(body,10,267,30,"<",function() page(-1) end,"Previous page")
        f.count=text(body,42,269,107,"CENTER")
        btn(body,151,267,30,">",function() page(1) end,"Next page")
        btn(body,191,267,92,"Refresh",refresh)
        btn(body,287,267,107,"Party & raid",function() f:Hide();UI.groupOpen=false;UI.toggleGroup() end)
        f:SetScript("OnUpdate",function(_,dt)
            f.elapsed=f.elapsed+dt
            if f.elapsed<1 then return end
            f.elapsed=0;status(f)
            if body:IsShown() and f.tab==3 then renderList(f) end
        end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerDungeons") end
        return f
    end
    function UI.toggleDungeons(force)
        if not force and panel and panel:IsShown() then panel:Hide();return end
        if UI.saved then say("Apply or cancel your layout first.");return end
        panel=panel or build()
        local f=panel
        f.cfg=db.hud.dungeons
        db.dungeonFavorites=db.dungeonFavorites or {}
        f.pins=db.dungeonFavorites
        f.elapsed=0;f.tab=1;f.page=1;f.level=f.cfg.level
        catalog(f);f.search:SetText("");f:collapse(not force and f.cfg.compact)
        place(f);status(f);renderList(f);f:Show();UI.followDocks()
    end
end
function UI.toggleGroup()
    UI.groupOpen=not UI.groupOpen
    UI.drawGroup(UI.widgets.group)
end
local function command(f,x,y,w,label,fn,tip)
    local b=button(f,x,y,w,function(_,mouse)
        if UI.saved or UI.unlocked then return end
        fn(mouse)
    end)
    fill(b,.065,.115,.16,.98);caption(b,label,tip or label)
    table.insert(f.controls,b)
    return b
end
local function friendList(f)
    local list={}
    if GetNumFriends and GetFriendInfo then
        for i=1,GetNumFriends() do
            local name,level,class,zone,online=GetFriendInfo(i)
            if name then list[#list+1]={name=name,level=level,class=class,online=online and true or false} end
        end
    end
    table.sort(list,function(a,b)
        if a.online~=b.online then return a.online end
        return a.name<b.name
    end)
    f.friends=list
end
local function grouped(name)
    local p,r=counts()
    for i=1,p+r do
        if UnitName(token(r>0 and "raid" or "party",i))==name then return true end
    end
end
local function invite(f,b)
    if not b.friend or not b.friend.online or not InviteUnit or grouped(b.friend.name) then return end
    local name=b.friend.name
    if (f.sent[name] or 0)>GetTime() then return end
    InviteUnit(name);f.sent[name]=GetTime()+8;f.friendsPainted=nil;UI.drawGroup(f)
end
local function manager(f)
    f:SetFrameStrata("HIGH");f.controls={};f.page=1
    f.title=text(f,10,6,157,"LEFT","GameFontNormal")
    command(f,266,4,26,"X",UI.toggleGroup,"Close group menu")
    command(f,8,32,140,"Invite target",function()
        if not (InviteUnit and UnitExists("target") and UnitIsPlayer("target")) or UnitIsUnit("target","player") then say("Target another player first.");return end
        InviteUnit(UnitName("target"))
    end)
    command(f,152,32,140,"Ready check",function()
        local p,r=counts()
        if DoReadyCheck and ((p>0 and IsPartyLeader and IsPartyLeader()) or (r>0 and ((IsRaidLeader and IsRaidLeader()) or (IsRaidOfficer and IsRaidOfficer())))) then DoReadyCheck()
        else say("Only a group leader or raid assistant can start a ready check.") end
    end)
    command(f,8,58,140,"Raid manager",function() ToggleFriendsFrame(5) end)
    command(f,152,58,140,"Convert to raid",function()
        local p=counts()
        if p>0 and IsPartyLeader and IsPartyLeader() and ConvertToRaid then ConvertToRaid()
        else say("You must lead a party to convert it.") end
    end)
    f.roster={}
    for i=1,5 do
        local b
        b=command(f,8,85+(i-1)*24,284,"",function() if f.showFriends then invite(f,b) elseif b.member then UI.playerMenu(b.member) end end,"Member options or invite friend")
        f.roster[i]=b
    end
    f.hint=text(f,10,123,280,"CENTER")
    f.hint:SetText(muted.."Target a player to invite them.")
    command(f,8,209,35,"<",function() f.page=math.max(1,f.page-1);UI.drawGroup(f) end,"Previous members")
    f.pages=text(f,46,211,65,"CENTER")
    command(f,114,209,35,">",function() f.page=f.page+1;UI.drawGroup(f) end,"Next members")
    command(f,153,209,64,"Frames",function() UI.openGroups() end,"Frame settings")
    f.sent={}
    f.friendTab=command(f,169,4,92,"Friends",function()
        f.showFriends=not f.showFriends;f.page=1;f.friends=nil
        if f.showFriends and ShowFriends then ShowFriends() end
        UI.drawGroup(f)
    end,"Switch between group and friends")
    f.dungeons=command(f,220,209,72,"Dungeons",function(mouse)
        UI.toggleGroup();UI.dungeonClick(mouse)
    end,"Game finder   /   Right-click for Ledger and Solo")
    f.dungeons:RegisterForClicks("LeftButtonUp","RightButtonUp")
end
function UI.buildGroups()
    for _,key in ipairs({"party","raid","group"}) do
        local f=base(key);f.groupPanel=true
        if key=="group" then manager(f)
        else
            f.cells={}
            -- Keep secure targets fixed at their full grid coordinates. Only
            -- the painted background contracts as members leave during combat.
            f.skin=CreateFrame("Frame",nil,f);f.skin:SetPoint("TOPLEFT");f.skin:EnableMouse(false)
            f.bg:Hide();f.skin.bg=fill(f.skin,.03,.047,.072,.95)
            for i=1,key=="party" and 5 or 40 do
                local row=CreateFrame("Frame",nil,f);f.cells[i]=row
                row:SetFrameLevel(f.skin:GetFrameLevel()+1)
                row.unit=token(key,i);row:EnableMouse(false)
                fill(row,.045,.072,.10,.95)
                row.hp=rect(row,0,0,1,1,0,0,0);row.hp:SetDrawLayer("BORDER")
                row.mp=rect(row,0,0,1,1,0,0,0);row.mp:SetDrawLayer("BORDER")
                row.mark=rect(row,0,0,3,1,1,.8,.24);row.mark:SetDrawLayer("ARTWORK")
                row.name=text(row,5,0,50);row.value=text(row,0,0,45,"RIGHT")
                if key=="party" then
                    row.powerText=text(row,5,0,50)
                    row.effects={};row.powerBack=rect(row,0,0,1,1,.025,.04,.07,.95)
                end
            end
        end
    end
end
local function partyLayout(row,c,w,h)
    local side=math.min(c.auraSize,h-2)
    local rows=math.min(2,math.floor(h/(side+2)))
    local columns=math.min(math.ceil(c.auraCount/rows),math.max(0,math.floor((w-106)/(side+2))))
    local count=(c.benefits or c.harmful) and math.min(c.auraCount,columns*rows) or 0
    row.limit=count;row.nextAura=0;row.auraUnit=nil
    row.span=w-(count>0 and columns*(side+2)+2 or 0)
    for i=1,math.max(#row.effects,count) do
        local b=row.effects[i]
        if not b then
            b=slot(row,i);row.effects[i]=b
            b.line=rect(b,0,0,1,2,1,1,1);b.line:SetDrawLayer("OVERLAY")
            b.line:ClearAllPoints();b.line:SetPoint("BOTTOMLEFT")
            b.time:ClearAllPoints();b.time:SetPoint("BOTTOM",0,1)
            b.note:ClearAllPoints();b.note:SetPoint("TOPRIGHT",0,1)
            if b.icon.SetTexCoord then b.icon:SetTexCoord(.07,.93,.07,.93) end
        end
        b:Hide();b.title=nil
        if i<=count then
            local x=(i-1)%columns
            local y=math.floor((i-1)/columns)
            b:SetSize(side,side);b:ClearAllPoints()
            b:SetPoint("TOPLEFT",row.span+3+x*(side+2),-1-y*(side+2))
            b.line:SetWidth(side)
            for _,label in ipairs({b.time,b.note}) do
                local sz=math.min(11,math.floor(side*.55))
                label:SetSize(side,sz+2);panelFont(label,c,sz,true)
            end
        end
    end
    local depth=c.power and math.min(c.resourceHeight,h-13) or 0
    row.mp:SetHeight(math.max(1,depth-1))
    row.powerBack:ClearAllPoints();row.powerBack:SetPoint("BOTTOMLEFT")
    row.powerBack:SetSize(row.span,math.max(1,depth));show(row.powerBack,c.power)
    row.powerText:ClearAllPoints();row.powerText:SetPoint("BOTTOMLEFT",5,0)
    row.powerText:SetSize(row.span-9,math.max(1,depth))
    panelFont(row.powerText,c,math.min(c.fontSize,math.max(9,depth-2)),true)
    return h-depth
end
local function partyEffects(row,c,demo,status,now)
    if row.limit==0 then return end
    local u=row.unit
    local guid=demo and "preview" or UnitGUID(u)
    if row.nextAura>now and row.auraUnit==guid and row.auraStatus==status then return end
    row.nextAura=now+.35;row.auraUnit=guid;row.auraStatus=status
    local used=0
    if not status then
        for pass=1,2 do
            local bad=pass==1
            local read=bad and UnitDebuff or UnitBuff
            if (bad and c.harmful or not bad and c.benefits) and (demo or read) then
                for index=1,row.limit-used do
                    local name,icon,n,ends,id,rank
                    if demo then
                        if bad and index>1 then break end
                        id=bad and 8050 or index==1 and 324 or 21562
                        name,rank,icon=GetSpellInfo(id)
                        name=name or "Preview";n=index==1 and not bad and 3 or 1;ends=now+6*index
                    else
                        local kind,duration,owner,steal,consolidate
                        name,rank,icon,n,kind,duration,ends,owner,steal,consolidate,id=read(u,index)
                    end
                    if not name then break end
                    used=used+1
                    local b=row.effects[used]
                    if b.title~=name or b.art~=icon or b.bad~=bad or b.id~=id then
                        b.title=name;b.bad=bad;b.art=icon;b.id=id
                        b.icon:SetTexture(UI.auraArt(icon,id,name))
                        b.line:SetTexture(bad and 1 or .18,bad and .24 or .92,bad and .22 or .68,1)
                        b:Show()
                    end
                    local stacks=n and n>1 and tostring(n) or ""
                    local timer=c.auraTimers and ends and ends>now and clockText(ends-now) or ""
                    if b:GetWidth()<20 and stacks~="" then timer="" end
                    if b.stackText~=stacks then b.note:SetText(stacks);b.stackText=stacks end
                    if b.timeText~=timer then b.time:SetText(timer);b.timeText=timer end
                end
            end
        end
    end
    for i=used+1,#row.effects do
        local b=row.effects[i]
        if b.title then b:Hide();b.title=nil end
    end
end
local function hit(row,parent)
    local u=row.unit
    local b=CreateFrame("Button",nil,parent,"SecureActionButtonTemplate")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetAttribute("unit",u);b:SetAttribute("type1","target")
    b:SetScript("PostClick",function(_,mouse)
        if mouse=="RightButton" and UnitExists(u) then UI.playerMenu(UnitName(u)) end
    end)
    b:SetScript("OnEnter",function(self)
        if UnitExists(u) and GameTooltip.SetUnit then
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetUnit(u)
            if row.effects then
                for _,b in ipairs(row.effects) do
                    if b.title then GameTooltip:AddLine((b.bad and "|cffff756e" or "|cff65ebbd")..b.title.."|r") end
                end
                GameTooltip:Show()
            end
        end
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return b
end
function UI.groupLayout(f,c)
    if f.key=="group" then
        f:SetSize(300,238)
        for _,b in ipairs(f.controls) do b:EnableMouse(not (UI.saved or UI.unlocked)) end
        return
    end
    local w,h,g,n=c.width,c.height,c.gap,c.columns
    local span=(w+g)*n-g
    local depth=math.ceil(#f.cells/n)*(h+g)-g
    f:SetSize(span,depth)
    f.skin.cfg=c;f.skin:SetSize(span,depth);f.paintedCount=nil
    local br,bg,bb=UI.grade(db.hud,.03,.047,.072)
    f.skin.bg:SetTexture(br,bg,bb,UI.minimal(c) and .14 or db.hud.opacity/100)
    trim(f.skin)
    local editMode=UI.saved or UI.unlocked
    local secure=not locked() and RegisterStateDriver and UnregisterStateDriver
    if locked() then UI.pending=true end
    if secure and not editMode then
        f.activeHits=enabled(c)
        if f.activeHits then
            f.anchor=f.anchor or frame(nil)
            f.anchor.cfg=c;f.anchor:SetSize(span,depth);place(f.anchor)
            f.anchor:SetFrameLevel(f:GetFrameLevel()+5)
        end
    end
    for i,row in ipairs(f.cells) do
        local x,y=(i-1)%n*(w+g),math.floor((i-1)/n)*(h+g)
        row:ClearAllPoints();row:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y);row:SetSize(w,h)
        local bar=h-(c.power and 4 or 0)
        row.span=w
        row.mark:SetHeight(h)
        row.mp:ClearAllPoints();row.mp:SetPoint("BOTTOMLEFT");row.mp:SetHeight(3)
        if row.effects then bar=partyLayout(row,c,w,h) end
        row.hp:SetHeight(bar)
        local num=c.values==3 and 0 or math.min(row.span*.57,math.ceil(c.fontSize*(c.current and c.values==1 and 6.1 or 4.4)))
        row.value:ClearAllPoints();row.value:SetPoint("TOPRIGHT",row.span-w-4,0)
        row.value:SetSize(math.max(1,num),bar);row.name:SetSize(row.span-num-10,bar)
        panelFont(row.value,c,c.fontSize,true);panelFont(row.name,c,c.fontSize,true)
        if secure then
            if row.hit and row.hit.driver then UnregisterStateDriver(row.hit,"visibility");row.hit.driver=nil end
            if f.activeHits then
                local b=row.hit or hit(row,f.anchor);row.hit=b
                if not editMode then
                    b:ClearAllPoints();b:SetPoint("TOPLEFT",f.anchor,"TOPLEFT",x,-y);b:SetSize(w,h)
                end
                b:Hide()
                RegisterStateDriver(b,"visibility","["..(editMode and "combat," or "").."group:"..f.key..",@"..row.unit..",exists] show; hide")
                b.driver=true
            elseif row.hit then row.hit:Hide() end
        end
    end
end
local samples={"Raven","Kestrel","Flint","Ember","Frost"}
local classes={"SHAMAN","ROGUE","WARRIOR","MAGE","PRIEST"}
local function paint(row,c,i,demo,raid)
    local u=row.unit
    local j=(i-1)%5+1
    local name=demo and samples[j] or UnitName(u) or "..."
    local hp=demo and (950-i*137%860) or UnitHealth(u) or 0
    local max=demo and 1000 or UnitHealthMax(u) or 0
    local pct=clamp(hp/math.max(1,max),0,1)
    local status,tag,cls
    if demo then cls=classes[j];tag=i==1 and "*" or (raid and math.ceil(i/5).." " or "")
    else
        local _,class=UnitClass(u);cls=class
        if UnitIsConnected and not UnitIsConnected(u) then status="Offline"
        elseif UnitIsDeadOrGhost and UnitIsDeadOrGhost(u) then status="Dead" end
        if raid and GetRaidRosterInfo then
            local _,rank,sub=GetRaidRosterInfo(i)
            tag=(rank==2 and "*" or rank==1 and "+" or "")..(sub or "?").." "
        elseif UnitIsPartyLeader and UnitIsPartyLeader(u) then tag="*" end
    end
    local tint=c.classColor and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if status then row.hp:SetTexture(.18,.19,.22,.85)
    elseif pct*100<=c.low then row.hp:SetTexture(.76,.12,.12,.95)
    elseif tint then row.hp:SetTexture(tint.r*.68,tint.g*.68,tint.b*.68,.95)
    else row.hp:SetTexture(.04,.44,.33,.96) end
    row.hp:SetWidth(math.max(1,row.span*(status and 1 or pct)))
    row.name:SetText((c.tags and tag or "")..name)
    local current=hp>9999 and string.format("%.1fk",hp/1000) or tostring(hp)
    local percent=math.floor(pct*100+.5).."%"
    row.value:SetText(status or (c.values==2 and current or c.current and row.span>=140 and current.." "..percent or percent))
    show(row.value,c.values~=3 or status)
    if c.values==3 then row.name:SetWidth(row.span-10-(status and 55 or 0));row.value:SetWidth(55) end
    show(row.mark,c.target and (demo and i==2 or not demo and UnitIsUnit and UnitIsUnit(u,"target")))
    local mp=c.power and not status and (demo and 100 or UnitPowerMax(u)) or 0
    show(row.mp,mp>0)
    if not raid then
        show(row.powerText,c.resourceText and mp>0)
        partyEffects(row,c,demo,status,GetTime())
    end
    if mp>0 then
        local kind=demo and (j==2 and 3 or j==3 and 1 or 0) or UnitPowerType(u)
        local value=demo and 85-j*8 or UnitPower(u) or 0
        row.mp:SetWidth(math.max(1,row.span*clamp(value/mp,0,1)))
        if not raid then
            local res=resources[kind] or generic
            row.mp:SetTexture(res[2],res[3],res[4],1)
            if c.resourceText then
                local label=value.." / "..mp
                row.powerText:SetText((row.span>=(#label+#res[1]+2)*c.fontSize*.62 and res[1].."  " or "")..label)
            end
        elseif kind==3 then row.mp:SetTexture(1,.82,.16,1)
        elseif kind==1 then row.mp:SetTexture(.95,.25,.16,1)
        else row.mp:SetTexture(.17,.57,1,1) end
    end
end
function UI.drawGroup(f)
    local c,key=f.cfg,f.key
    local p,r=counts()
    local preview=UI.saved and (UI.groupPreview==key or ((UI.peek or UI.sample) and not UI.groupPreviewActive))
    if key=="group" then
        if not (preview or UI.groupOpen and not (UI.saved and UI.groupPreviewActive)) then f:Hide();return end
        local friends=f.showFriends and not preview
        if friends and not f.friends then friendList(f) end
        if friends and f.friendsPainted==f.friends and f.page==f.lastFriendPage and p+r==f.lastGroupSize
            and f:IsShown() and GetTime()<f.refreshFriends then return end
        f.friendsPainted=friends and f.friends or nil
        if friends then f.lastFriendPage=f.page;f.lastGroupSize=p+r;f.refreshFriends=GetTime()+.6 end
        f.friendTab.label:SetText(friends and "Roster" or "Friends")
        local demo=preview and p+r==0
        local n=friends and #f.friends or demo and 5 or p+r
        f.title:SetText(friends and mint.."Friends   "..n or mint..(r>0 and "Raid" or n>0 and "Party" or "Solo").."   "..n.." / "..(r>0 and 40 or 5))
        f.hint:SetText(muted..(friends and "No friends on this character." or "Target a player to invite them."))
        local pages=math.max(1,math.ceil(n/5))
        f.page=math.min(f.page,pages);f.pages:SetText(f.page.." / "..pages)
        show(f.hint,n==0)
        for i,b in ipairs(f.roster) do
            local k=(f.page-1)*5+i
            b.friend=friends and f.friends[k] or nil
            show(b,k<=n)
            if b.friend then
                local a=b.friend
                local state=not a.online and muted.."Offline" or grouped(a.name) and muted.."In group"
                    or (f.sent[a.name] or 0)>GetTime() and gold.."Sent" or mint.."Invite +"
                b.member=nil
                b.label:SetText(a.name.."  "..muted..(a.online and (a.level or "").." "..(a.class or "") or "").."  "..state)
            elseif k<=n then
                local u=token(r>0 and "raid" or "party",k)
                b.member=demo and samples[i] or UnitName(u)
                b.label:SetText((b.member or "...").."   "..muted..(demo and "Preview" or math.floor(100*UnitHealth(u)/math.max(1,UnitHealthMax(u))).."%"))
            end
        end
        UI.previewTag(f,demo or not UI.groupOpen);f:Show();return
    end
    local count=key=="raid" and r or p
    if UI.saved and UI.groupPreviewActive and not preview then f:Hide();return end
    if not preview and (not enabled(c) or count==0) then f:Hide();return end
    local demo=preview and (count==0 or UI.sample)
    if demo then count=#f.cells end
    if f.paintedCount~=count then
        f.skin:SetSize(math.min(count,c.columns)*(c.width+c.gap)-c.gap,math.ceil(count/c.columns)*(c.height+c.gap)-c.gap)
        f.paintedCount=count
    end
    UI.previewTag(f,demo or not enabled(c))
    for i,row in ipairs(f.cells) do
        show(row,i<=count)
        if i<=count then paint(row,c,i,demo,key=="raid") end
    end
    f:Show()
end
end
local function applyLayout()
    UI.plateVersion=(UI.plateVersion or 0)+1
    local run=db.hud.run
    if not run.coinLayout then run.compact=true;run.coins=true;run.coinLayout=true end
    local inv=db.hud.inventory
    if not inv.favoriteView then inv.separate=true;inv.favoriteView=true end
    UI.refreshColors(db.hud)
    UI.closeRack()
    UI.rackReady=false;UI.rackCache={}
    applyBars()
    UI.updateExtras(true)

    local ok,err=pcall(UI.chatLayout,db.hud.chat)
    if not ok then UI.chatFailed(err) end
    reskin()
    UI.watched={};UI.watchNames={}
    for _,id in ipairs(db.hud.watch) do
        if id>0 then
            UI.watched[id]=true
            local name=GetSpellInfo(id)
            if name then UI.watchNames[name]=true end
        end
    end
    for key,f in pairs(UI.widgets) do
        if not f.bar then
            local c=UI.previewCfg(displayCfg(key));f.cfg=c
            if f.classCells then UI.layoutClass(f,c)
            elseif f.groupPanel then UI.groupLayout(f,c)
            elseif key=="map" or key=="run" then
                f:SetSize(c.width or c.size,60)
            elseif f.lines then
                f.dockX=nil;f.due=0;f:SetSize(c.width,48)
                for _,line in ipairs(f.lines) do line:SetWidth(c.width-14) end
            elseif f.index then
                actionLayout(key)
                if c.rack and not c.hidden then UI.rackReady=true end
            elseif key=="plates" then f:SetSize(132,36)
            elseif key=="alerts" then stripLayout(f,c,c.limit,c.limit)
            else unitLayout(f,c);unitControls(key,f) end
            decorate(f,c)
            if key=="quests" then questLayout(f,c) end
            if key=="map" then UI.worldLayout(f) end
        end
    end
    UI.surface(stats,"stats");UI.surface(meter,"meter")
    if EchoLedger_chat then UI.surface(EchoLedger_chat,"chat") end
    for key,f in pairs(UI.widgets) do
        if f.cells and f.groupPanel then
            for _,edge in ipairs(f.trim) do edge:Hide() end
            UI.surface(f.skin,key)
        elseif key~="run" then UI.surface(f,key) end
    end
    UI.layoutRun(true)
    local success,fault=pcall(paintControls,true)
    if not success then report("Control style",fault) end
    UI.rackCache=nil
    nativeLayout(db.hud)
    UI.flowAuras();UI.buffLayout()
    updateWidgets();statsUpdate();refresh();UI.followDocks();UI.drawRun()
end
local edit,render,close
local section="Home"
local sections={"Style","Colors","Presets","Vitals","Player","Target","Focus","Action bars","Cooldowns","Timers","Buffs","Watch list","Debuffs","Meter","Character","Stat order","Chat","Minimap","Torment","XP and rep","Quests","Inventory","Bags & menu","Original UI","Clean panels","Party & raid","Profiles","Nameplates","Pet","Class tools","Pet actions","Forms","Dungeons","Docking","Performance"}
local mapping={Pet="pet",["Class tools"]="classHUD",["Pet actions"]="petCommands",Forms="formCommands",Minimap="map",Torment="run",["XP and rep"]="progress",Quests="quests",Player="player",Target="target",Focus="focus",
    Timers="alerts",Debuffs="plates",Meter="meter",Character="stats"}
function UI.bindSelect(frame,key,other)
    frame:SetScript("OnMouseDown",function() UI.dragged=false end)
    frame:SetScript("OnMouseUp",function(self,mouse)
        if mouse~="LeftButton" then
            if other then other(self,mouse) end
            return
        end
        if UI.dragged or UI.moving or locked() then return end
        if (key=="buffs" or key=="menu") and UI.unlocked and not UI.saved then UI.toggle() end
        if not UI.saved then return end
        local tab,page=nil,1
        local bar=tonumber(key:match("^bar(%d+)$"))
        local totem=tonumber(key:match("^totem(%d+)$"))
        if bar then tab="Action bars";UI.barPick=bar
        elseif totem then tab="Totems";UI.selected=totem
        elseif key=="chat" then tab="Chat"
        elseif key=="group" or key=="party" or key=="raid" then tab="Party & raid";UI.groupKey=key
        elseif key=="buffs" then tab="Buffs"
        elseif key=="pet" then tab="Pet"
        elseif key=="menu" then tab="Bags & menu";UI.menuPick=self.menuIndex
        elseif key=="bags" then tab="Inventory"
        else
            for name,id in pairs(mapping) do if id==key then tab=name;break end end
        end
        if tab and edit.nav[tab] then section=tab;UI.page=page;render() end
    end)
end
local function valid() return UI.saved and not locked() end
local function change(fn)
    if not valid() then return end
    UI.remember();fn();applyLayout();render()
end
function UI.plateLook(d)
    change(function()
        local p=db.hud.nameplates[UI.platePick or 1]
        p.style=(p.style-1+d)%#UI.plateStyles+1
        local v=UI.plateLooks[p.style]
        p.color,p.trim,p.focusColor,p.lowTint,p.segments,p.focus=unpack(v)
    end)
end
do
-- One shared slider, positioned independently of the object being resized.
-- Resolve the setting each time because undo and presets replace draft tables.
local popup
local function binding(b)
    local key=b.scaleKey
    if key=="inventory" then return db.hud.inventory,55,150,1 end
    if key=="buffs" then return db.hud.auraStyle,50,160,100 end
    if key=="editor" then return db.hud.editor,65,135,100 end
    if b.tile then return UI.tileOptions(db.hud.shortcuts,b.tile),50,175,100 end
    local c=cfg(key)
    if b.pin then c=c.pins[b.pin] end
    return c,50,160,100
end
local function percent(b)
    local c,lo,hi,k=binding(b)
    return math.floor(((c and c.scale) or 1)*k+.5),lo,hi
end
local function usable(b)
    return b and not UI.moving and ((UI.saved and not locked()) or (b.permanent and not UI.saved))
end
local function draw()
    if not popup or not popup:IsShown() then return end
    local b=popup.owner
    if not usable(b) or (b.IsVisible and not b:IsVisible()) or not binding(b) then popup:Hide();return end
    local value,lo,hi=percent(b)
    popup.value:SetText(mint..value.."%")
    local x=clamp((value-lo)/(hi-lo),0,1)*150
    popup.fill:SetWidth(math.max(1,x))
    popup.knob:ClearAllPoints();popup.knob:SetPoint("CENTER",popup.track,"LEFT",x,0)
end
local function resize(b,value,continuing)
    if not usable(b) then return end
    local c,lo,hi,k=binding(b)
    if not c then return end
    value=clamp(math.floor(value+.5),lo,hi)
    if percent(b)==value then return end
    if not continuing then UI.remember() end
    c.scale=value/k
    if b.scaleKey=="inventory" then UI.refreshBags()
    elseif b.scaleKey=="meter" then
        meter.cfg.scale=c.scale;place(meter);refresh()
    else applyLayout() end
    UI.sync(b.scaleKey=="inventory");draw()
    return true
end
local function step(b,dir)
    local fine=IsShiftKeyDown and IsShiftKeyDown()
    resize(b,percent(b)+dir*(fine and 1 or 5))
end
local function slider()
    local p=CreateFrame("Frame","EchoLedgerScaleSlider",UIParent)
    p:SetFrameStrata("FULLSCREEN_DIALOG");p:SetClampedToScreen(true)
    p:SetSize(228,63);p:EnableMouse(true);p:EnableMouseWheel(true)
    fill(p,.019,.036,.058,.99)
    rect(p,0,0,228,2,.29,.92,.78,1)
    p.title=text(p,10,7,130);UI.fonts[p.title]=nil
    p.value=text(p,140,7,54,"RIGHT");UI.fonts[p.value]=nil
    p.close=UI.iconButton(p,5,5,22,"close",function() p:Hide() end,"Close scale")
    p.minus=UI.iconButton(p,200,31,22,"minus",function() step(p.owner,-1) end,"Smaller","Hold Shift for 1% steps")
    p.plus=UI.iconButton(p,6,31,22,"plus",function() step(p.owner,1) end,"Larger","Hold Shift for 1% steps")
    local t=CreateFrame("Frame",nil,p);p.track=t
    t:SetSize(150,24);t:SetPoint("TOPLEFT",39,-30);t:EnableMouse(true)
    rect(t,0,10,150,4,.10,.19,.28,1)
    p.fill=rect(t,0,10,1,4,.22,.79,.69,1);p.fill:SetDrawLayer("BORDER")
    p.knob=rect(t,0,0,8,16,.78,.99,.97,1);p.knob:SetDrawLayer("ARTWORK")
    local function drag()
        if not p.dragging or not usable(p.owner) then return end
        local left=t:GetLeft()
        if not left then return end
        local x=GetCursorPosition()/t:GetEffectiveScale()-left
        local _,lo,hi=percent(p.owner)
        if resize(p.owner,lo+clamp(x/150,0,1)*(hi-lo),p.changed) then p.changed=true end
    end
    t:SetScript("OnMouseDown",function(_,mouse)
        if mouse=="RightButton" then resize(p.owner,100);return end
        p.dragging=true;p.changed=false;p.clock=0;drag()
    end)
    t:SetScript("OnMouseUp",function() drag();p.dragging=nil end)
    p:SetScript("OnMouseWheel",function(_,d) step(p.owner,d>0 and 1 or -1) end)
    p:SetScript("OnUpdate",function(_,dt)
        if not usable(p.owner) or (p.owner.IsVisible and not p.owner:IsVisible()) then p:Hide();return end
        if p.dragging then
            p.clock=p.clock+dt
            if p.clock>=.06 then drag();p.clock=0 end
        end
    end)
    p:SetScript("OnHide",function() p.dragging=nil;p.owner=nil end)
    return p
end
local function open(b)
    if not usable(b) then return end
    if popup and popup:IsShown() and popup.owner==b then popup:Hide();return end
    popup=popup or slider()
    popup.owner=b;popup.dragging=nil
    popup.title:SetText(b.scaleName)
    local x,y=b:GetCenter()
    local scale=b.GetEffectiveScale and b:GetEffectiveScale()/UIParent:GetEffectiveScale() or 1
    x=(x or 0)*scale;y=(y or 0)*scale
    popup:ClearAllPoints()
    popup:SetPoint(y>92 and "TOP" or "BOTTOM",UIParent,"BOTTOMLEFT",x,y+(y>92 and -14 or 14))
    popup:Show();draw()
end
function UI.permanentScale(b,key,name,reset)
    b.scaleKey=key;b.scaleName=name;b.permanent=true
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(_,mouse)
        if mouse=="RightButton" then open(b) else reset();draw() end
    end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel",function(_,d) step(b,d>0 and 1 or -1) end)
end
local function handle(f,key,name,tile,pin)
    if not f then return end
    local b=f.scaleHandle
    if not UI.saved then if b then b:Hide() end;return end
    if not b then
        b=CreateFrame("Button",nil,f);f.scaleHandle=b
        b:SetSize(16,16);b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b.scaleKey=key;b.tile=tile;b.pin=pin;b.scaleName=name
        b.bg=fill(b,.025,.13,.17,.98)
        -- Diagonal arrows mark scale controls, distinct from resize grips.
        for _,v in ipairs({{3,8,2,5},{3,11,5,2},{8,3,5,2},{11,3,2,5},{5,9,2,2},{7,7,2,2},{9,5,2,2}}) do
            rect(b,v[1],v[2],v[3],v[4],.54,.99,.89,1):SetDrawLayer("ARTWORK")
        end
        b:SetScript("OnEnter",function()
            b.bg:SetTexture(.04,.31,.34,1)
            b.tip=name.."  "..percent(b).."%"
            b.hint="Click for slider. Scroll to scale. Right-click for 100%."
            showButtonTip(b)
        end)
        b:SetScript("OnLeave",function()
            b.bg:SetTexture(.025,.13,.17,.98)
            if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
        end)
        b:SetScript("OnClick",function(_,mouse)
            if mouse=="RightButton" then resize(b,100) else open(b) end
        end)
        b:EnableMouseWheel(true)
        b:SetScript("OnMouseWheel",function(_,d)
            step(b,d>0 and 1 or -1)
            if GameTooltip:IsOwned(b) then b.tip=name.."  "..percent(b).."%";showButtonTip(b) end
        end)
    end
    b:SetFrameLevel(f:GetFrameLevel()+30)
    b:ClearAllPoints()
    local scale=f:GetScale()
    if pin then scale=scale*cfg(key).scale end
    b:SetScale(1/scale)
    if key=="editor" then b:SetPoint("TOPLEFT",f,"TOPLEFT",182*scale,-11*scale)
    elseif key=="buffs" then b:SetPoint("TOPLEFT",f,"TOPLEFT",8,-8)
    else b:SetPoint("TOPLEFT",f,"TOPLEFT",-2,2) end
    b:Show()
end
function UI.scaleControls()
    if not UI.saved and not UI.hadScales then return end
    UI.hadScales=UI.saved~=nil
    local labels={}
    for _,v in ipairs(UI.lookTargets) do labels[v[1]]=v[2] end
    for key,f in pairs(UI.widgets) do
        handle(f,key,labels[key] or key)
        if f.bar then
            local c=cfg(key)
            for i,slot in ipairs(f.slots) do
                if c.pins[i] and i<=c.count then handle(slot,key,"Button "..i,nil,i)
                elseif slot.scaleHandle then slot.scaleHandle:Hide() end
            end
        end
    end
    handle(stats,"stats","Character")
    handle(EchoLedger_chat,"chat","Chat")
    handle(EchoLedgerBuffMover,"buffs","Buffs")
    for i,s in ipairs(UI.shortcuts) do handle(_G["EchoLedgerMenuTile"..i],"menu",s[2],i) end
    if edit and UI.saved then
        edit:SetScale(math.min(db.hud.editor.scale,UIParent:GetHeight()/396,UIParent:GetWidth()/512))
    end
    handle(edit,"editor","Editor")
    draw()
end
function UI.hideScale()
    if popup then popup:Hide() end
end
end
local function restore(value)
    if not value then return end
    change(function() loadView(value);defaults(db,layoutDefaults()) end)
end
local function preview()
    if not valid() then return end
    UI.sample=not UI.sample
    applyLayout();render()
end
local function undo()
    if not valid() then return end
    local last=table.remove(UI.undo)
    if last then loadView(last);applyLayout();render() end
end
local function sampleData()
    local s=blank();s.seconds=25
    local names=rogue and {"Sinister Strike","Auto attack","Counter-strike","Deadly Poison","Unfair Advantage"} or
        {"Lightning Bolt","Chain Lightning","Flame Shock","Searing Totem","Earth Shock"}
    if not rogue and not shaman then
        names={"Auto attack"}
        for i=1,4 do names[i+1]=GetSpellInfo(UI.classSpec[3][i]) or "Ability "..i end
    end
    for i,name in ipairs(names) do
        add(s.rows[1],name,name,math.floor(12600/i),9-i,2,"Preview")
    end
    add(s.rows[2],"h","Healing",2550,3,200,"Healing")
    add(s.rows[3],"d","Melee",1490,9,0,"Incoming")
    add(s.rows[4],"p",rogue and "Counter-strike" or shaman and "Temporal Flow ~" or "Class proc",8,8,0,"Event")
    s.roles={1490,12,120,23,4,2,1,2550,200,1200,8500,10000}
    return s
end
local function layoutGrid()
    if not edit then return end
    local on=UI.saved and db.hud.grid
    if on and not UI.grid then
        local g=CreateFrame("Frame",nil,UIParent)
        g:SetAllPoints(UIParent);g:EnableMouse(false);g:SetFrameStrata("BACKGROUND")
        local w,h=UIParent:GetWidth(),UIParent:GetHeight()
        for i=-32,32 do
            local x=w/2+i*40
            if x>0 and x<w then rect(g,x,0,1,h,.64,.85,1,i==0 and .65 or .17) end
            if h/2+i*40>0 and h/2+i*40<h then rect(g,0,h/2+i*40,w,1,.64,.85,1,i==0 and .65 or .17) end
        end
        UI.grid=g
    end
    if UI.grid then show(UI.grid,on) end
end
local function fixed(f,x,y,w,s,align)
    local t=text(f,x,y,w,align,"GameFontNormal")
    UI.fonts[t]=nil;t:SetText(s)
    return t
end
local function control(f,x,y,w,label,fn,tip)
    local b=button(f,x,y,w,fn)
    UI.fonts[b.label]=nil
    caption(b,label,tip or label)
    b.bg=fill(b,.095,.15,.21,.97)
    return b
end
-- Named snapshots use the same per-character transaction as the editor.
-- No combat logs, bag contents, or preset libraries enter a snapshot.
do
local styles={
    {"Astral",4,2,4,42,1,1},
    {"Glacier",2,1,1,36,1,1},
    {"Ember",3,4,3,44,1,3},
    {"Jade",1,3,2,38,2,2},
    {"Minimal",6,4,1,30,1,4}
}
local scopes={"Full layout","Inventory","Menu","Action bars","Totems","Cooldowns","Units","Timers","Meter","Character","Chat","Quests","XP and rep","Style","Original UI","Minimap","Torment","Groups","Nameplates"}
local fields={
    Groups={"party","raid","group"},Nameplates={"nameplates"},
    Minimap={"map"},Torment={"run"},
    Inventory={"inventory"},Menu={"shortcuts"},Cooldowns={"cooldownFx","cleanTimers"},
    ["Action bars"]={"deck","bar1","bar2","bar3","bar4","bar5","bar6","edgeSnap","barGap","barsOnly"},
    Totems={"rack","totem1","totem2","totem3","totem4","totem5","totem6"},
    Units={"player","target","focus","pet","classHUD","petCommands","formCommands","low","healthTint","powerTint","vitalFX","healFX"},
    Timers={"alerts","plates","watch","warning","filter","animations","flashTime","pulseSpeed","sound","auraStyle"},
    Character={"order","hiddenStats"},Chat={"chat"},Quests={"quests"},["XP and rep"]={"progress"},
    Style={"buttonText","grade","saturation","brightness","contrast","red","green","blue","accent","font","size","texture","opacity","edge","minimal","snap","grid","surfaces"},
    ["Original UI"]={"original","replace","barsOnly","nativeMoves"}
}
local function builtIn(i)
    local s=styles[i]
    local v=layoutDefaults()
    local h=v.hud
    h.replace=true
    for _,g in ipairs(nativeGroups) do h.original[g[1]]=true end
    h.accent=s[2];h.texture=i==5 and 1 or 2;h.minimal=i==5
    for _,pair in pairs(h.vitalFX) do
        pair[1]=UI.makeVital(({4,5,6,2,8})[i])
        pair[2]=UI.makeVital(({5,2,3,7,8})[i])
    end
    h.auraStyle.style=({2,1,2,3,4})[i]
    for key in pairs(h.surfaces) do
        local c=UI.surfaceConfig(({3,2,5,4,9})[i])
        if key~="player" and key~="stats" then c.motion=1 end
        h.surfaces[key]=c
    end
    h.opacity=i==5 and 78 or 94
    h.cooldownFx.color=s[2];h.cooldownFx.curve=s[7]
    h.inventory.skin=s[3];h.inventory.accent=s[2]+1
    h.inventory.size=s[5];h.inventory.view=s[6];h.inventory.levels=i~=5
    h.inventory.width=i==4 and 588 or i==5 and 414 or 520
    h.inventory.height=i==5 and 392 or 510
    h.inventory.gap=i==5 and 1 or 3
    h.chat.enabled=true;h.chat.theme=s[4];h.chat.accent=s[2];h.chat.alpha=i==5 and 42 or 75
    h.shortcuts.style=3;h.shortcuts.accent=s[2]+1
    h.player.color=s[2];h.player.portrait=i~=5;h.target.portrait=i~=5
    h.player.y=.62;h.target.y=.62;h.alerts.hidden=false;h.alerts.y=.72
    h.quests.titleColor=s[2];h.quests.bg=i==5 and 55 or 88
    v.meter.color=s[2];v.meter.x=.14;v.meter.y=.02;v.meter.height=i==5 and 155 or 230
    v.stats.x=.14;v.stats.y=i==5 and .26 or .35;v.stats.layout=i==5 and 4 or 1
    for n=1,5 do
        h.deck["bar"..n].accent=s[2]+1
        h.deck["bar"..n].hidden=false
    end
    -- Visual presets should not rebind the player's extra keys.
    h.watch=copy(db.hud.watch)
    for n=1,6 do
        h.deck["bar"..n].bindings=copy(db.hud.deck["bar"..n].bindings)
        h["bar"..n].bindings=copy(db.hud["bar"..n].bindings)
        h["totem"..n]=copy(db.hud["totem"..n])
    end
    return v
end
local function loadPreset(source)
    local scope=scopes[UI.scope]
    if scope=="Full layout" then restore(source);return end
    local v=snapshot(db)
    if scope=="Meter" then v.meter=copy(source.meter);v.mode=source.mode;v.overall=source.overall end
    if scope=="Character" then v.stats=copy(source.stats);v.page=source.page end
    for _,k in ipairs(fields[scope] or {}) do v.hud[k]=copy(source.hud[k]) end
    for _,entry in ipairs(UI.lookTargets) do
        if entry[3]==scope and source.hud.surfaces then
            v.hud.surfaces[entry[1]]=copy(source.hud.surfaces[entry[1]])
        end
    end
    restore(v)
end
local function enterName(index)
    local input=edit.presetName
    input.rename=index
    input:SetText(index and UI.presets[index].name or "")
    input:Show();input:SetFocus();input:HighlightText()
    edit.note:SetText(mint.."Type a name and press Enter. Esc cancels.")
end
function UI.saveName(input)
    if not valid() then return end
    local name=(input:GetText() or ""):match("^%s*(.-)%s*$")
    if name=="" or name:find("[|%c]") then edit.note:SetText(gold.."Enter a name without formatting codes.");return end
    for i,p in ipairs(UI.presets) do
        if i~=input.rename and p.name:lower()==name:lower() then edit.note:SetText(gold.."Name already in use.");return end
    end
    if input.rename then UI.presets[input.rename].name=name;UI.presetIndex=input.rename
    else
        table.insert(UI.presets,{name=name,layout=snapshot(db)})
        UI.presetIndex=#UI.presets
    end
    render()
end
function UI.presetRows(item)
    local presets=UI.presets
    local index=clamp(UI.presetIndex or 1,1,math.max(1,#presets))
    local current=presets[index]
    local function confirm(action,fn)
        if UI.confirmPreset==action and GetTime()<UI.confirmUntil then
            UI.confirmPreset=nil;fn();render()
        else
            UI.confirmPreset=action;UI.confirmUntil=GetTime()+4
            edit.note:SetText(gold.."Click again to "..action.." "..current.name..".")
        end
    end
    item("Load scope",scopes[UI.scope],function(d) UI.scope=(UI.scope-1+d)%#scopes+1;render() end,"Choose the whole HUD or a single group.")
    item("Built-in style",styles[UI.styleIndex][1],function(d) UI.styleIndex=(UI.styleIndex-1+d)%#styles+1;render() end)
    item("Try style","Preview",function() loadPreset(builtIn(UI.styleIndex)) end,"Apply only the selected scope to your draft.",true)
    item("New preset","Save as",function() enterName() end,"Capture every panel in the current draft. Press Enter to name it.",true)
    item("Saved presets",current and current.name or "None yet",function(d)
        if current then UI.presetIndex=(index-1+d)%#presets+1;render() end
    end,current and current.name or "Use Save as to create a preset.")
    if current then
        item("Load preset","Preview",function() loadPreset(current.layout) end,"Load the selected scope from "..current.name,true)
        item("Update preset","Overwrite",function() confirm("overwrite",function() current.layout=snapshot(db) end) end,"Replace the entire saved snapshot.",true)
        item("Preset name","Rename",function() enterName(index) end,"Rename this preset.",true)
        item("Remove preset","Delete",function() confirm("delete",function()
            table.remove(presets,index);UI.presetIndex=math.max(1,index-1)
        end) end,"Click twice to remove from this character.",true)
    end
    item("Before editing","Restore",function() restore(UI.saved) end,"Revert layout preview while keeping preset edits.",true)
end
end
UI.modules={
    {"Appearance","Style","Colors","Vitals","Presets","Profiles","Docking"},
    {"Units","Player","Target","Focus","Pet","Party & raid","Nameplates","Clean panels","Class tools"},
    {"Combat","Meter","Character","Stat order","Timers","Watch list","Debuffs"},
    {"Controls","Action bars","Cooldowns","Totems","Pet actions","Forms","Bags & menu","Inventory"},
    {"World","Minimap","Quests","XP and rep","Torment","Dungeons"},
    {"Interface","Chat","Buffs","Original UI","Performance"}
}
function UI.buildHome()
    edit.home=CreateFrame("Frame",nil,edit);local home=edit.home
    home:SetSize(482,320);home:SetPoint("TOPLEFT",8,-30)
    edit.main=control(edit,8,30,78,"Home",function() section="Home";UI.page=1;render() end,"Show all modules")
    edit.searchButton=control(edit,88,30,36,"Find",function()
        section="Home";UI.page=1;render();home.search:SetFocus()
    end,"Search modules")
    edit.groups={};home.cards={};home.links={}
    -- Stack two categories per column, leaving every module one click away.
    local columns={1,2,3,3,1,2}
    local cursor={28,28,28}
    for i,group in ipairs(UI.modules) do
        local function enter() UI.openPage(group[2]) end
        local col=columns[i]
        local x,y=(col-1)*162,cursor[col]
        local b=control(edit,8,0,116,group[1],enter);edit.groups[i]=b
        b.label:ClearAllPoints();b.label:SetPoint("CENTER")
        local card=control(home,x,y,158,"",enter,group[1])
        card:SetHeight(19);home.cards[i]=card
        card.label:ClearAllPoints();card.label:SetPoint("LEFT",9,0);card.label:SetWidth(145);card.label:SetJustifyH("LEFT")
        card.line=rect(card,0,0,3,19,.2,.6,.7,1);card.line:SetDrawLayer("ARTWORK")
        card.bg:SetTexture(.072,.127,.17,1)
        for j=2,#group do
            local name=group[j]
            local link=control(home,x,y+20+(j-2)*19,158,name,function()
                if name=="Bags & menu" then UI.menuPick=nil end
                UI.openPage(name)
            end,group[1].." / "..name)
            link:SetHeight(18);link.label:ClearAllPoints();link.label:SetPoint("LEFT",9,0)
            link.label:SetWidth(144);link.label:SetJustifyH("LEFT")
            link.bg:SetTexture(.047,.075,.105,j%2==0 and 1 or .6)
            home.links[name]=link
        end
        cursor[col]=y+20+(#group-1)*19+4
    end
    home.tools=control(home,241,0,122,"Apply + Toolbelt",function()
        if not valid() then return end
        if not ProjectEbonholdToolbeltMenu then say("Toolbelt unavailable.");return end
        close(true);UI.tools()
    end,"Apply settings and open Toolbelt. Drag an unlocked utility onto your bar.")
    home.party=control(home,366,0,116,"Apply + Group",function()
        if not valid() then return end
        close(true);UI.groupOpen=false;UI.toggleGroup()
    end,"Apply settings and open the live group menu.")
    home.tools:SetHeight(22);home.party:SetHeight(22)
    for _,b in ipairs({home.tools,home.party}) do b.label:ClearAllPoints();b.label:SetPoint("CENTER") end
    local keywords={
        Performance="memory lag diagnostics stutter fps ping slowdown addons",
        Quests="quest objectives numbers count color gradient compact targets",
        Docking="dock stick link attach snap edge magnet move anchors group drag",
        Dungeons="dungeon finder lfd lfg queue group instance raid lockouts roles torment",
        Vitals="health healing heals floating numbers hp life mana power energy resource bars animations player enemy target",
        Player="self hp life mana energy resource bars height health text",
        Pet="companion hunter ghoul demon pet happiness health",
        ["Pet actions"]="pet bar companion controls commands autocast",
        Forms="druid warrior stance presence aura stealth shapeshift",
        ["Class tools"]="runes combo points energy shards pet class resource",
        Target="enemy hp health life mana resource bars height numbers",
        Nameplates="npc enemy enemies boss mob hp health mana power bars aggro cast next kill",
        Meter="dps hps damage healing threat procs reset",Character="stats attributes",
        Chat="world whisper channel text messages",Inventory="bags sort favorites pinned",
        ["Bags & menu"]="buttons backpack shortcuts",["Party & raid"]="friends group invite roster",
        Torment="soul ash shards gold currency",["XP and rep"]="experience reputation level",
        ["Action bars"]="hotbar spells skills buttons",Buffs="auras debuffs icons player",
        Debuffs="enemy target auras buffs weakness",Minimap="map coordinates",Presets="save load layout",
        Profiles="character copy",Cooldowns="animation timers",["Original UI"]="hide blizzard native"
    }
    local search=CreateFrame("EditBox",nil,home);home.search=search
    search:SetSize(208,22);search:SetPoint("TOPLEFT",0,0)
    search:SetAutoFocus(false);search:SetMaxLetters(42);search:SetFontObject(GameFontHighlight)
    search:SetTextInsets(10,6,0,0);fill(search,.056,.097,.142,1)
    local hint=fixed(search,9,2,194,muted.."Search modules or terms")
    local empty=fixed(home,0,57,482,muted.."No matches. Try a shorter search.","CENTER")
    local results={}
    home.results=results
    local function clear() search:SetText("");search:ClearFocus() end
    local function open(b)
        if not b.target then return end
        local target=b.target
        clear();UI.openPage(target)
    end
    for i=1,36 do
        local b=control(home,(i-1)%3*162,28+math.floor((i-1)/3)*24,158,"",open)
        results[i]=b
    end
    local function filter()
        local q=(search:GetText() or ""):lower():match("^%s*(.-)%s*$")
        local idle=q==""
        show(hint,idle)
        for _,b in pairs(home.links) do show(b,idle) end
        local matches={}
        for i,g in ipairs(UI.modules) do
            show(home.cards[i],idle)
            if not idle then
                for j=2,#g do
                    local name=g[j]
                    local haystack=(name.." "..g[1].." "..(keywords[name] or "")):lower()
                    local match=true
                    for word in q:gmatch("%S+") do if not haystack:find(word,1,true) then match=false;break end end
                    if match then
                        local score=name:lower()==q and 1 or name:lower():find(q,1,true) and 2 or 3
                        matches[#matches+1]={name=name,score=score,group=g[1]}
                    end
                end
            end
        end
        table.sort(matches,function(a,b)
            if a.score~=b.score then return a.score<b.score end
            return a.name<b.name
        end)
        local n=math.min(#results,#matches)
        for i=1,n do
            local b,m=results[i],matches[i]
            b.target=m.name;caption(b,m.name,m.group.." / "..m.name);b:Show()
            if i==1 then b.bg:SetTexture(.045,.209,.179,.98) else b.bg:SetTexture(.095,.15,.21,.97) end
        end
        show(empty,not idle and n==0)
        for i=n+1,#results do results[i].target=nil;results[i]:Hide() end
    end
    control(home,210,0,26,"X",function() clear();filter() end,"Clear search")
    search:SetScript("OnTextChanged",filter)
    search:SetScript("OnEnterPressed",function() open(results[1]) end)
    search:SetScript("OnEscapePressed",function() clear();filter() end)
    home:SetScript("OnHide",function() clear();filter() end)
    home.filter=filter
    filter()
end
function UI.renderHome()
    local current=section=="Looks" and UI.lookBack or section
    local y=56
    local home=section=="Home"
    show(edit.home,home);show(edit.main,not home);show(edit.searchButton,not home)
    show(edit.heading,not home);show(edit.note,not home);show(edit.status,not home)
    local a=palette[db.hud.accent]
    edit.line:SetTexture(a[3],a[4],a[5],1)
    caption(edit.main,mint.."Home","Show all modules")
    for _,b in pairs(edit.nav) do b:Hide() end
    for i,g in ipairs(UI.modules) do
        local selected=false
        for n=2,#g do if current==g[n] then selected=true end end
        local group=edit.groups[i]
        show(group,not home)
        group:ClearAllPoints();group:SetPoint("TOPLEFT",8,-y);group:SetHeight(20)
        if selected then group.bg:SetTexture(.07,.20,.21,1) else group.bg:SetTexture(.061,.098,.14,1) end
        caption(group,(selected and mint or "")..g[1],g[1])
        y=y+22
        local card=edit.home.cards[i]
        caption(card,mint..g[1],g[1])
        card.line:SetTexture(a[3],a[4],a[5],.95)
        if selected then
            for n=2,#g do
                local b=edit.nav[g[n]]
                if b then
                    b:ClearAllPoints();b:SetPoint("TOPLEFT",10,-y);b:SetHeight(18);b:Show()
                    y=y+19
                end
            end
            y=y+2
        end
    end
end
local function buildEditor()
    edit=frame("EchoLedgerOptions")
    edit:SetFrameStrata("DIALOG");edit:SetSize(498,382)
    edit:SetScale(math.min(1,UIParent:GetHeight()/396,UIParent:GetWidth()/512))
    edit:SetPoint("CENTER");edit:EnableMouse(true);edit:RegisterForDrag("LeftButton")
    edit:SetScript("OnDragStart",function() edit:StartMoving() end)
    edit:SetScript("OnDragStop",function() edit:StopMovingOrSizing() end)
    fill(edit,.027,.042,.065,.99)
    edit.line=rect(edit,0,0,498,2,.32,.88,.75)
    fixed(edit,9,6,110,"ECHO LEDGER")
    edit.live=fixed(edit,126,6,110,"")
    edit.identity=fixed(edit,241,6,219,"","RIGHT")
    rect(edit,8,349,482,1,.12,.19,.23,1)

    edit.nav={}
    for i,name in ipairs(sections) do
        local b=control(edit,10,55,114,name,function() if name=="Bags & menu" then UI.menuPick=nil end;section=name;UI.page=1;render() end)
        b:SetHeight(14);b.label:ClearAllPoints();b.label:SetPoint("CENTER");edit.nav[name]=b
    end
    UI.buildHome()
    edit.heading=fixed(edit,131,32,204,"")
    edit.looks=control(edit,339,30,74,"Looks",function()
        if section=="Looks" then
            section=UI.lookBack or "Style";UI.page=UI.lookPage or 1
        else
            UI.lookBack=section;UI.lookPage=UI.page
            local key=mapping[section]
            if section=="Action bars" then key="bar"..(UI.barPick or 1)
            elseif section=="Totems" then key="totem"..(UI.selected or 1)
            elseif section=="Party & raid" then key=UI.groupKey or "party"
            elseif section=="Clean panels" then key=UI.panelID==2 and "pet" or "progress"
            elseif section=="Chat" then key="chat"
            elseif section=="Vitals" then key=({"player","stats","target","focus","pet"})[UI.vitalIndex or 1]
            elseif section=="Bags & menu" and UI.menuPick then key="menu"..UI.menuPick
            elseif section=="Inventory" then key="inventory" end
            for i,entry in ipairs(UI.lookTargets) do if key==entry[1] then UI.lookIndex=i end end
            section="Looks";UI.page=1
        end
        render()
    end,"Customize one panel's appearance")
    edit.prev=control(edit,416,30,35,"<",function() UI.page=UI.page-1;render() end,"Previous page")
    edit.next=control(edit,454,30,36,">",function() UI.page=UI.page+1;render() end,"Next page")
    -- A reusable choice grid keeps long color and style lists inside the editor.
    local picker=CreateFrame("Frame",nil,edit);edit.picker=picker
    picker:SetSize(482,316);picker:SetPoint("TOPLEFT",8,-30)
    picker:SetFrameLevel(edit:GetFrameLevel()+25);picker:EnableMouse(true);picker:Hide()
    fill(picker,.025,.048,.077,1)
    picker.title=fixed(picker,8,6,340,"")
    control(picker,412,3,64,"Back",function() picker:Hide() end,"Return without changing")
    picker.options={}
    function picker:open(v)
        if not v.choices or not valid() then return end
        edit.filter:ClearFocus()
        self.title:SetText(mint..v.label.."|r   "..muted.."Choose a value")
        self.current=v
        local cols=#v.choices<=11 and 1 or #v.choices<=22 and 2 or 3
        local width=math.floor(472/cols)
        for i=1,math.max(#v.choices,#self.options) do
            local choice=self.options[i]
            if not choice then
                choice=control(self,0,0,width-4,"",function()
                    local entry=self.current
                    if valid() and self:IsShown() then
                        self:Hide();entry.fn(i-entry.index)
                    end
                end)
                self.options[i]=choice;choice.keepColor=true
            end
            local value=v.choices[i]
            show(choice,value~=nil)
            if value then
                choice:ClearAllPoints()
                choice:SetPoint("TOPLEFT",7+(i-1)%cols*width,-31-math.floor((i-1)/cols)*25)
                choice:SetWidth(width-4);choice.label:SetWidth(width-4)
                caption(choice,(v.index==i and "* " or "")..value,v.label,value)
                if i==v.index then choice.bg:SetTexture(.065,.25,.23,1)
                else choice.bg:SetTexture(.077,.127,.176,1) end
            end
        end
        self:Show()
    end
    edit.rows={}
    for i=1,10 do
        local y=56+(i-1)*25
        local row=CreateFrame("Frame",nil,edit);row:SetSize(360,24);row:SetPoint("TOPLEFT",130,-y)
        fill(row,.046,.078,.115,i%2==0 and .67 or .99)
        row.name=fixed(row,6,3,148,"")
        row.dec=control(row,157,1,25,"-",function() row.fn(-1) end,"Previous / decrease")
        row.inc=control(row,330,1,25,"+",function() row.fn(1) end,"Next / increase")
        row.value=control(row,185,1,142,"",function() row.fn(1) end)
        row.pick=control(row,305,1,22,"v",function() picker:open(row.option) end,"Choose from list")
        row.found=rect(row,0,1,3,22,.95,.72,.28,1);row.found:SetDrawLayer("ARTWORK");row.found:Hide()
        row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",function(_,d) row.fn(d>0 and 1 or -1) end)
        edit.rows[i]=row
    end
    local demo=CreateFrame("Frame",nil,edit)
    edit.cooldownDemo=demo
    fixed(demo,260,5,85,gold.."PREVIEW","CENTER")
    demo:SetSize(360,74);demo:SetPoint("TOPLEFT",130,-233)
    fill(demo,.045,.086,.125,1)
    local sample=CreateFrame("Frame",nil,demo)
    sample:SetSize(50,50);sample:SetPoint("TOPLEFT",17,-15)
    demo.sample=sample
    sample.icon=fill(sample,1,1,1)
    sample.icon:SetTexture((select(3,GetSpellInfo(UI.classSpec[2]))))
    local status=fixed(demo,86,17,158,"")
    rect(demo,86,46,158,5,.02,.03,.05)
    local bar=rect(demo,86,46,1,5,.3,.85,.77);bar:SetDrawLayer("ARTWORK")
    local function restart() demo.start=GetTime() end
    control(demo,262,28,84,"Replay",restart,"Test without casting a spell")
    demo:SetScript("OnShow",restart)
    demo:SetScript("OnUpdate",function()
        local now=GetTime()
        local fx=db.hud.cooldownFx
        local left=math.max(0,3-(now-(demo.start or now))%(3.8+fx.length/1000))
        UI.cooldownIcon(sample,now,left,3,nil,nil,nil,"sample")
        local tint=palette[fx.color]
        bar:SetWidth(math.max(1,158*(1-left/3)))
        bar:SetTexture(tint[3],tint[4],tint[5],1)
        local label=left>0 and ("Cooling down  %.1fs"):format(left) or tint[2].."Ready"
        if label~=demo.caption then status:SetText(label);demo.caption=label end
    end)
    demo:Hide()
    edit.note=fixed(edit,130,309,361,"")
    edit.hiddenPreview=control(edit,108,354,105,"Show hidden",function()
        if valid() then UI.peek=not UI.peek;applyLayout();render() end
    end,"Preview hidden panels without enabling them")
    edit.status=fixed(edit,347,327,143,"","RIGHT")
    local filter=CreateFrame("EditBox",nil,edit);edit.filter=filter
    filter:SetSize(185,22);filter:SetPoint("TOPLEFT",130,-325)
    filter:SetFontObject(GameFontHighlight);filter:SetAutoFocus(false)
    filter:SetMaxLetters(32);filter:SetTextInsets(7,4,0,0);fill(filter,.056,.097,.142,1)
    filter.hint=fixed(filter,7,2,172,muted.."Find a setting")
    edit.clearFilter=control(edit,317,325,24,"X",function()
        filter:SetText("");filter:ClearFocus()
    end,"Clear setting search")
    local function jump(advance)
        if not valid() or filter.busy then return end
        local query=(filter:GetText() or ""):lower():match("^%s*(.-)%s*$")
        show(filter.hint,query=="")
        filter.found=nil
        local items=edit.items or {}
        if query~="" then
            local start=advance and (filter.index or 0) or 0
            for i=1,#items do
                local j=(start+i-1)%#items+1
                if items[j].label:lower():find(query,1,true) then
                    filter.found=j;UI.page=math.ceil(j/10);break
                end
            end
        end
        filter.index=filter.found
        render()
    end
    filter:SetScript("OnTextChanged",function() jump(false) end)
    filter:SetScript("OnEnterPressed",function() jump(true) end)
    filter:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
    edit.preview=control(edit,8,354,97,"Preview",preview,"Toggle sample data")
    edit.undo=control(edit,216,354,55,"Undo",undo)
    edit.reset=control(edit,274,354,73,"Defaults",function() restore(layoutDefaults()) end,"Preview default layout")
    edit.cancel=control(edit,350,354,66,"Cancel",function() close(false) end)
    edit.apply=control(edit,419,354,71,"|cff76ebceApply",function() close(true) end)
    edit.apply.bg:SetTexture(.04,.26,.23,.99)
    local presetName=CreateFrame("EditBox",nil,edit)
    edit.presetName=presetName
    presetName:SetAutoFocus(false);presetName:SetFontObject(GameFontHighlight)
    presetName:SetMaxLetters(24);presetName:SetTextInsets(6,6,0,0)
    presetName:SetSize(199,22);presetName:SetPoint("TOPLEFT",287,-132)
    presetName:SetFrameLevel(edit.rows[4].value:GetFrameLevel()+5)
    fill(presetName,.12,.19,.27,1);presetName:Hide()
    presetName:SetScript("OnEnterPressed",UI.saveName)
    presetName:SetScript("OnEscapePressed",function() render() end)
    edit.entry=CreateFrame("EditBox",nil,edit)
    local input=edit.entry
    input:SetAutoFocus(false);input:SetSize(128,22);input:SetFontObject(GameFontHighlight)
    input:SetNumeric(true);input:SetMaxLetters(7);input:SetTextInsets(5,5,0,0)
    fill(input,.12,.19,.27,1);input:Hide()
    input:SetScript("OnEscapePressed",function(self) self:ClearFocus();self:Hide() end)
    input:SetScript("OnEnterPressed",function(self)
        local id=tonumber(self:GetText()) or 0
        if id>0 and not GetSpellInfo(id) then edit.note:SetText("|cffff937aUnknown spell ID");return end
        self:ClearFocus();self:Hide()
        change(function() db.hud.watch[self.index]=id end)
    end)
    edit:Hide()
end


local function settings()
    local h=db.hud
    local items={}
    local function item(label,value,fn,tip,action)
        items[#items+1]={label=label,value=tostring(value),fn=fn,tip=tip,action=action}
    end
    local function toggle(c,k,name,tip)
        item(name,c[k] and mint.."On" or muted.."Off",function() change(function() c[k]=not c[k] end) end,tip)
        items[#items].switch=true;items[#items].on=c[k]
    end
    local function numberOpt(c,k,name,min,max,step,suffix)
        item(name,c[k]..(suffix or ""),function(d)
            change(function() c[k]=clamp(c[k]+step*d,min,max) end)
        end)
    end
    local function selectOpt(c,k,name,values)
        item(name,values[c[k]],function(d)
            change(function() c[k]=(c[k]-1+d)%#values+1 end)
        end)
        if #values<=33 then items[#items].choices=values;items[#items].index=c[k] end
    end
    local colorsList={}
    for i,a in ipairs(palette) do colorsList[i]=a[2]..a[1] end
    local key=mapping[section]
    local c=key and cfg(key)
    local note="Use + / - or scroll a setting to adjust."
    if section=="Home" then return items,"Select a module or click a HUD panel." end
    if key=="classHUD" or key=="petCommands" or key=="formCommands" then
        local info=key=="classHUD"
        selectOpt(c,"mode","Display",{"Clean view","Always","Off"})
        item("Scale",math.floor(c.scale*100+.5).."%",function(d)
            change(function() c.scale=clamp(math.floor(c.scale*100+.5)+5*d,50,160)/100 end)
        end)
        if info then numberOpt(c,"width","Panel width",200,450,10," px")
        else numberOpt(c,"columns","Columns",1,10,1) end
        numberOpt(c,"size",info and "Cell height" or "Button size",18,60,1," px")
        numberOpt(c,"gap","Spacing",0,10,1," px")
        toggle(c,"labels","Show header")
        toggle(c,"timers","Cooldown text")
        numberOpt(c,"opacity","Opacity",20,100,5,"%")
        numberOpt(c,"fontSize","Text size",9,18,1," px")
        toggle(c,"minimal","Minimalist")
        local accents={"Class / HUD"}
        for _,name in ipairs(colorsList) do accents[#accents+1]=name end
        selectOpt(c,"accent","Accent",accents)
        toggle(c,"outline","Text outline")
        selectOpt(c,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
        if key=="petCommands" or info and UI.class=="HUNTER" then toggle(c,"petInfo","Pet resource") end
        if key~="classHUD" or rogue or UI.class=="DRUID" then toggle(c,"keys","Slot numbers") end
        item("Pet frame","Open",function() UI.openPage("Pet") end,nil,true)
        item("Class spells","Watch list",function() UI.openPage("Watch list") end,nil,true)
        item("Pet controls","Open",function() UI.openPage("Pet actions") end,nil,true)
        item("Forms / stances","Open",function() UI.openPage("Forms") end,nil,true)
        return items,info and UI.className.."   •   Uses class resources or Watch list." or "Original controls stay available. Unlock to move."
    end
    if section=="Performance" then
        item("Addon memory","Apply + open",function()
            if valid() then close(true);UI.memoryWindow(true) end
        end,"Compare addon memory every 30 seconds outside combat. Close the window to stop.",true)
        item("Lag report","Print in chat",function() UI.stallReport(false) end,"Capture a reading now",true)
        item("HUD timing",UI.perf and "End test" or "Start 90s test",function()
            if UI.perf then UI.endPerf() else UI.startPerf() end
            render()
        end,"Measure the Ledger update loop",true)
        return items,"/ledger memory   •   /ledger lag   •   /ledger perf"
    end
    if section=="Docking" then
        toggle(h,"linkEdges","Auto dock","Keep dropped items attached to nearby edges. Off pauses existing links. Hold Alt to detach on drop.")
        numberOpt(h,"edgeSnap","Snap range",0,32,1," px")
        numberOpt(h,"barGap","Dock gap",0,20,1," px")
        local entries={{"buffs","Buffs"},{"dungeons","Dungeons"}}
        local names={}
        for _,v in ipairs(UI.lookTargets) do entries[#entries+1]=v end
        for i=1,6 do
            local bar=cfg("bar"..i)
            for j=1,bar.count do
                if bar.pins[j] then entries[#entries+1]={"bar"..i..":"..j,"Bar "..i.." slot "..j} end
            end
        end
        for _,v in ipairs(entries) do names[v[1]]=v[2] end
        table.sort(entries,function(a,b)
            local a1,b1=h.dockLinks[a[1]]~=nil,h.dockLinks[b[1]]~=nil
            if a1~=b1 then return a1 end
            return a[2]<b[2]
        end)
        for _,v in ipairs(entries) do
            local id,label=v[1],v[2]
            local link=h.dockLinks[id]
            local parent=link and (names[link.to] or link.to)
            item(label,h.dockOff[id] and muted.."Off" or link and mint..parent or "On",function()
                change(function()
                    h.dockOff[id]=not h.dockOff[id] or nil
                    if h.dockOff[id] then h.dockLinks[id]=nil end
                end)
            end,parent and ("Docked "..link.side.." "..parent..". Click to detach and disable.") or "Allow automatic edge docking for "..label)
        end
        return items,"Gold guide attaches. Alt-drop releases."
    end
    if section=="Dungeons" then
        local c=h.dungeons
        item("Dungeon browser","Apply + open",function() if valid() then close(true);UI.toggleDungeons(true) end end,"Save edits and browse dungeons",true)
        item("Game finder","Apply + open",function() if valid() then close(true);UI.nativeFinder() end end,"Choose roles and join in the game finder",true)
        numberOpt(c,"scale","Window scale",.65,1.5,.05)
        toggle(c,"compact","Start minimized","Show just the live queue and instance status")
        toggle(c,"level","My level only","Filter by the client level range when available")
        toggle(c,"pins","Favorites first","List starred dungeons first")
        selectOpt(c,"eye","Finder icon",{"Lower left","Lower right","Top left","Top right","Original"})
        toggle(c.tracker,"enabled","Boss tracker","Replace dungeon objectives in Clean view.")
        numberOpt(c.tracker,"scale","Tracker scale",.6,1.6,.05)
        toggle(c.tracker,"rewards","Show rewards","Keep rewards visible even with the boss list collapsed.")
        toggle(c.tracker,"questSlot","Use quest position","Swap in dungeon objectives until the run ends. Turn off to drag the dungeon tracker separately.")
        return items,"/ledger dungeons   •   /ledger finder"
    end
    if section=="Nameplates" then
        local set=h.nameplates
        local k=UI.platePick or 1
        local p=set[k]
        local function color(key,name) selectOpt(p,key,name,colorsList) end
        item("Unit type",UI.plateKinds[k],function(d)
            UI.platePick=(k-1+d)%4+1;render()
        end,"Each type has its own style. The sample animates even when disabled.")
        toggle(set,"enabled","Replace nameplates","Applies to visible NPCs. Player nameplates stay native.")
        toggle(p,"enabled","Replace this type","Turn off to restore the native plate.")
        numberOpt(p,"width","Width",100,320,4," px")
        numberOpt(p,"height","Bar height",6,32,1," px")
        numberOpt(p,"scale","Scale",55,150,5,"%")
        numberOpt(p,"offset","Vertical offset",-32,32,2," px")
        numberOpt(p,"opacity","Opacity",25,100,5,"%")
        selectOpt(p,"style","Bar style",UI.plateStyles)
        color("color","Health color")
        selectOpt(p,"bar","Health bar",{"Always","Injured","Name only"})
        selectOpt(p,"values","Health text",{"Off","Current","Percent","Both","Current / max"})
        selectOpt(p,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
        numberOpt(p,"fontSize","Text size",9,20,1," px")
        color("ink","Text color")
        toggle(p,"outline","Outline")
        toggle(p,"level","Level")
        toggle(p,"delta","Level difference")
        toggle(p,"rank","Enemy rank","Boss, Elite, Rare and Rare+ (rare elite)")
        toggle(p,"target","Target highlight")
        toggle(p,"quest","Quest indicator","Gold Q marks known active quest targets.")
        toggle(p,"marker","Raid marker")
        toggle(p,"threat","Threat colors","Rising threat changes color. Tanking adds AGGRO.")
        color("rising","Rising threat")
        color("aggro","Aggro")
        numberOpt(p,"animation","Health smoothing",0,800,40," ms")
        toggle(p,"trail","Damage / heal trail")
        toggle(p,"casts","Cast bar")
        numberOpt(p,"castHeight","Cast height",10,24,1," px")
        toggle(p,"interrupt","Interrupt hints","KICK means interruptible. LOCK means protected. Unconfirmed casts use the normal color.")
        color("castColor","Normal cast")
        color("kick","Interruptible")
        color("shield","Protected cast")
        item("Buffs / debuffs","Open",function() UI.openPage("Debuffs") end,"Configure the attached aura rows and vulnerability labels.",true)
        selectOpt(p,"detail","Crowd detail",{"Smart","Full","Minimal"})
        item("Preview as",UI.previewCrowd and "Nearby" or "Target",function()
            UI.previewCrowd=not UI.previewCrowd;render()
        end,"Smart keeps full detail on bosses and your target. Minimal hides health numbers and nearby aura rows.")
        selectOpt(set,"priority","Next after kill",{"Off","Highest max HP","Lowest HP","Highest HP %","Closest band","Casting first"})
        toggle(set,"engaged","In combat only","NEXT marks a candidate. Click its plate or bind Echo Ledger in Key Bindings to acquire the nearest enemy.")
        toggle(set,"neutral","Include neutrals")
        numberOpt(set,"window","Marker duration",2,12,1," sec")
        item("Reset this type","Reset",function() change(function() set[k]=UI.plateDefaults(k) end) end,"Restore this unit type.",true)
        item("Style bundle",UI.plateStyles[p.style],UI.plateLook,"Applies style, colors, segments and focus shape. Undo restores your previous settings.")
        color("trim","Accent color")
        numberOpt(p,"segments","Sections",1,12,1)
        toggle(p,"reverse","Fill from right")
        numberOpt(p,"trackAlpha","Background",0,95,5,"%")
        numberOpt(p,"frameSize","Border width",0,3,1," px")
        color("frameTint","Border color")
        selectOpt(p,"focus","Target shape",{"Underline","Corners","Frame","Arrows"})
        item("Target color",p.focusColor==0 and "HUD accent" or colorsList[p.focusColor],function(d)
            change(function() p.focusColor=(p.focusColor+d)%(#colorsList+1) end)
        end)
        numberOpt(p,"dim","Non-target opacity",20,100,5,"%")
        numberOpt(p,"low","Low health at",0,60,5,"%")
        color("lowTint","Low health color")
        toggle(p,"lowTick","Threshold line","Shows the low health boundary when the threshold is above zero.")
        numberOpt(p,"nameGap","Name spacing",0,16,1," px")
        selectOpt(p,"nameAlign","Name alignment",{"Left","Center","Right"})
        selectOpt(p,"valueAlign","HP alignment",{"Left","Center","Right"})
        color("loss","Damage trail")
        color("gain","Healing trail")
        numberOpt(p,"castGap","Cast spacing",2,18,1," px")
        toggle(p,"seconds","Cast countdown")
        selectOpt(p,"powerMode","Resource strip",{"Off","Target only","All visible"})
        numberOpt(p,"powerHeight","Resource height",3,24,1," px")
        numberOpt(p,"powerGap","Resource gap",3,16,1," px")
        selectOpt(p,"powerFormat","Power numbers",{"Current / max","Current","Percent","Current + %","Missing","Off"})
        local powerColors={"Automatic"}
        for _,name in ipairs(colorsList) do powerColors[#powerColors+1]=name end
        selectOpt(p,"powerTint","Resource fill",powerColors)
        color("powerInk","Resource text")
        numberOpt(p,"powerFont","Resource font",9,18,1," px")
        selectOpt(p,"powerAlign","Resource align",{"Left","Center","Right"})
        toggle(p,"powerLabel","Power name")
        toggle(p,"commonRanks","Normal ranks","Also label normal, trivial and minor creatures.")
        toggle(p,"powerReverse","Power from right")
        toggle(p,"shortValues","Short HP / power")
        return items,UI.page>=7 and "Power needs unit data. Text starts at 9 px." or UI.plateKinds[k].."   •   Uses visible game nameplates."
    end
    if section=="Colors" then
        selectOpt(h,"accent","Accent",colorsList)
        selectOpt(h,"grade","Color grade",{"Natural","Warm","Cool","Twilight","Forest","Mono"})
        numberOpt(h,"saturation","Saturation",0,175,5,"%")
        numberOpt(h,"brightness","Brightness",65,135,5,"%")
        numberOpt(h,"contrast","Contrast",80,110,5,"%")
        for i,k in ipairs({"red","green","blue"}) do
            item("Custom "..k,h[k],function(d)
                change(function() h[k]=clamp(h[k]+d*(IsShiftKeyDown and IsShiftKeyDown() and 1 or 5),0,255);h.accent=19 end)
            end,"Select Custom automatically. Hold Shift for steps of one.")
        end
        item("Reset colors","Reset",function() change(function()
            h.grade=1;h.saturation=100;h.brightness=100;h.contrast=100
            h.buttonText=1;h.red=128;h.green=222;h.blue=238;h.accent=UI.classSpec[1]
        end) end,"Restore the class accent and neutral grade",true)
        local inks={"Default"}
        for _,name in ipairs(colorsList) do inks[#inks+1]=name end
        selectOpt(h,"buttonText","Button text",inks)
        return items,"Affects HUD colors. Shift adjusts RGB by 1."
    end
    if section=="Party & raid" then
        local keys={"party","raid","group"}
        local i=UI.groupKey=="raid" and 2 or UI.groupKey=="group" and 3 or 1
        local g=h[keys[i]]
        item("Panel",({"Party","Raid","Group menu"})[i],function(d)
            UI.groupKey=keys[(i-1+d)%3+1];UI.page=1;render()
        end)
        if i<3 then selectOpt(g,"mode","Show frames",{"Clean view","Always","Off"}) end
        numberOpt(g,"scale","Scale",.5,1.6,.05)
        numberOpt(g,"opacity","Opacity",20,100,5,"%")
        if i<3 then
            numberOpt(g,"columns","Columns",1,i==1 and 5 or 8,1)
            numberOpt(g,"width","Member width",110,270,5)
            numberOpt(g,"height","Member height",24,72,2)
            numberOpt(g,"gap","Spacing",0,16,1)
            toggle(g,"power","Resource bars")
            selectOpt(g,"values","Health",{"Percentage","Current","Name only"})
            toggle(g,"classColor","Class colors")
            numberOpt(g,"low","Low health",0,90,5,"%")
            toggle(g,"tags","Rank and group")
            toggle(g,"target","Target highlight")
            numberOpt(g,"fontSize","Text size",9,16,1)
            selectOpt(g,"typeface","Typeface",{"Consolas","Friz","Arial"})
            if i==1 then
                toggle(g,"replace","Hide native party")
                toggle(g,"current","HP beside %")
                toggle(g,"resourceText","Resource numbers")
                numberOpt(g,"resourceHeight","Resource height",10,24,1," px")
                toggle(g,"benefits","Party buffs")
                toggle(g,"harmful","Party debuffs")
                numberOpt(g,"auraCount","Max effects",0,6,1)
                numberOpt(g,"auraSize","Effect size",14,30,1," px")
                toggle(g,"auraTimers","Effect timers")
            end
        end
        toggle(g,"minimal","Minimal")
        return items,"Drag the preview. Left-click live members to target, right-click for options."
    end
    if section=="Action bars" then
        UI.barPick=UI.barPick or 1
        key="bar"..UI.barPick;c=cfg(key)
        item("Bar",UI.barPick.."  "..barNames[UI.barPick],function(d)
            UI.barPick=(UI.barPick-1+d)%6+1;render()
        end,"Select a row. Main follows the current page. Extra can mirror the standalone DragonUI bar.")
        item("Replace originals",customBar(key) and mint.."On" or muted.."Off",function()
            change(function()
                local enable=not customBar(key)
                h.barsOnly=false
                if h.replace then h.original["Main bar"]=enable;h.original["Extra bars"]=enable
                else h.barsOnly=enable;h.original["Main bar"]=nil;h.original["Extra bars"]=nil end
            end)
        end,"Switch all standard bars together. Original slot contents and bindings stay in WoW.")
    end
    if section=="Clean panels" then
        local ids={"progress","pet"}
        UI.panelID=UI.panelID or 1
        key=ids[UI.panelID];c=cfg(key)
        item("Panel",({"XP and rep","Pet"})[UI.panelID],function(d) UI.panelID=(UI.panelID-1+d)%#ids+1;render() end)
    end
    if section=="Totems" then
        UI.selected=UI.selected or 1
        key="totem"..UI.selected;c=cfg(key)
        item("Button","#"..UI.selected.." of 6",function(d) UI.selected=(UI.selected-1+d)%6+1;render() end)
    end
    if c then
        if section=="Totems" and UI.usingRack() then
            item("Element",({"Fire","Earth","Water","Air","Call","Recall"})[UI.selected],function() end,"Appears when learned.")
        elseif key=="map" or key=="run" then
            local group=replacement[key]
            local custom=replacing(group) or not c.hidden
            item("Display",custom and mint.."Echo Ledger" or muted.."Original",function()
                change(function()
                    h.original[group]=h.replace and not custom or nil
                    c.hidden=h.replace or custom
                end)
            end,"Use the custom panel or restore the game's panel.")
        elseif key=="plates" and h.replace then
            toggle(c,"clean","Visible")
        elseif key=="progress" and h.replace then
            item("Replace XP",h.original["XP and rep"] and mint.."On" or muted.."Off",function()
                change(function() h.original["XP and rep"]=not h.original["XP and rep"];c.hidden=true end)
            end,"Switch between the original and custom XP bars.")
        elseif key=="quests" and h.replace then
            item("Replace tracker",h.original.Quests and mint.."On" or muted.."Off",function()
                change(function() h.original.Quests=not h.original.Quests;c.hidden=true end)
            end,"Toggle between the native and Echo Ledger tracker.")
        elseif replacing(replacement[key]) or (key=="player" and replacing("Cast and power")) then
            item("Visible",mint.."Clean view",function() section="Original UI";UI.page=1;render() end,"Managed in Original UI",true)
        else item("Visible",c.hidden and muted.."Off" or mint.."On",function() change(function() c.hidden=not c.hidden end) end) end
        item("Scale",math.floor(c.scale*100+.5).."%",function(d)
            change(function() c.scale=clamp(math.floor(c.scale*100+.5)+5*d,50,160)/100 end)
        end)
        numberOpt(c,"opacity","Opacity",20,100,5,"%")
        if key=="map" then
            numberOpt(c,"size","Map size",100,360,8," px")
            selectOpt(c,"shape","Shape",{"Square","Round"})
            toggle(c,"zone","Zone name");toggle(c,"clock","Server clock")
            toggle(c,"coords","Coordinates");toggle(c,"border","Border")
            selectOpt(c,"accent","Accent",colorsList)
            numberOpt(c,"fontSize","Text size",9,16,1," px")
            note="Drag the map or scroll over it to resize."
        elseif key=="run" then
            numberOpt(c,"width",c.dock and "Detached width" or "Panel width",210,460,10," px")
            toggle(c,"ash","Soul Ash");toggle(c,"shards","Soul Shards")
            toggle(c,"rez","Resurrections");toggle(c,"gauge","Progress bar")
            toggle(c,"bonus","Bonus / status");toggle(c,"buttons","Shortcuts")
            item("Dock to map",c.dock and mint.."On" or muted.."Off",function()
                change(function() c.dock=not c.dock;h.dockLinks.run=nil end)
            end,"Matches the minimap width. Drag away to detach or drop below the map to dock again.")
            toggle(c,"compact","Compact","One currency row above the percentage bar. Hover for run details. Disable to show shortcuts.");toggle(c,"labels","Text labels")
            numberOpt(c,"barHeight","Bar height",2,22,1," px")
            numberOpt(c,"fontSize","Text size",9,17,1," px")
            selectOpt(c,"accent","Accent",colorsList);toggle(c,"border","Border")
            toggle(c,"coins","Gold / silver / copper")
            note="Live run totals. Use Sample data to preview."
        elseif section=="Totems" then
            local spells={}
            for _,id in ipairs(totemIDs) do if UI.known[id] or id==c.spell then spells[#spells+1]=id end end
            local function cycle(list,current,d)
                for j,k in ipairs(list) do if k==current then return list[(j-1+d)%#list+1] end end
                return list[1]
            end
            local name=GetSpellInfo(c.spell) or "Totem"
            if UI.usingRack() then
                item("Set totem","Use arrow",function() end,"Close settings and click the arrow above a totem.")
            else item("Spell",name,function(d)
                change(function() c.spell=cycle(spells,c.spell,d) end)
            end,name..(UI.known[c.spell] and " (learned)" or " (not learned)")) end
            item("Key",c.bind~="" and c.bind or "Unbound",function(d)
                change(function() c.bind=cycle(bindingOptions(c.bind),c.bind,d) end)
            end,"Available number-row keys. No existing bindings are replaced.")
            numberOpt(c,"size","Button size",14,72,2)
            selectOpt(c,"look","Display",{"Icon","Name","Both"})
            toggle(c,"keyText","Show shortcut","Hidden automatically on small buttons. The key stays bound.")
            item("Copy appearance","All totems",function()
                change(function()
                    for i=1,6 do
                        local dest=h["totem"..i]
                        dest.look=c.look;dest.keyText=c.keyText;dest.nameWidth=c.nameWidth
                        dest.size=c.size;dest.scale=c.scale;dest.opacity=c.opacity
                    end
                end)
            end,"Copy style and size without changing spells or keybinds.",true)
            numberOpt(c,"nameWidth","Name width",48,180,4," px")
            toggle(c,"timer","Countdown");toggle(c,"motion","Pulse and flash")
            toggle(h,"rack","Totem flyouts","Use the game’s totem sets in Clean view.")
            if UI.usingRack() then
                item("Position","Dock all",function()
                    change(function() for n=1,6 do cfg("totem"..n).rackMoved=nil end end)
                end,"Return all six totem buttons to the row above the action bars.",true)
            end
            note=UI.usingRack() and "Arrow selects. Main button casts." or "Orange = cooldown. Green = active."
        elseif key=="meter" then
            toggle(c,"compact","Compact rows");numberOpt(c,"maxRows","Row limit",1,29,1)
            toggle(c,"icons","Spell icons");toggle(c,"bars","Damage bars")
            toggle(c,"amount","Total column");toggle(c,"rate","Rate column");toggle(c,"share","Share column")
            local options={"By mode"}
            for _,label in ipairs(colorsList) do options[#options+1]=label end
            selectOpt(c,"color","Bar color",options)
            selectOpt(c,"barStyle","Bar style",{"Full row","Underline","Ribbon"})
            numberOpt(c,"barAlpha","Bar opacity",10,100,5,"%")
            selectOpt(c,"barBasis","Bar length",{"Top source","Total share"})
            numberOpt(c,"width","Width",320,1000,10);numberOpt(c,"height","Height",170,800,10)
            toggle(h.healFX,"efficiency","Heal efficiency","Healing tab percentage shows effective healing divided by raw healing instead of share.")
            item("Healing visuals","Open",function() UI.openPage("Vitals");UI.page=2;render() end,"Floating numbers, colors and incoming heals.",true)
        elseif key=="stats" then
            selectOpt(db,"page","Stats page",pageNames())
            selectOpt(c,"layout","Layout",{"Grid","List","Wide","Vitals only"})
            toggle(c,"vitals","Resource bars");toggle(c,"percent","Percentages")
            toggle(c,"stripes","Striped rows");numberOpt(c,"spacing","Row height",19,34,1," px")
            numberOpt(h,"low","Low health",5,90,5,"%")
        elseif section=="Action bars" then
            numberOpt(c,"count","Buttons",1,12,1)
            numberOpt(c,"columns","Columns",1,12,1)
            numberOpt(c,"size","Icon size",20,64,1," px")
            numberOpt(c,"gap","Spacing",0,16,1," px")
            toggle(c,"flow","Auto stack","Drag to detach. Enable again to reset the position.")
            toggle(c,"snap","Snap on drop","Hold Alt while releasing to bypass snapping.")
            numberOpt(h,"edgeSnap","Snap range",0,32,1," px")
            numberOpt(h,"barGap","Stack gap",0,20,1," px")
            numberOpt(h,"snap","Grid step",0,32,1," px")
            toggle(c,"reverse","Reverse order")
            item("Source",c.external and "DragonUI extra" or c.paged and "Current page" or "Fixed slots",function(d)
                change(function()
                    local n=DragonUI_ExtraBarButton1 and 3 or 2
                    local id=((c.external and 2 or c.paged and 1 or 0)+d)%n
                    c.external=id==2;c.paged=id==1
                end)
            end,"Current page follows the game's main action buttons, including stance and stealth.")
            numberOpt(c,"slot","First fixed slot",1,109,1)
            toggle(c,"editSlots","Shift-drag spells","Only outside combat while locked. Drag from spellbook to place.")
            toggle(c,"showEmpty","Empty slots")
            toggle(c,"keys","Key labels")
            toggle(c,"numbers","Slot labels")
            toggle(c,"stacks","Item counts")
            toggle(c,"timer","Cooldown text")
            toggle(c,"progress","Cooldown line")
            toggle(c,"usable","Range and mana")
            numberOpt(c,"zoom","Icon crop",0,16,1,"%")
            numberOpt(c,"shade","Background",0,100,5,"%")
            toggle(c,"stroke","Border")
            local options={"Theme"}
            for _,label in ipairs(colorsList) do options[#options+1]=label end
            selectOpt(c,"accent","Accent",options)
            item("Shortcuts","Next page",function() UI.page=4;render() end,"Set an extra shortcut for an individual button.",true)
            local pick=math.min(c.count,UI.keyPick or 1)
            item("Button number",pick,function(d) UI.keyPick=(pick-1+d)%c.count+1;render() end,"Button number in source order.")
            item("Extra shortcut",c.bindings[pick] or "Unbound",function(d)
                local list=bindingOptions(c.bindings[pick] or "")
                local index=1
                for j,k in ipairs(list) do if k==c.bindings[pick] then index=j end end
                local value=list[(index-1+d)%#list+1]
                change(function() c.bindings[pick]=value~="" and value or nil end)
            end,"Available number-row keys only. Apply to activate.")
            item("Clear shortcut","Unbind",function() change(function() c.bindings[pick]=nil end) end,"Remove only the extra Echo Ledger shortcut.",true)
            item("Loose buttons","Dock all",function() change(function() c.pins={} end) end,"Return detached buttons to this row.",true)
            note="Drag a bar or icon. Shift-drag one. Alt skips snap."
        elseif key=="progress" or key=="quests" then
            if key=="progress" then
                numberOpt(c,"width","Width",72,1800,10," px")
                numberOpt(c,"rowHeight","Row height",4,64,1," px")
                selectOpt(c,"secondary","Second row",{"Auto","Reputation","Rested","Off"})
                toggle(c,"restOverlay","Rested overlay")
                numberOpt(c,"padding","Padding",0,16,1," px")
                numberOpt(c,"gap","Row gap",0,16,1," px")
                numberOpt(c,"ticks","XP segments",0,20,1)
                toggle(c,"reverse","Fill from right")
                local tints={"Default",unpack(colorsList)}
                selectOpt(c,"xpTint","XP color",tints);selectOpt(c,"repTint","Rep color",tints)
                selectOpt(c,"restTint","Rested color",colorsList)
                numberOpt(c,"fillAlpha","Fill opacity",10,100,5,"%")
                numberOpt(c,"bg","Background",0,100,5,"%");toggle(c,"border","Border")
                toggle(c,"labels","Show text");toggle(c,"level","Show level")
                selectOpt(c,"amount","Values",{"Compact","Exact","Off"})
                toggle(c,"percent","Percentage");toggle(c,"remaining","Show remaining")
                selectOpt(c,"align","Alignment",{"Left","Center","Right"})
                selectOpt(c,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
                numberOpt(c,"fontSize","Text size",8,30,1," px");toggle(c,"outline","Outline")
            else numberOpt(c,"width","Width",c.targets and 130 or 230,450,10) end
            item("Auto dock",autoDock(key,c) and mint.."On" or muted.."Off",function()
                change(function() c.dock=not autoDock(key,c);h.dockLinks[key]=nil end)
            end,"Drag to detach. Enable to snap back.")
            note="Dock below Character."
            if key=="quests" then
                numberOpt(c,"rows","Rows per page",2,20,1)
                numberOpt(c,"spacing","Line spacing",14,34,1," px")
                numberOpt(c,"fontSize","Text size",10,21,1," px")
                selectOpt(c,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
                toggle(c,"outline","Outline")
                toggle(c,"level","Show level")
                local mode=c.targets and 3 or c.objectives and 1 or 2
                item("Quest mode",({"Full","Titles only","Target + count"})[mode],function(d)
                    change(function()
                        local pick=(mode-1+d)%3+1
                        c.targets=pick==3;c.objectives=pick~=2
                        if not c.targets then c.width=math.max(c.width,230) end
                    end)
                end,"Target + count hides headers and puts one objective on each line.")
                toggle(c,"complete","Show completed");toggle(c,"group","Keep together")
                toggle(c,"hideEmpty","Hide when empty");toggle(c,"header","Header")
                toggle(c,"log","Quest log button");toggle(c,"border","Border")
                numberOpt(c,"bg","Background",0,100,5,"%")
                numberOpt(c,"indent","Indent",0,40,2," px")
                selectOpt(c,"titleColor","Quest title",colorsList)
                selectOpt(c,"taskColor","Objectives",colorsList)
                selectOpt(c,"doneColor","Completed",colorsList)
                local inks={"Follow text"}
                for _,label in ipairs(colorsList) do inks[#inks+1]=label end
                selectOpt(c,"countTint","Number color",inks)
                toggle(c,"gradient","Count gradient","Color only the numbers by progress. Overrides Number color when on.")
                if c.gradient then
                    selectOpt(c,"lowTint","Start (0%)",colorsList)
                    selectOpt(c,"midTint","Halfway (50%)",colorsList)
                    selectOpt(c,"highTint","Complete (100%)",colorsList)
                end
                note="Sample data previews number colors."
            end
        elseif key=="alerts" or key=="plates" then
            numberOpt(c,"limit","Max icons",1,10,1);numberOpt(c,"size","Icon size",20,60,1)
            numberOpt(c,"gap","Spacing",0,18,1)
            if key=="alerts" then
                if shaman then toggle(c,"totems","Shaman totems") end;toggle(c,"procs","Proc flashes")
                toggle(c,"buffs","Player buffs");toggle(c,"cooldowns","Cooldowns")
                selectOpt(h,"filter","Buff filter",{"Watch list","Timed buffs"})
                numberOpt(h,"warning","Expiry warning",1,10,1," sec")
                numberOpt(h,"pulseSpeed","Pulse speed",3,16,1)
                numberOpt(h,"flashTime","Proc duration",5,50,5," x 0.1s")
                selectOpt(c,"flow","Grow toward",{"Right","Left"})
                toggle(c,"casts","Live casts","C marks the actual cast countdown in seconds.")
                note="Edit spell IDs on the Watch list tab."
            else
                toggle(c,"mine","My debuffs only");toggle(c,"attach","Follow target plate")
                toggle(c,h.replace and "nearbyClean" or "nearby","Other enemies","Up to 12 other visible plates with native unit tokens.")
                toggle(c,"watchOnly","Watch list only")
                numberOpt(c,"yOffset","Plate offset",-80,120,2)
                selectOpt(c,"flow","Grow toward",{"Right","Left"})
                toggle(c,"level","Enemy level")
                toggle(c,"delta","Level difference")
                toggle(c,"rank","Enemy rank","Boss, Elite, Rare and Rare elite")
                toggle(c,"weak","Vulnerability","Displays explicit school vulnerability or a uniquely lowest reported resistance.")
                toggle(c,"buffs","Buff row")
                toggle(c,"debuffs","Debuff row")
                toggle(c,"times","Time remaining")
                item("Detail preset",({"Balanced","Level only","My effects","Detailed"})[c.detail or 1],function(d)
                    change(function()
                        c.detail=((c.detail or 1)-1+d)%4+1
                        c.level=true;c.delta=c.detail~=2;c.rank=c.detail~=2
                        c.buffs=c.detail==1 or c.detail==4;c.debuffs=c.detail~=2
                        c.weak=c.detail~=2;c.times=c.detail~=2;c.mine=c.detail==3
                        c.limit=({5,1,3,7})[c.detail];c.size=({24,20,20,28})[c.detail]
                    end)
                end,"Balanced, level only, my effects, detailed")
                local effects={"Both","Debuffs only","Buffs only","None"}
                selectOpt(c,"targetEffects","Target icons",effects)
                selectOpt(c,"otherEffects","Nearby icons",effects)
                selectOpt(c,"iconMode","Icon style",{"Compact row","Two rows","Plain rows"})
                numberOpt(c,"badMax","Debuff limit",1,10,1)
                numberOpt(c,"goodMax","Buff limit",1,10,1)
                toggle(c,"badFirst","Debuffs first")
                toggle(c,"timedOnly","Timed effects only")
                toggle(c,"stacks","Stack counts")
                numberOpt(c,"expire","Timer below",0,15,1," sec")
                numberOpt(c,"zoom","Icon crop",0,18,1,"%")
                numberOpt(c,"dimIcons","Icon brightness",35,100,5,"%")
                selectOpt(c,"buffTint","Buff stripe",colorsList)
                selectOpt(c,"badTint","Debuff stripe",colorsList)
                toggle(c,"commonRanks","Normal ranks","Also label normal, trivial and minor creatures.")
                note="Compact icons are 5 px smaller. Timer 0 shows all durations."
            end
            toggle(c,"combat","Combat only")
        else
            numberOpt(c,"width","Width",218,400,8)
            toggle(c,"portrait","Portrait");toggle(c,"power","Resource")
            toggle(c,"percent","Percentages");toggle(c,"cast","Cast progress")
            if key=="pet" then
                toggle(c,"petTarget","Pet target")
                if UI.class=="HUNTER" then toggle(c,"mood","Pet happiness") end
                item("Commands","Pet actions",function() UI.openPage("Pet actions") end,"Configure the pet action bar.",true)
            end
            if key=="player" then toggle(c,"headerCast","Cast in header","Temporarily use the name row so health, mana and buffs stay in place.") end
            toggle(c,"shield","Known absorbs");selectOpt(c,"color","Health color",colorsList)
            toggle(c,"heals","Incoming heals","Add a lighter bar for incoming healing when data is available.")
            toggle(c,"combat","Combat only")
            local formats={"Current / max","Current","Percent","Current + %","Missing","Off"}
            local align={"Left","Center","Right"}
            local colors={"Automatic"}
            for _,color in ipairs(colorsList) do colors[#colors+1]=color end
            numberOpt(c,"hpHeight","Health height",10,42,1," px")
            numberOpt(c,"mpHeight","Power height",6,36,1," px")
            numberOpt(c,"rowGap","Bar spacing",0,12,1," px")
            toggle(c,"powerFirst","Power on top")
            numberOpt(c,"trackOpacity","Empty track",0,100,5,"%")
            selectOpt(c,"mpTint","Power color",colors)
            toggle(c,"dynamicHP","Health by %","Green above 55%, orange below and red at 25%. Vitals tint and low warnings take precedence.")
            selectOpt(c,"hpFormat","Health numbers",formats)
            selectOpt(c,"mpFormat","Power numbers",formats)
            toggle(c,"compactBars","Short numbers")
            toggle(c,"hpLabel","Show HP label")
            toggle(c,"mpLabel","Power name")
            selectOpt(c,"hpAlign","Health align",align)
            selectOpt(c,"mpAlign","Power align",align)
            selectOpt(c,"hpInk","Health text",colorsList)
            selectOpt(c,"mpInk","Power text",colorsList)
            numberOpt(c,"hpSize","Health font",9,24,1," px")
            numberOpt(c,"mpSize","Power font",9,24,1," px")
            selectOpt(c,"typeface","Number font",{"Consolas","Friz","Arial Narrow"})
            toggle(c,"outlineBars","Outline numbers")
            item("Bar effects","Vitals",function()
                UI.vitalIndex=key=="player" and 1 or key=="target" and 3 or key=="focus" and 4 or 5
                UI.vitalBar=1;UI.openPage("Vitals")
            end,"Animate and style health and resource bars.",true)
            note="Text fits the bar height. Vitals controls effects and tint."
        end
        toggle(c,"minimal","Minimalist")
        for _,axis in ipairs({"x","y"}) do
            local width=axis=="x" and UIParent:GetWidth() or UIParent:GetHeight()
            item(axis=="x" and "Center X" or "Top Y",math.floor(c[axis]*width+.5).." px",function(d)
                change(function() if key=="progress" or key=="quests" or key=="run" then c.dock=false elseif section=="Action bars" then c.flow=false end;c[axis]=clamp(c[axis]+d/width,0,1) end)
            end)
        end
        item("Align","Center X",function() change(function() if key=="progress" or key=="quests" or key=="run" then c.dock=false elseif section=="Action bars" then c.flow=false end;c.x=.5 end) end,"Center horizontally",true)
    elseif section=="Cooldowns" then
        local fx=h.cooldownFx
        selectOpt(fx,"curve","Icon fade",{"Linear","Smooth","Late rise","Static dim","Off"})
        numberOpt(fx,"floor","Start brightness",5,100,1,"%")
        toggle(fx,"glow","Ready glow","Briefly light the border when a spell becomes ready.")
        selectOpt(fx,"color","Glow color",colorsList)
        numberOpt(fx,"strength","Glow intensity",5,100,5,"%")
        numberOpt(fx,"length","Glow duration",150,2000,50," ms")
        item("Restore defaults","Reset effects",function()
            change(function() h.cooldownFx=layoutDefaults().hud.cooldownFx end)
        end,"Reset only the cooldown animation controls.",true)
        note="Live 3s preview. Apply to save for this character."
    elseif section=="Inventory" then
        local bag=h.inventory
        item("Live preview","Toggle bags",function()
            UI.toggleBags()
            UI.updateExtras(true)
        end,"Open your actual inventory. Item use and dragging are live.",true)
        toggle(bag,"enabled","Custom inventory")
        toggle(bag,"grid","Category tabs","Show filters for Gear, Use, Quest, Other and Slots.")
        selectOpt(bag,"view","Layout",{"Icons","List"})
        selectOpt(bag,"order","Display order",{"Category","Quality","Name","Bag slot","Newest"})
        numberOpt(bag,"size","Item size",22,64,1," px")
        item("Columns",bag.columns==0 and "Auto" or bag.columns,function(d)
            change(function() bag.columns=(bag.columns+d)%21 end)
        end,"Limited to the space available. Zero uses automatic sizing.")
        numberOpt(bag,"gap","Spacing",1,10,1," px")
        numberOpt(bag,"scale","Scale",55,150,5,"%")
        toggle(bag,"fit","Fit to screen")
        selectOpt(bag,"skin","Background",{"Midnight","Astral","Jade","Graphite","Copper","Harbor","Ruby"})
        local accents={"Theme"}
        for _,color in ipairs(colorsList) do accents[#accents+1]=color end
        selectOpt(bag,"accent","Accent",accents)
        numberOpt(bag,"opacity","Opacity",40,100,5,"%")
        toggle(bag,"quality","Quality stripe")
        toggle(bag,"levels","Gear item level")
        toggle(bag,"capacity","Free space")
        toggle(bag,"match","Hide nonmatches","Off keeps extra items dimmed while searching.")
        toggle(bag,"emptySlots","Empty slots in All")
        numberOpt(bag,"empty","Empty slot art",0,100,4,"%")
        toggle(bag,"food","Favorite food & drink","Auto-mark food and drinks. Manual pins and exclusions take priority.")
        item("Favorites","Open Pins",UI.openPins,"Manage saved items and types in a separate screen.",true)
        toggle(bag,"autoSort","Sort on open","Use DragonUI to organize all carried items when you open all bags.")
        item("Restore defaults","Reset bags",function()
            change(function() h.inventory=layoutDefaults().hud.inventory end)
        end,"Reset inventory appearance for this character.",true)
        note="Drag header to move. Resize from any edge."
    elseif section=="Bags & menu" and UI.menuPick then
        local menu,i=h.shortcuts,UI.menuPick
        local opt=UI.tileOptions(menu,i)
        local accents={"Theme"}
        for _,color in ipairs(colorsList) do accents[#accents+1]=color end
        item("Button",UI.shortcuts[i][2],function(d)
            UI.menuPick=(i-1+d)%#UI.shortcuts+1;render()
        end,"Click a menu button or cycle here. Select Bags & menu again for shared settings.")
        selectOpt(opt,"style","Display",{"Icon + text","Icon only","Text only"})
        numberOpt(opt,"size","Icon size",18,72,1," px")
        item("Scale",math.floor(opt.scale*100+.5).."%",function(d)
            change(function() opt.scale=clamp(math.floor(opt.scale*100+.5)+5*d,50,175)/100 end)
        end)
        numberOpt(opt,"width","Label width",44,180,4," px")
        numberOpt(opt,"textHeight","Text tile height",18,72,1," px")
        numberOpt(opt,"labelSize","Font size",9,22,1," px")
        selectOpt(opt,"accent","Accent",accents)
        local inks={"Inherit"}
        for _,name in ipairs(colorsList) do inks[#inks+1]=name end
        selectOpt(opt,"textColor","Button text",inks)
        toggle(opt,"colored","Tint label")
        numberOpt(opt,"opacity","Opacity",20,100,5,"%")
        selectOpt(opt,"typeface","Typeface",{"Consolas","Friz","Arial Narrow"})
        toggle(opt,"outline","Outline text");toggle(opt,"stripe","Accent stripe")
        numberOpt(opt,"crop","Icon zoom",0,20,1,"%")
        if i==12 then toggle(opt,"freeSpace","Free space") end
        toggle(menu.muted,i,"Hide button")
        item("Placement",menu.offsets[i] and "Dock" or "Docked",function()
            change(function() menu.offsets[i]=nil end)
        end,"Drag away to place independently.",true)
        item("Reset style","Use defaults",function() change(function()
            menu.items[i]=nil;h.surfaces["menu"..i]=UI.surfaceConfig(1)
        end) end,"Reset this button only. Keeps its placement.",true)
        item("Shared settings","All buttons",function() UI.menuPick=nil;UI.page=1;render() end,"Return to menu defaults.",true)
        note="Looks styles this button. Drag to detach."
    elseif section=="Bags & menu" then
        local bag,menu=h.inventory,h.shortcuts
        local accents={"Theme"}
        for _,color in ipairs(colorsList) do accents[#accents+1]=color end
        selectOpt(menu,"style","Menu style",{"Icons + text","Icons only","Text only"})
        numberOpt(bag,"scale","Bag scale",55,150,5,"%")
        item("Edit button","Choose",function() UI.menuPick=1;UI.page=1;render() end,"Style one button independently.",true)
        toggle(bag,"fit","Fit to screen")
        numberOpt(bag,"opacity","Background",40,100,5,"%")
        numberOpt(bag,"empty","Empty slot art",0,100,4,"%")
        selectOpt(bag,"accent","Bag accent",accents)
        toggle(bag,"grid","Category tabs","Group items for display only. Slots shows every bag space.")
        numberOpt(bag,"gap","Item spacing",1,8,1," px")
        toggle(menu,"enabled","Menu tiles","Requires Bags and menu in Clean view.")
        toggle(bag,"enabled","Custom inventory")
        numberOpt(menu,"size","Tile size",22,55,1," px")
        numberOpt(menu,"gap","Tile spacing",0,14,1," px")
        numberOpt(menu,"columns","Columns",1,#UI.shortcuts,1)
        selectOpt(menu,"accent","Tile accent",accents)
        local inks={"Inherit"}
        for _,name in ipairs(colorsList) do inks[#inks+1]=name end
        selectOpt(menu,"textColor","Button text",inks)
        numberOpt(menu,"opacity","Tile opacity",30,100,5,"%")
        item("Reset positions","Dock all",function() change(function() menu.offsets={} end) end,"Return tiles to the lower right.",true)
        for i,spec in ipairs(UI.shortcuts) do toggle(menu.muted,i,"Hide "..spec[2]) end
        toggle(menu,"align","Align nearby tiles","Keep adjacent menu labels and underlines in line. Hold Alt when dropping a tile to leave it free.")
        numberOpt(h,"hoverFade","Button fade",0,250,10," ms")
        note="Unlock, drag a tile or right-click to dock."
    elseif section=="Original UI" then
        item("Clean view","Replace HUD",function() change(function()
            h.replace=true;h.barsOnly=false;h.nameplates.enabled=true
            for _,g in ipairs(nativeGroups) do h.original[g[1]]=true end
        end) end,"Replace panels and theme the live game controls.",true)
        item("Show originals","Restore",function() change(function() h.original={};h.replace=false;h.barsOnly=false;h.nameplates.enabled=false;h.map.hidden=true;h.run.hidden=true;h.auraStyle.position=nil end) end,"Restore all groups",true)
        for _,group in ipairs(nativeGroups) do toggle(h.original,group[1],(h.replace and "Use " or "Hide ")..group[1]) end
        toggle(h,"replace","Replacements","Use Echo Ledger displays and styling for selected groups instead of hiding them.")
        toggle(h,"cleanTimers","Cooldown text","Show remaining seconds on styled action buttons.")
        toggle(h,"nativeMoves","Move DragonUI","Include original DragonUI handles with Unlock. Uses DragonUI's own profile.")
        note="Use /ledger restore to recover native frames."
    elseif section=="Chat" then
        local chat=h.chat
        toggle(chat,"enabled","Custom chat")
        toggle(chat,"hideOld","Hide original","Use only the Echo Ledger chat and typing field.")
        toggle(chat,"shortTags","Short tags","Show [W6] for channel 6 World and [TX] for Torment X.")
        selectOpt(chat,"theme","Background",{"Midnight","Lagoon","Ember","Amethyst"})
        selectOpt(chat,"accent","Accent",colorsList)
        numberOpt(chat,"alpha","Opacity",0,100,5,"%")
        selectOpt(chat,"font","Font",{"Consolas","Friz","Arial Narrow"})
        numberOpt(chat,"size","Text size",10,24,1," px")
        toggle(chat,"shadow","Soft shadow","A single shadow for readability, without drawing names twice.")
        toggle(chat,"fade","Fade messages")
        numberOpt(chat,"seconds","Time visible",5,300,5," sec")
        toggle(chat,"all","Extra windows")
        toggle(chat,"minimal","Minimalist")
        toggle(chat,"tabs","Channel tabs")
        toggle(chat,"unique","Unique names")
        selectOpt(chat,"friendColor","Friends",colorsList)
        selectOpt(chat,"guildColor","Guild / clan",colorsList)
        selectOpt(chat,"worldColor","World label",colorsList)
        numberOpt(chat,"width","Width",250,850,10," px")
        numberOpt(chat,"height","Height",90,500,10," px")
        numberOpt(chat,"spacing","Line gap",0,10,1," px")
        note="Drag with Unlock. Scroll to browse messages."
    elseif section=="Looks" then
        UI.lookIndex=UI.lookIndex or 1
        local entry=UI.lookTargets[UI.lookIndex]
        local id=entry[1];local look=h.surfaces[id]
        item("Panel",entry[2],function(d)
            UI.lookIndex=(UI.lookIndex-1+d)%#UI.lookTargets+1;render()
        end,"Choose a panel, or click it on the HUD and press Looks.")
        item("Preset",UI.surfaces[look.preset][1],function(d)
            change(function() h.surfaces[id]=UI.surfaceConfig((look.preset-1+d)%#UI.surfaces+1) end)
        end,"Original returns control to the panel's own options.")
        if look.preset~=1 then
            local colors={"Theme"};for _,color in ipairs(colorsList) do colors[#colors+1]=color end
            selectOpt(look,"accent","Accent",colors)
            selectOpt(look,"edge","Border",{"None","Top","Outline","Corners","Left"})
            numberOpt(look,"weight","Thickness",1,4,1," px")
            numberOpt(look,"shade","Background",0,100,5,"%")
            selectOpt(look,"motion","Motion",{"Still","Pulse","Sweep"})
            selectOpt(look,"trigger","Animate",{"Always","In combat","On hover","Low health"})
            numberOpt(look,"strength","Border opacity",10,100,5,"%")
            numberOpt(look,"speed","Speed",25,200,5,"%")
        end
        item("Same group","Copy look",function() change(function()
            for _,other in ipairs(UI.lookTargets) do
                if other[3]==entry[3] then h.surfaces[other[1]]=copy(look) end
            end
        end) end,"Copy to other panels in "..entry[3]..".",true)
        item("Entire HUD","Copy look",function() change(function()
            for key in pairs(h.surfaces) do h.surfaces[key]=copy(look) end
        end) end,"Only the surface style changes. Undo restores the previous appearance.",true)
        note="Original uses the panel's own colors."
    elseif section=="Vitals" then
        local targets={"player","stats","target","focus","pet"}
        local names={"Player","Character","Target","Focus","Pet"}
        UI.vitalIndex=UI.vitalIndex or 1;UI.vitalBar=UI.vitalBar or 1
        local id=targets[UI.vitalIndex]
        local pair=h.vitalFX[id]
        local index=UI.vitalBar
        local v=pair[index]
        item("Panel",names[UI.vitalIndex],function(d)
            UI.vitalIndex=(UI.vitalIndex-1+d)%#targets+1;render()
        end)
        item("Bar",index==1 and "Health" or "Resource",function() UI.vitalBar=3-index;render() end,"Resource follows mana, energy, rage or focus.")
        item("Preset",UI.vitalLooks[v.preset][1],function(d)
            change(function() pair[index]=UI.makeVital((v.preset-1+d)%#UI.vitalLooks+1) end)
        end,"Choose a starting look for just this bar.")
        item("Test changes","Play 6 sec",function()
            UI.vitalStart=GetTime();UI.vitalTest=id;updateWidgets();statsUpdate()
        end,"Preview a loss and recovery on the selected panel.",true)
        local colors={"Automatic"};for _,color in ipairs(colorsList) do colors[#colors+1]=color end
        selectOpt(v,"tint","Fill color",colors)
        selectOpt(v,"finish","Finish",{"Flat","Glass","Blocks","Neon","Fine line"})
        selectOpt(v,"motion","Animation",{"None","Loss trail","Flash","Sweep","Trail + sweep","Pulse"})
        numberOpt(v,"strength","Intensity",0,100,5,"%")
        numberOpt(v,"speed","Speed",25,200,5,"%")
        numberOpt(v,"brightness","Brightness",40,165,5,"%")
        numberOpt(v,"segments","Segments",0,20,1)
        toggle(v,"warning","Low warning")
        numberOpt(v,"threshold","Low at",0,90,5,"%")
        item("Other bar","Copy style",function() change(function() pair[3-index]=copy(v) end) end,"Copy to the other bar on this panel.",true)
        item("All panels","Copy this bar",function() change(function()
            for _,p in pairs(h.vitalFX) do p[index]=copy(v) end
        end) end,"Copy only this health or resource style to all five panels.",true)
        local fx=h.healFX
        selectOpt(fx,"mode","Healing numbers",{"Off","Done + received","Received","To others"})
        item("Preview heals","Play",function()
            EchoLedgerHealNotice("sample","Kora",false,780,140,false,"Healing Wave",true)
            EchoLedgerHealNotice("me",nil,true,1240,0,true,"Riptide",true)
        end,"Sample healing only. No meter data is recorded.",true)
        selectOpt(fx,"side","Heal position",{"Right of player","Left of player","Above center"})
        numberOpt(fx,"size","Heal text",11,30,1," px")
        toggle(fx,"motion","Float upward")
        selectOpt(fx,"tint","Heal color",colorsList)
        selectOpt(fx,"crit","Critical heal",colorsList)
        toggle(fx,"over","Show overheal","OH is healing beyond missing health.")
        toggle(fx,"spell","Spell names")
        numberOpt(fx,"duration","Heal duration",5,35,1," x 0.1s")
        numberOpt(fx,"merge","Combine ticks",0,10,1," x 0.1s")
        numberOpt(fx,"minimum","Minimum heal",1,1001,10)
        selectOpt(fx,"prediction","Incoming fill",colorsList)
        numberOpt(fx,"opacity","Incoming opacity",10,100,5,"%")
        note="Healing display applies across panels. OH = overheal."
    elseif section=="Buffs" then
        local a=h.auraStyle
        toggle(h.original,"Buffs",h.replace and "Style buffs" or "Hide originals")
        selectOpt(a,"style","Borders",{"Accent","Outline","Dark","None"})
        local colors={"Theme"};for _,color in ipairs(colorsList) do colors[#colors+1]=color end
        selectOpt(a,"accent","Accent",colors)
        toggle(a,"timers","Time inside icon");toggle(a,"line","Duration line")
        toggle(a,"stacks","Stack count");toggle(a,"arrow","Collapse arrow")
        numberOpt(a,"size","Text size",8,15,1," px");numberOpt(a,"zoom","Icon crop",0,20,1,"%")
        item("Position","Reset",function() change(function() a.position=nil end) end,"Restore the original buff position.",true)
        selectOpt(a,"buffFlow","Buffs grow",{"Right","Left"})
        selectOpt(a,"debuffFlow","Debuffs grow",{"Right","Left"})
        numberOpt(a,"width","Box width",64,1200,8," px")
        numberOpt(a,"height","Box height",40,800,8," px")
        numberOpt(a,"iconSize","Max icon size",16,64,2," px")
        numberOpt(a,"gap","Icon gap",0,15,1," px")
        item("Reset box","Default size",function() change(function()
            a.width=248;a.height=88;a.gap=4;a.iconSize=30;a.scale=1
        end) end,"Restore the box dimensions.",true)
        note="Drag box edges to resize. Icons wrap to fit."
    elseif section=="Style" then
        selectOpt(h,"accent","Accent",colorsList)
        selectOpt(h,"font","Typeface",{"Consolas","Friz Quadrata","Arial Narrow"})
        numberOpt(h,"size","Text size",10,14,1," px")
        selectOpt(h,"texture","Bar texture",themes);numberOpt(h,"opacity","Background",10,100,5,"%")
        toggle(h,"edge","Borders");numberOpt(h,"low","Low health",5,90,5,"%")
        toggle(h,"animations","Expiry pulse");toggle(h,"sound","Expiry sound")
        toggle(h,"minimal","Minimalist all","Reduce decoration across all Echo Ledger panels.")
        toggle(h,"grid","Alignment grid");numberOpt(h,"snap","Snap interval",0,32,1," px")
        local tints={"Automatic"}
        for _,label in ipairs(colorsList) do tints[#tints+1]=label end
        selectOpt(h,"healthTint","Stats health",tints)
        selectOpt(h,"powerTint","Resource color",tints)
        numberOpt(h,"hoverFade","Button fade",0,250,10," ms")
        note="Drag panels or use position controls on each tab."
    elseif section=="Watch list" then
        for i,id in ipairs(h.watch) do
            local name=id>0 and GetSpellInfo(id)
            item("Spell "..i.."   "..id,name or "Set ID",function()
                local entry=edit.entry
                entry.index=i;entry:ClearAllPoints();entry:SetPoint("CENTER",edit.rows[i].value,"CENTER")
                entry:SetFrameLevel(edit.rows[i].value:GetFrameLevel()+5)
                entry:SetText(tostring(id));entry:Show();entry:SetFocus();entry:HighlightText()
            end,"Enter spell ID or zero to clear",true)
        end
        item("Reset spells",UI.className,function() change(function() h.watch=UI.classWatch() end) end,"Restore the six class defaults.",true)
        note="Enter an ID, press Enter. Zero clears a slot."
    elseif section=="Stat order" then
        selectOpt(db,"page","Page",pageNames())
        local order=h.order[db.page]
        local hidden=h.hiddenStats[db.page]
        for i,id in ipairs(order) do
            item(labels[id] or ("Stat "..id),hidden[id] and "Hidden" or mint.."Visible",function(d)
                change(function()
                    if d==0 then hidden[id]=not hidden[id]
                    else local j=clamp(i+d,1,8);order[i],order[j]=order[j],order[i] end
                end)
            end,"Click to show or hide. Use - or + to reorder.")
        end
        note="Click visibility. Use - / + to reorder."
    elseif section=="Presets" then
        UI.presetRows(item)
        note="Apply saves presets and layout. Cancel discards both."
    elseif section=="Profiles" then
        item("First layout","Restore",function() restore(UI.saved.originalUI) end,"Preview original character layout",true)
        item("Applied layout","Restore",function() restore(UI.saved) end,"Discard draft changes",true)
        item("Class preset","Try layout",function()
            local v=layoutDefaults()
            for _,k in ipairs({"player","target","alerts","plates"}) do v.hud[k].hidden=false end
            v.hud.player.color=UI.classSpec[1];v.hud.classHUD.mode=2;v.hud.target.color=5
            v.hud.player.y=.61;v.hud.target.y=.61
            v.hud.alerts.y=.72
            restore(v)
        end,"Preview player, target, timers and debuffs",true)
        for i=1,3 do
            local v=UI.slots[i]
            item("Slot "..i,v and "Preview" or "Empty",function() if v then restore(v) end end,"Load this character's saved layout",true)
            item("Store draft",v and "Replace "..i or "Save "..i,function()
                UI.slots[i]=snapshot(db);render()
            end,"Writes only when you Apply. Cancel keeps old slots.",true)
        end
        note="Only this character. Slots save with Apply."
    end
    return items,note
end
render=function()
    if not UI.saved then return end
    edit.entry:Hide();edit.entry:ClearFocus()
    edit.presetName:Hide();edit.presetName:ClearFocus();UI.confirmPreset=nil
    UI.groupPreview=section=="Party & raid" and (UI.groupKey or "party") or section=="Looks" and UI.lookTargets[UI.lookIndex or 1][1] or nil
    UI.groupPreviewActive=UI.groupPreview=="party" or UI.groupPreview=="raid" or UI.groupPreview=="group"
    for _,k in ipairs({"group","party","raid"}) do UI.drawGroup(UI.widgets[k]) end
    layoutGrid()
    local items,note=settings()
    edit.items=items;edit.picker:Hide();edit.picker.current=nil
    local filter=edit.filter
    if filter.section~=section then
        filter.busy=true;filter.section=section;filter:SetText("");filter:ClearFocus()
        filter.found=nil;filter.index=nil;filter.hint:Show();filter.busy=nil
    end
    show(filter,section~="Home");show(edit.clearFilter,section~="Home")
    UI.runPreview=section=="Dungeons"
    UI.drawRun()
    UI.previewPlate(edit,section=="Nameplates" or section=="Debuffs")
    caption(edit.looks,section=="Looks" and gold.."Back" or mint.."Looks",section=="Looks" and "Return to panel settings" or "Customize one panel's appearance")
    show(edit.looks,section=="Looks" or section=="Style" or section=="Vitals" or section=="Party & raid" or mapping[section]
        or (section=="Bags & menu" and UI.menuPick) or section=="Inventory" or section=="Chat" or section=="Clean panels" or section=="Totems" or section=="Action bars")
    show(edit.cooldownDemo,section=="Cooldowns")
    local pages=math.max(1,math.ceil(#items/10))
    UI.page=clamp(UI.page,1,pages)
    for name,b in pairs(edit.nav) do
        caption(b,(name==section and mint or muted)..name,name)
        if name==section then b.bg:SetTexture(.09,.25,.28,.98) else b.bg:SetTexture(.066,.09,.135,.99) end
    end
    UI.renderHome()
    edit.heading:SetText(section=="Home" and mint.."Modules" or mint..section.."|r   "..muted..UI.page.." / "..pages)
    edit.live:SetText(UI.peek and gold.."PREVIEW" or UI.sample and gold.."SAMPLE" or mint.."LIVE")
    edit.identity:SetText((UnitName("player") or "").."   /   "..select(2,UnitClass("player")))
    show(edit.prev,UI.page>1);show(edit.next,UI.page<pages)
    for i,row in ipairs(edit.rows) do
        local v=items[(UI.page-1)*10+i]
        show(row,v~=nil)
        if v then
            row.value.keepColor=true;row.name:SetText(v.label);caption(row.value,v.value,v.label,v.tip)
            row.fn=v.fn;row.center=section=="Stat order" and i>1
            row.value:RegisterForClicks("LeftButtonUp","RightButtonUp")
            row.value:SetScript("OnClick",function(_,mouse)
                if mouse=="RightButton" then
                    if v.choices then edit.picker:open(v) elseif not v.action then row.fn(-1) end
                else row.fn(row.center and 0 or 1) end
            end)
            row:SetScript("OnMouseWheel",function(_,d) if not v.action then row.fn(d>0 and 1 or -1) end end)
            row.option=v
            local wide=v.switch or v.action
            local w=wide and 198 or v.choices and 118 or 142
            row.value:ClearAllPoints();row.value:SetPoint("TOPLEFT",wide and 157 or 185,-1)
            row.value:SetWidth(w);row.value.label:SetWidth(w)
            if v.switch then
                if v.on then row.value.bg:SetTexture(.045,.209,.179,.98)
                else row.value.bg:SetTexture(.065,.086,.117,.98) end
            else row.value.bg:SetTexture(.095,.15,.21,.97) end
            show(row.pick,v.choices);show(row.found,filter.found==(UI.page-1)*10+i)
            show(row.inc,not wide);show(row.dec,not wide)
        end
    end
    edit.note:SetText(muted..note)
    caption(edit.hiddenPreview,UI.peek and gold.."Hide previews" or "Show hidden","Dimmed panels stay hidden after Apply")
    local query=(filter:GetText() or ""):find("%S")
    edit.status:SetText(query and (filter.found and gold.."Enter for next" or muted.."No match") or muted.."Click HUD to edit")
    caption(edit.preview,UI.sample and gold.."Show live" or "Sample data","Switch preview data")
    caption(edit.undo,#UI.undo>0 and "Undo" or muted.."Undo","Undo the last layout change")
    UI.scaleControls()
end
function UI.sync(inventoryOnly)
    if not inventoryOnly then UI.followDocks() end
    if UI.saved then render() end
end
close=function(commit)
    if not UI.saved then return end
    if commit and locked() then return end
    UI.hideScale()
    if UI.moving then UI.finishMove(UI.moving) end
    if meter.sizing then meter:finishResize() end
    edit.filter.section=nil;edit.filter:ClearFocus()
    if commit then
        local result=snapshot(db)
        for _,k in ipairs(keys) do UI.saved[k]=result[k] end
        UI.saved.layoutSlots=UI.slots
        UI.saved.namedPresets=UI.presets
    end
    db=UI.saved;UI.saved=nil;UI.undo=nil;UI.slots=nil;UI.sample=false;UI.peek=false;UI.vitalTest=nil;UI.previewCrowd=nil
    UI.presets=nil;edit.presetName:ClearFocus();edit.presetName:Hide()
    edit.entry:ClearFocus();edit:Hide();layoutGrid();scroll=0;resetUntil=0
    UI.scaleControls()
    applyLayout()
    if commit then say("Layout saved for "..UnitName("player")..".") end
end
function UI.enableBars(reset)
        if locked() then say("Enable custom bars after combat.");return end
        if UI.saved then say("Apply or cancel settings first.");return end
        if db.hud.replace then db.hud.original["Main bar"]=true;db.hud.original["Extra bars"]=true
        else db.hud.barsOnly=true end
        if reset then
            for i=1,5 do
                local c=db.hud.deck["bar"..i]
                c.flow=true;c.hidden=false;c.showEmpty=true;c.slot=barSlots[i];c.pins={}
                c.external=false;c.paged=i==1;c.scale=1;c.opacity=100
                c.columns=i>=4 and 1 or 12;c.count=12;c.size=i>=4 and 29 or 35;c.gap=2
            end
        end
        applyLayout()
        if not next(UI.barFallback) then say("Custom bars enabled. Use Action bars in /ledger to configure them.")
        else say("A row failed to load. Its original controls are available.") end
end
function UI.original(clean)
    if locked() then
        if clean then say("Enable clean view after combat.")
        else UI.restorePending=true;say("Restoring after combat.") end
        return
    end
    if UI.saved then close(false) end
    if UI.unlocked then UI.setLock(false) end
    db.hud.original={};db.hud.replace=clean;db.hud.barsOnly=false
    db.hud.nameplates.enabled=clean
    db.hud.map.hidden=true;db.hud.run.hidden=true
    if not clean then db.hud.auraStyle.position=nil end
    if clean then for _,g in ipairs(nativeGroups) do db.hud.original[g[1]]=true end end
    applyLayout()
    say(clean and "Clean view on. Use /ledger restore to undo." or "Original HUD groups restored.")
end
local function nativeMoves(unlock)
    local d=DragonUI
    if unlock then
        local editor=d and not d.playerOff and d.EditorMode
        if not db.hud.nativeMoves or not editor or not editor.ShowMovers or not editor.HideMovers then return end
        if editor.IsActive and editor:IsActive() then return end
        UI.nativeEditor=editor
        editor:ShowMovers()
    elseif UI.nativeEditor and not locked() then
        local editor=UI.nativeEditor
        if not editor.IsActive or editor:IsActive() then editor:HideMovers() end
        UI.nativeEditor=nil
    end
end
local function syncMoves(unlock)
    local ok,err=pcall(nativeMoves,unlock)
    if not ok then report("DragonUI handles",err) end
end
function UI.setLock(unlock)
    if UI.saved then say("Apply or cancel the layout preview first.");return end
    if unlock and locked() then say("Unlock after combat.");return end
    if UI.moving then UI.finishMove(UI.moving) end
    if meter.sizing then meter:finishResize() end
    UI.unlocked=unlock
    syncMoves(unlock)
    applyLayout()
    if unlock then say("Drag panels now. Lock again to use action and totem buttons.") end
end
function UI.toggle(start)
    if not db then return end
    if UI.saved then close(false);return end
    if locked() then say("Open settings after combat.");return end
    if shaman then learnedTotems() end
    if not edit then buildEditor() end
    if UI.unlocked then UI.setLock(false) end
    if EchoLedgerDungeons then EchoLedgerDungeons:Hide() end
    UI.saved=db;UI.undo={};UI.slots=copy(db.layoutSlots or {});UI.page=1;UI.sample=false
    UI.presets=copy(db.namedPresets or {});UI.presetIndex=1;UI.scope=1;UI.styleIndex=1
    db=setmetatable(snapshot(UI.saved),{__index=UI.saved})
    UI.demo=sampleData()
    UI.hideScale()
    section=start or "Home"
    edit:Show();applyLayout();render()
end
function UI.openPage(name)
    if not UI.saved then UI.toggle(name)
    else section=name;UI.page=1;render() end
end
function UI.openGroups()
    if not UI.saved then UI.toggle() end
    if UI.saved then section="Party & raid";UI.groupKey="party";UI.page=1;render() end
end
function UI.openPresets()
    if not UI.saved then UI.toggle() end
    if UI.saved then section="Presets";UI.page=1;render() end
end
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
            r.delta:SetText((delta>0 and gold or mint)..("%+.2f"):format(delta/1024))
        end
        line(1,mint.."Echo Ledger",ledger,ledger-f.first.ledger)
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
            fill(f,.026,.043,.066,.98);rect(f,0,0,356,29,.065,.105,.15)
            text(f,10,6,191,nil,"GameFontNormal"):SetText(mint.."ADDON MEMORY")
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
local function maintainHud()
    UI.memoryTick()
    UI.runTick()
    if replacing("Buffs") then UI.flowAuras() end
    if not locked() then
        if not UI.toolsBound and ProjectEbonholdToolbeltMenu then UI.bindTools() end
        if not UI.iconsChecked then UI.repairToolIcons() end
        UI.updateExtras(false);UI.followDocks()
        if UI.saved or UI.unlocked or db.hud.auraStyle.position then UI.buffLayout() end
        if not (UI.saved or UI.unlocked) and (customBar("bar1") or UI.menuActive or not UI.widgets.run.cfg.hidden or replacing("Buffs")) then nativeLayout(db.hud) end
    end
end
function UI.questTargets()
        if UI.saved or locked() then say("Close settings and leave combat first.");return end
        local q=db.hud.quests
        q.targets=not q.targets
        if not q.targets then q.width=math.max(230,q.width) end
        applyLayout();say(q.targets and "Quest targets and counts." or "Restored quest display.");return
end
function UI.tick(dt)
    UI.vitalTick(dt);UI.panelTick(dt);UI.hoverTick(dt)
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
        maintainHud()
    end
    if interval<.10 then UI.fadeIcons();return end
    UI.tickPart=UI.tickPart=="Motion" and "HUD" or "Combined"
    phase=0
    dt=interval;interval=0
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
    if UI.bagDirty then UI.refreshBags() end
    if UI.aurasDirty then UI.aurasDirty=nil;if replacing("Buffs") then UI.flowAuras() end end

    local ready,issue=pcall(UI.chatTick)
    if not ready then UI.chatFailed(issue) end
    local ok,err=pcall(paintControls,false)
    if not ok then report("Control style",err) end
    if not locked() then UI.flushRack() end
    if UI.unlocked and locked() then UI.setLock(false);return end
    if UI.saved and locked() then close(false);return end

    if UI.recheck and not (UI.saved or UI.unlocked or locked()) then
        UI.recheck=UI.recheck-dt
        if UI.recheck<=0 then UI.recheck=nil;applyLayout();return end
    end
    if UI.classRefresh and not locked() then
        UI.classRefresh=nil
        for _,key in ipairs({"formCommands","petCommands"}) do
            local f=UI.widgets[key]
            if f and not f.cfg.hidden then UI.layoutClass(f,f.cfg) end
        end
    end
    if UI.refreshBook and not locked() then
        UI.refreshBook=false;learnedTotems();applyLayout();UI.sync();return
    end
    if UI.pending and not locked() then UI.pending=false;applyLayout();return end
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
        if locked() then say("Open Echo Ledger after combat.");return end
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
    if locked() then say("Use the Toolbelt outside combat.");return end
    UI.bindTools()
    local menu=ProjectEbonholdToolbeltMenu
    if not menu then say("Ebonhold Toolbelt is not loaded.");return end
    if not key then menu:Show();return end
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
    UI.bindTools()
    UI.className,UI.class=UnitClass("player")
    UI.classSpec=UI.classDefaults[UI.class] or {1,6603,{0,0,0,0,0,0}}
    rogue=UI.class=="ROGUE";shaman=UI.class=="SHAMAN"
    if not shaman then
        for i=#UI.modules[4],2,-1 do
            if UI.modules[4][i]=="Totems" then table.remove(UI.modules[4],i) end
        end
        for i=#UI.lookTargets,1,-1 do
            if UI.lookTargets[i][3]=="Totems" then table.remove(UI.lookTargets,i) end
        end
    end
    if shaman then
        learnedTotems()
        table.insert(sections,6,"Totems")
        for i=1,6 do totemBuild(i) end
    end
    if db.hud and db.hud.original and db.hud.replace==nil then
        local all=true
        for _,g in ipairs(nativeGroups) do if not db.hud.original[g[1]] then all=false;break end end
        db.hud.replace=all
    end
    if db.hud and db.hud.chat and db.hud.chat.hideOld==nil then
        db.hud.chat.outline=true
        if db.hud.replace then db.hud.chat.enabled=true end
    end
    if db.hud and db.hud.chat and not db.hud.chat.inputDocked then
        local c=db.hud.chat
        c.inputDocked=true;c.hideOld=true
        if c.height==164 or not c.height then c.height=202 end
    end
    if db.hud and db.hud.shortcuts and not db.hud.textMenuInitialized then
        db.hud.shortcuts.style=3
    end
    if db.hud and db.hud.replace and not db.hud.run then db.hud.original.Torment=true end
    defaults(db,layoutDefaults())
    if not db.classWatchInitialized then
        -- Only migrate the old unedited Shaman fallback on other classes.
        if not rogue and not shaman and table.concat(db.hud.watch,",")==table.concat(UI.classDefaults.SHAMAN[3],",") then
            db.hud.watch=UI.classWatch()
        end
        db.classWatchInitialized=true
    end
    if not db.runDockInitialized then
        db.hud.run.dock=true
        db.runDockInitialized=true
    end
    db.favoriteItems=db.favoriteItems or {}
    db.favoriteTypes=db.favoriteTypes or {}
    db.bagHistory=db.bagHistory or {seq=0,rank={}}
    UI.watchRun()
    UI.trackLoot()
    if db.hud.replace and db.hud.original["Main bar"] and db.hud.original["Extra bars"] and not db.hud.repairedRows then
        db.hud.repairedRows=true
        for i=1,5 do
            local c=db.hud.deck["bar"..i]
            c.hidden=false;c.showEmpty=true
            if c.y>=1 or c.y<0 or c.x<=0 or c.x>=1 then c.flow=true end
        end
    end
    if not db.originalUI then db.originalUI=snapshot(db) end
    for _,key in ipairs({"player","target","focus","pet"}) do unitBuild(key) end
    cleanPanel("progress");cleanPanel("quests")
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
    eventFrame=CreateFrame("Frame")
    eventFrame:RegisterEvent("SPELLS_CHANGED")
    local artEvents={ACTIONBAR_SLOT_CHANGED=true,ACTIONBAR_PAGE_CHANGED=true,UPDATE_MACROS=true,
        UPDATE_SHAPESHIFT_FORM=true,UPDATE_BONUS_ACTIONBAR=true,MODIFIER_STATE_CHANGED=true}
    for event in pairs(artEvents) do pcall(eventFrame.RegisterEvent,eventFrame,event) end
    pcall(eventFrame.RegisterEvent,eventFrame,"ACTIONBAR_UPDATE_COOLDOWN")
    pcall(eventFrame.RegisterEvent,eventFrame,"UPDATE_SHAPESHIFT_FORMS")
    pcall(eventFrame.RegisterEvent,eventFrame,"UNIT_PET")
    UI.recheck=1.5
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD");pcall(eventFrame.RegisterEvent,eventFrame,"DISPLAY_SIZE_CHANGED")
    pcall(eventFrame.RegisterEvent,eventFrame,"UI_SCALE_CHANGED")
    eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
    for _,event in ipairs({"PLAYER_XP_UPDATE","UPDATE_EXHAUSTION","UPDATE_FACTION","PLAYER_LEVEL_UP"}) do eventFrame:RegisterEvent(event) end
    eventFrame:RegisterEvent("QUEST_WATCH_UPDATE")
    eventFrame:RegisterEvent("BAG_UPDATE")
    eventFrame:RegisterEvent("UNIT_AURA")
    eventFrame:RegisterEvent("MERCHANT_SHOW");eventFrame:RegisterEvent("MERCHANT_CLOSED")
    eventFrame:RegisterEvent("ITEM_LOCK_CHANGED")
    eventFrame:RegisterEvent("PLAYER_MONEY")
    pcall(eventFrame.RegisterEvent,eventFrame,"GET_ITEM_INFO_RECEIVED")
    eventFrame:RegisterEvent("UPDATE_BINDINGS")
    eventFrame:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
    eventFrame:RegisterEvent("FRIENDLIST_UPDATE");eventFrame:RegisterEvent("GUILD_ROSTER_UPDATE")
    pcall(UI.social)
    if IsInGuild and IsInGuild() and GuildRoster then pcall(GuildRoster) end
    eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    if C_NamePlate then
        pcall(eventFrame.RegisterEvent,eventFrame,"NAME_PLATE_UNIT_ADDED")
        pcall(eventFrame.RegisterEvent,eventFrame,"NAME_PLATE_UNIT_REMOVED")
    end
    eventFrame:SetScript("OnEvent",function(_,event,token,success)
        if event=="MODIFIER_STATE_CHANGED" and (token=="LSHIFT" or token=="RSHIFT") then UI.dropModifier();UI.helpModifier() end
        if artEvents[event] or event=="UPDATE_BINDINGS" or event=="SPELLS_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
            UI.artVersion=(UI.artVersion or 0)+1;UI.actionWake=true
            if artEvents[event] then return end
        elseif event=="BAG_UPDATE" then
            UI.countVersion=(UI.countVersion or 0)+1
        elseif event=="ACTIONBAR_UPDATE_COOLDOWN" then
            UI.actionWake=true;return
        end
        if event=="PLAYER_REGEN_ENABLED" then
            UI.flushRack()
            if UI.restorePending then UI.restorePending=nil;UI.original(false) end
            if not EchoLedgerMenuButton then addLedgerShortcut() end
            if not UI.unlocked then syncMoves(false) end
        end
        if event=="PLAYER_ENTERING_WORLD" then UI.watchRun(true);UI.releasePlate();tokens={};auraDirty={};UI.scanPlates=0 end
        if event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" or event=="PLAYER_ENTERING_WORLD" then UI.recheck=.5;return end
        if event=="FRIENDLIST_UPDATE" and UI.widgets.group then UI.widgets.group.friends=nil end
        if event=="FRIENDLIST_UPDATE" or event=="GUILD_ROSTER_UPDATE" then pcall(UI.social);return end
        if event=="UPDATE_BINDINGS" then UI.keyVersion=(UI.keyVersion or 0)+1;UI.rebindBags=true;UI.extraClock=.45;return end
        if event=="UNIT_AURA" then
            local party=UI.widgets.party
            local index=token=="player" and 1 or tonumber(token and token:match("^party(%d)$"))
            if index and party then
                local row=party.cells[token=="player" and 1 or index+1]
                if row then row.nextAura=0 end
            end
            if token=="player" then
                UI.aurasDirty=true;UI.widgets.classHUD.buffDue=0;return
            end
        end
        if event=="UNIT_AURA" and token and tokens[token] then auraDirty[token]=true;return end
        if event=="MERCHANT_SHOW" or event=="MERCHANT_CLOSED" then
            UI.merchant=event=="MERCHANT_SHOW";UI.refreshBags();return
        end
        if event=="PLAYER_MONEY" then UI.refreshBagMoney();return end
        if event=="GET_ITEM_INFO_RECEIVED" then
            if success~=false and UI.pendingItems and UI.pendingItems[tonumber(token)] then UI.bagDirty=true end
            return
        end
        if event=="BAG_UPDATE" or event=="ITEM_LOCK_CHANGED" then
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
            return
        end
        if event=="UPDATE_SHAPESHIFT_FORMS" or event=="UNIT_PET" and token=="player" then
            UI.classRefresh=true;return
        end
        if event=="SPELLS_CHANGED" then
            meter.rendered=nil
            UI.widgets.classHUD.abilityDue=0
            if shaman then UI.refreshBook=true end
            return
        end
        if event=="NAME_PLATE_UNIT_ADDED" and token then
            tokens[token]=true
            if phase==2 then UI.newPlate=true end
            return
        end
        if event=="NAME_PLATE_UNIT_REMOVED" and token then tokens[token]=nil;auraDirty[token]=nil;UI.releasePlate(token);return end
        if event=="PLAYER_REGEN_DISABLED" and not UI.saved and not UI.perf and not EchoLedgerArchive().perfSample then
            UI.startPerf(true)
        end
        if event=="PLAYER_REGEN_DISABLED" and UI.unlocked then UI.setLock(false)
        elseif event=="PLAYER_REGEN_DISABLED" and UI.saved then close(false)
        elseif event=="PLAYER_REGEN_ENABLED" and UI.pending then UI.pending=false;applyLayout() end
    end)
end
end

-- Customization end
-- Compare each frame interval with our preceding layout tick. No per-frame
-- samples are retained, and addon memory is queried only at the endpoints.
do
local function memory()
    if not UpdateAddOnMemoryUsage or not GetAddOnMemoryUsage then return end
    if not pcall(UpdateAddOnMemoryUsage) then return end
    local ok,kb=pcall(GetAddOnMemoryUsage,"EchoLedger")
    if ok and type(kb)=="number" then return math.floor(kb+.5) end
end
-- Keep summaries independent from the rolling buckets. Never scan addon
-- memory during a slowdown. Manual samples refresh Ledger's memory count.
local function fpsLimit(name)
    if not GetCVar then return end
    local ok,v=pcall(GetCVar,name)
    if ok then return tonumber(v) end
end
local function checkpoint(s,why)
    local log=EchoLedgerArchive()
    local key=why=="manual" and "lagReports" or "lagEvents"
    local list=log[key] or {}
    log[key]=list
    local row={at=time and time(),reason=why,elapsed=s.elapsed,session=s.started,
        fps=s.fps,near30=s.near30,limit=fpsLimit("maxFPS"),background=fpsLimit("maxFPSBk"),
        combat=UnitAffectingCombat and UnitAffectingCombat("player") and true or false,
        frames=0,seconds=0,over25=0,heavy=0,worst=0,peak=0,regular=0}
    for _,b in ipairs(s.buckets) do
        row.frames=row.frames+b.frames;row.seconds=row.seconds+b.seconds
        row.over25=row.over25+b.over25;row.heavy=row.heavy+b.hudHeavy
        row.regular=row.regular+(b.regular or 0)
        if b.worst>row.worst then row.worst=b.worst;row.before=b.before;row.work=b.work end
        row.peak=math.max(row.peak,b.peak)
        if b.low then row.low=math.min(row.low or b.low,b.low) end
        if b.ping then row.ping=math.max(row.ping or 0,b.ping) end
    end
    local trend=log.memoryTrend
    local last=trend and trend[#trend]
    if last and last.at and row.at and last.at<=row.at and row.at-last.at<=60 then
        row.sampleAge=row.at-last.at;row.sampleKB=last.ledger;row.addonsKB=last.total
    end
    if why=="manual" then row.ledgerKB=memory() end
    if #list>=12 then table.remove(list,1) end
    list[#list+1]=row
    return row
end
-- A bounded history catches isolated stalls outside the timed combat test.
-- Only counters are saved. The full UI and the renderer run outside this timer.
function UI.stallTick(dt,cost)
    local s=UI.stalls
    if not s then
        s={buckets={},index=0,started=time and time(),elapsed=0,regular=0,near30=0};UI.stalls=s
        local log=EchoLedgerArchive()
        if log.recentFrames and log.recentFrames.index>0 then log.previousFrames=log.recentFrames end
        log.recentFrames=s
        return
    end
    local b=s.buckets[s.index]
    if not b or b.seconds>=10 then
        s.index=s.index%12+1
        b={seconds=0,frames=0,slow=0,worst=0,peak=0,overlap=0,over12=0,over17=0,over25=0,hudHeavy=0}
        if time then b.started=time() end
        s.buckets[s.index]=b
    end
    b.seconds=b.seconds+dt;b.frames=b.frames+1
    s.elapsed=s.elapsed+dt
    if dt>=.0315 and dt<=.0355 then
        b.regular=(b.regular or 0)+1;s.regular=s.regular+1
    end
    if dt>=.012 then
        b.over12=b.over12+1
        if dt>=1/60 then b.over17=b.over17+1 end
        if dt>=.025 then b.over25=b.over25+1 end
        if (s.last or 0)>2 then b.hudHeavy=b.hudHeavy+1 end
    end
    s.span=(s.span or 0)+dt;s.count=(s.count or 0)+1
    if s.span>=1 then
        local fps=s.count/s.span
        -- Record sustained drops even when no individual frame exceeds 100 ms.
        s.fps=fps
        local base=s.typicalFPS or fps
        s.dipSeconds=fps<base*.6 and (s.dipSeconds or 0)+1 or 0
        if s.baseline and s.dipSeconds==3 and s.elapsed>=(s.nextSpike or 0) then
            local row=checkpoint(s,"fpsDrop")
            row.baselineFPS=base;row.currentPing=s.ping;row.phase=b.peakWork
            s.nextSpike=s.elapsed+20
        end
        s.typicalFPS=base+(fps-base)*.05
        s.near30=fps>=28 and fps<=32 and s.regular>=s.count*.8 and s.near30+1 or 0
        s.regular=0
        if s.elapsed>=20 and not s.baseline then
            s.baseline=true;checkpoint(s,"baseline")
        elseif s.near30==1 and s.elapsed>=5 and s.elapsed>=(s.nextEvent or 0) then
            checkpoint(s,"steady30");s.nextEvent=s.elapsed+15
        end
        if not b.low or fps<b.low then b.low=fps end
        if GetNetStats then
            local ok,_,_,home,world=pcall(GetNetStats)
            local latency=ok and (tonumber(world) or tonumber(home))
            if latency and latency>0 then
                s.ping=latency
                b.ping=math.max(b.ping or 0,latency)
                b.minPing=math.min(b.minPing or latency,latency)
            end
        end
        s.span=0;s.count=0
    end
    if s.baseline and s.elapsed>=(s.nextSpike or 0) and
        (dt>=.1 or (s.last or 0)>=12 or (s.ping or 0)>=250) then
        local row=checkpoint(s,dt>=.1 and "freeze" or (s.last or 0)>=12 and "hud" or "latency")
        row.interval=dt*1000;row.tick=s.last;row.phase=s.work;row.currentPing=s.ping
        if type(gcinfo)=="function" then local ok,kb=pcall(gcinfo);if ok then row.luaKB=kb end end
        s.nextSpike=s.elapsed+20
    end
    if dt>.05 then
        b.slow=b.slow+1
        if (s.last or 0)>5 then b.overlap=b.overlap+1 end
    end
    if dt*1000>b.worst then
        b.worst=dt*1000;b.before=s.last;b.work=s.work
    end
    s.last=cost
    s.work=UI.tickPart
    if s.last and s.last>b.peak then b.peak=s.last;b.peakWork=s.work end
end
function UI.stallReport(previous)
    local s=UI.stalls
    if previous then s=EchoLedgerArchive().previousFrames end
    if not s or s.index==0 then say("Waiting for frames.");return end
    local slow,seconds,overlap,peak,worst=0,0,0,0,s.buckets[s.index]
    local frames,n12,n17,n25,heavy,low,ping,base=0,0,0,0,0
    local phase
    for _,b in ipairs(s.buckets) do
        slow=slow+b.slow;seconds=seconds+b.seconds;overlap=overlap+b.overlap
        frames=frames+b.frames
        n12=n12+(b.over12 or 0);n17=n17+(b.over17 or 0);n25=n25+(b.over25 or 0)
        heavy=heavy+(b.hudHeavy or 0)
        if b.low then low=math.min(low or b.low,b.low) end
        if b.ping then ping=math.max(ping or b.ping,b.ping);base=math.min(base or b.minPing,b.minPing) end
        if b.worst>worst.worst then worst=b end
        if b.peak>peak then peak=b.peak;phase=b.peakWork end
    end
    if seconds<=0 then return end
    if not previous then
        local row=checkpoint(s,"manual")
        say(("Saved   last second %s FPS   32-35 ms frames %d   caps %s / %s (background)"):format(
            row.fps and ("%.0f"):format(row.fps) or "-",row.regular,row.limit or "?",row.background or "?"))
    end
    local network=ping and ("   Ping %d-%d ms"):format(base,ping) or ""
    say(("%.0fs   %.0f FPS avg%s   worst %.1fms%s"):format(seconds,frames/seconds,low and ("   %.0f FPS low (1s)"):format(low) or "",worst.worst,network))
    if worst.over12 then
        say(("Frames at least 12ms: %d   16.7ms: %d   25ms: %d   over 50ms: %d"):format(n12,n17,n25,slow))
        if worst.before then say(("%d of %d frames at least 12ms followed HUD work above 2ms."):format(heavy,n12)) end
    end
    if worst.before then
        say(("Before worst frame  %s %.2fms   HUD peak  %s %.2fms   %d frames over 50ms after HUD work above 5ms"):format(worst.work or "HUD",worst.before,phase or "HUD",peak,overlap))
    else say("HUD timing unavailable for this frame.") end
end
function UI.startPerf(auto)
    if not debugprofilestop then
        if not auto then say("The client has no addon timer.") end
        return
    end
    UI.perf={initialKB=memory(),seconds=0,frames=0,slow=0,worst=0,longest=0,total=0,previous=0,overlap=0}
    if not auto then say("Measuring for 90 seconds. /ledger perf again ends early.") end
end
function UI.endPerf()
    local s=UI.perf
    UI.perf=nil
    if s.frames==0 then say("No frames sampled yet.");return end
    s.finalKB=memory()
    s.report=("Over %.0fs   %d frames above 50ms   worst %.1fms   HUD avg %.2fms / peak %.2fms   %d slow frames after a HUD tick above 5ms"):format(
        s.seconds,s.slow,s.worst,s.total/s.frames,s.longest,s.overlap)
    if s.initialKB and s.finalKB then s.report=s.report..("   Ledger %d to %d KiB"):format(s.initialKB,s.finalKB) end
    EchoLedgerArchive().perfSample=s
    say(s.report)
end
function UI.frameTime(s,dt,cost)

    if s.warm then
        s.seconds=s.seconds+dt;s.frames=s.frames+1;s.total=s.total+cost
        s.worst=math.max(s.worst,dt*1000);s.longest=math.max(s.longest,cost)
        if dt>.05 then
            s.slow=s.slow+1
            if s.previous>5 then s.overlap=s.overlap+1 end
        end
    end
    s.warm=true;s.previous=cost
    if s.seconds>=90 then UI.endPerf() end
end
end
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:SetScript("OnEvent",function()
    if db then return end
    local log=EchoLedgerArchive()
    if type(log.meter)~="table" then log.meter={} end
    db=log.meter
    if type(db.total)~="table" then db.total=blank() end
    local total=db.total
    if type(total.rows)~="table" then total.rows={} end
    for i=1,4 do if type(total.rows[i])~="table" then total.rows[i]={} end end
    if type(total.roles)~="table" then total.roles={} end
    total.seconds=tonumber(total.seconds) or 0;total.fights=tonumber(total.fights) or 0
    db.page=math.min(9,math.max(1,math.floor(tonumber(db.page) or 1)))
    db.mode=math.min(5,math.max(1,math.floor(tonumber(db.mode) or 1)))
    if db.overall==nil then db.overall=true end
    buildStats();buildMeter();UI.init();statsUpdate();refresh()
end)
driver:SetScript("OnUpdate",function(_,dt)
    if not db then return end
    local sample=UI.perf
    local start=debugprofilestop and debugprofilestop()
    UI.tickPart="Motion"
    UI.tick(dt)
    elapsed=elapsed+dt;statsClock=statsClock+dt
    local f=EchoLedgerCurrentFight()
    if statsClock>=(f and not f.stop and .1 or .4) then
        UI.tickPart=UI.tickPart=="Motion" and "Stats" or "Combined"
        statsClock=0;statsUpdate()
    end
    if elapsed>=(meter.sizing and .04 or f and not f.stop and .1 or .5) then
        UI.tickPart=UI.tickPart=="Motion" and "Meter" or "Combined"
        elapsed=0;refresh(true)
    end
    local cost=start and math.max(0,debugprofilestop()-start)
    if sample and cost then UI.frameTime(sample,dt,cost) end
    UI.stallTick(dt,cost)
end)
SLASH_ECHOLEDGERPANEL1="/ledger"
SlashCmdList.ECHOLEDGERPANEL=function(msg)
    if not db then return end
    local cmd=msg:lower():match("^%s*(%S*)")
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
    elseif cmd=="pins" then UI.openPins();return
    elseif cmd=="bags" then UI.toggleBags();return
    elseif cmd=="chat" then
        if UI.saved then say("Use the Chat tab during preview.");return end
        db.hud.chat.enabled=not db.hud.chat.enabled
        local ok,err=pcall(UI.chatLayout,db.hud.chat)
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
        for _,f in ipairs({stats,meter}) do
            local c=f.cfg
            c.x=f==stats and .15 or .84;c.y=f==stats and .25 or .55
            c.scale=1;c.hidden=false;c.mini=false
            if f==meter then c.width=346;c.height=250;f:SetWidth(c.width) end
            visibility(f);place(f)
        end
    elseif cmd=="stats" or cmd=="meter" then
        local f=cmd=="stats" and stats or meter
        f.cfg.hidden=not f.cfg.hidden;visibility(f)
    elseif cmd=="reset" then
        reset()
        if GetTime()<resetUntil then say("Repeat /ledger reset within 4 seconds to clear the meter.") end
    else
        say("/ledger  /  tools  /  group  /  bars  /  chat  •  stats  •  meter  •  home  •  reset  •  sound")
        say("Use /ledger unlock or /ledger lock to control movement. Scroll the title to scale or the list to browse.")
    end
    statsUpdate();refresh()
end
end

