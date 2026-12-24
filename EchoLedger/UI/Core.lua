EchoLedgerModule("Core", function(UI,shared)

local driver=CreateFrame("Frame")
-- Initialized later in shared: db, stats, meter, refresh, statsUpdate
shared.scroll,shared.elapsed,shared.statsClock,shared.resetUntil=0,0,0,0
local modes={"Damage","Healing","Taken","Procs","Threat","Elements","Echoes"}
local colors={{.10,.53,.74},{.07,.59,.42},{.76,.29,.19},{.46,.33,.79},{.78,.53,.12}}
shared.mint="|cff76ebce"
local gold="|cffffce7d"
local muted="|cff9cafc5"
local function say(s) DEFAULT_CHAT_FRAME:AddMessage(shared.mint.."Echo Ledger|r  "..s) end
local function number(n)
    if n==nil then return "–" end
    if n>=999950 then return ("%.2fm"):format(n/1000000) end
    if n>=10000 then return ("%.1fk"):format(n/1000) end
    return tostring(math.floor(n+.5))
end
local function pct(n) return n and ("%.1f%%"):format(n) or "–" end
local function timeLabel(n)
    if n>0 and n<1 then return ("%dms"):format(math.min(999,math.max(1,math.floor(n*1000+.5)))) end
    return ("%d:%02d"):format(math.floor(n/60),math.floor(n%60))
end
local function blank() return {seconds=0,rows={{},{},{},{}},roles={},fights=0} end
-- Store combined masks as a single damage bucket. Copy amounts rather than
-- aliasing the live fight, especially for a reset during combat.
function UI.mergeSchools(row,amounts,sign)
    if not amounts then return end
    local totals=row.schools or {}
    for mask,n in pairs(amounts) do
        local amount=(totals[mask] or 0)+sign*n
        totals[mask]=amount>0 and amount or nil
    end
    row.schools=totals
end
local function add(t,key,label,value,hits,extra,kind,icon)
    local r=t[key]
    if not r then
        r={name=label,n=0,hits=0,extra=0,kind=kind,icon=icon}
        t[key]=r
    end
    r.n=r.n+value;r.hits=r.hits+(hits or 0);r.extra=r.extra+(extra or 0)
end
-- Keep the evidence separate until after a mid-fight reset has been
-- subtracted. One activation can emit a cast, many auras and many hits.
function UI.echoSignals(dst,src,sign)
    dst.casts=(dst.casts or 0)+sign*(src.casts or 0)
    dst.auras=(dst.auras or 0)+sign*(src.auras or 0)
    dst.flow=(dst.flow or 0)+sign*(src.flow or 0)
    if sign>0 then
        dst.triggers=(dst.triggers or 0)+(src.triggers or 0)
        dst.estimated=dst.estimated or src.estimated
        dst.partial=dst.partial or src.partial
    end
end
UI.linkFields={"damage","casts","auras","flow","direct","triggers"}
function UI.mergeLinks(dst,src,sign)
    if not src.links then return end
    dst.links=dst.links or {}
    for name,v in pairs(src.links) do
        local x=dst.links[name] or {}
        dst.links[name]=x
        for _,k in ipairs(UI.linkFields) do
            if v[k] then x[k]=(x[k] or 0)+sign*v[k] end
        end
    end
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
            local legacy=r.kind=="Echo" and rows[key] and rows[key].triggers==nil and rows[key].n>0
            add(rows,key,r.name,sign*r.n,sign*r.hits,sign*r.extra,r.kind,r.icon)
            if r.kind=="Echo" then
                UI.echoSignals(rows[key],r,sign)
                if sign>0 or rows[key].links then UI.mergeLinks(rows[key],r,sign) end
                if legacy and sign>0 then rows[key].partial=true end
            end
            if r.schools then UI.mergeSchools(rows[key],r.schools,sign) end
        end
    end
end
local function capture(f,mode,links)
    local s=blank()
    s.fights=1;s.seconds=math.max(0,(f.stop or GetTime())-f.start)
    for i=1,12 do s.roles[i]=f.roles[i] end
    if not mode or mode==1 then
        for k,v in pairs(f.skills) do
            local icon=v[1]:match("%.([%w_%-]+)$")
            add(s.rows[1],k,k:sub(2),v[2],v[3],v[4],k:sub(1,1)=="P" and "Pet / totem" or "Skill",icon and "Interface\\Icons\\"..icon)
            if v.schools then UI.mergeSchools(s.rows[1][k],v.schools,1) end
        end
        for id,v in pairs(f.echoes) do
            if v[2]>0 or (v[4] or 0)>0 or (v[5] or 0)>0 or (v[7] or 0)>0 then
                local name,_,icon=GetSpellInfo(id)
                add(s.rows[1],"E"..id,name or ("Echo "..id),v[2],v[3],v[6],"Echo",icon)
                local r=s.rows[1]["E"..id]
                if not mode or links=="E"..id then UI.mergeLinks(r,v,1) end
                r.casts=v[4] or 0;r.auras=v[5] or 0;r.flow=v[7] or 0
                if v.schools then UI.mergeSchools(r,v.schools,1) end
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
local function segment(f,mode,links)
    local s=capture(f,mode,links)
    if baseline then
        merge(s,baseline,-1,mode);s.fights=1
    end
    for _,r in pairs(s.rows[1]) do
        if r.kind=="Echo" then
            local direct=math.max(0,r.hits-r.extra)
            r.triggers=r.casts>0 and r.casts or r.flow>0 and r.flow or r.auras>0 and r.auras or direct
            if r.links then
                local field=r.casts>0 and "casts" or r.flow>0 and "flow" or r.auras>0 and "auras" or "direct"
                for _,x in pairs(r.links) do x.triggers=math.max(0,x[field] or 0) end
            end
            r.estimated=r.casts==0 and r.triggers>0
            r.partial=r.triggers==0 and r.n>0
        end
    end
    return s
end
function UI.data()
    local store=EchoLedgerCombatLog().meter
    if type(store.total)~="table" then store.total=blank() end
    return store
end
function EchoLedgerRecordMeter(f)
    if not shared.db then return end
    local s=segment(f)
    baseline=nil;local saved=UI.data();saved.last=s;merge(saved.total,s,1)
    shared.elapsed=1
end
local function readSegment(mode,links)
    local f=EchoLedgerCurrentFight()
    local live=f and not f.stop
    local s=live and segment(f,mode,links) or nil
    if shared.db.overall then
        if not live then return UI.data().total,false end
        -- Ranking combines historical rows lazily. Threat only needs roles.
        if mode and mode<5 then
            s.seconds=s.seconds+UI.data().total.seconds
            return s,true,UI.data().total
        end
        merge(s,UI.data().total,1,mode)
    end
    return s or UI.data().last or blank(),live
end
local function reset(quick,automatic)
    if UI.saved and not automatic then say("Close the layout preview before resetting combat data.");return end
    if not quick and GetTime()>=shared.resetUntil then
        shared.resetUntil=GetTime()+4;shared.refresh();return
    end
    local f=EchoLedgerCurrentFight()
    baseline=f and not f.stop and capture(f) or nil
    if baseline then baseline.damage=f.damage;baseline.procs=f.procCount end
    UI.data().total=blank();UI.data().last=nil;shared.scroll=0;shared.resetUntil=0
    shared.meter.history=nil;shared.meter.rendered=nil;shared.meter.echoView=nil;shared.meter.schoolView=nil;shared.meter.schoolCache=nil;shared.meter.echoCache=nil;shared.stats.combatTotals=nil
    say("Meter cleared. Fight history kept.");shared.refresh()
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
-- Shift changes the dungeon loot preview, independently of HUD tooltips.
function UI.tips(key)
    local opts=shared.db and shared.db.hud and shared.db.hud.tooltips
    return not opts or opts[key]~=false
end
function UI.controlTips(b)
    local f=b
    for i=1,8 do
        if not f or f==UIParent then break end
        if f==shared.meter then return UI.tips("meter") end
        if f==shared.stats then return UI.tips("stats") end
        if f==EchoLedgerInventory then return UI.tips("inventory") end
        if f==EchoLedgerOptions then return UI.tips("editor") end
        if f==EchoLedgerDungeons or f==EchoLedgerDungeonProgress then return UI.tips("dungeons") end
        if f.key and UI.widgets and UI.widgets[f.key]==f then return UI.tips(f.key) end
        f=f.GetParent and f:GetParent()
    end
    return true
end
function UI.lootShift()
    return IsShiftKeyDown and IsShiftKeyDown()
end
function UI.spellTip(id,name)
    if id and id>0 then
        local fn=GameTooltip.SetSpellByID or GameTooltip.SetHyperlink
        if fn and pcall(fn,GameTooltip,GameTooltip.SetSpellByID and id or "spell:"..id)
            and (not GameTooltip.NumLines or GameTooltip:NumLines()>0) then return end
    end
    GameTooltip:SetText(name or "Spell")
end
function UI.clearHelp(b)
    if GameTooltip:IsOwned(b) or (b.helpSource and GameTooltip:IsOwned(b.helpSource)) then GameTooltip:Hide() end
    b.helpSource=nil
end
function UI.leaveButton(b)
    UI.hover(b,false);UI.clearHelp(b)
end
local function showButtonTip(b)
    if not b.tip or b.quiet or not UI.controlTips(b) then return end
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
        local h=shared.db and shared.db.hud
        local ms=h and h.animations and h.hoverFade or 0
        if immediate or ms==0 or target==b.hoverValue then
            active[b]=nil;draw(b,target);return
        end
        if target==1 and b.hoverValue<.32 then draw(b,.32) end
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
            b:HookScript("OnHide",function(self) UI.hover(self,false,true);UI.clearHelp(self) end)
        end
    end
end
local function button(f,x,y,w,action,right,plain)
    local b=CreateFrame("Button",nil,f)
    b:SetSize(w,22)
    if right then b:SetPoint("TOPRIGHT",-x,-y) else b:SetPoint("TOPLEFT",x,-y) end
    b.label=text(b,0,2,w,"CENTER","GameFontNormal")
    if not plain then UI.highlight(b) end
    b:SetScript("OnEnter",function(self) UI.hover(self,true);showButtonTip(self) end)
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
    f.cfg.scale=math.max(f==shared.meter and .5 or .7,math.min(1.6,math.floor(value*100+.5)/100))
    place(f)
    if f==shared.meter then shared.refresh() end
    UI.sync()
end
local function visibility(f)
    if f.cfg.hidden then
        f:Hide();f.rendered=nil;f.history=nil;f.combatTotals=nil
    else f:Show() end
    if f.cfg.mini then f.body:Hide() else f.body:Show() end
    for _,edge in pairs(f.edges or {}) do if f.cfg.mini then edge:Hide() else edge:Show() end end
    if f==shared.meter and f.SetMinResize then f:SetMinResize(320,f.cfg.mini and 28 or 170) end
    f:SetHeight(f.cfg.mini and 28 or f.cfg.height)
    for _,tab in ipairs(f.tabs or {}) do
        if f.cfg.mini then tab:Hide() else tab:Show() end
    end
    if f.padlock then
        caption(f.padlock,UI.unlocked and gold.."Lock" or shared.mint.."Unlock","Move all Echo Ledger panels","Unlock to drag panels. Combat locks them again.")
        if f.cfg.mini or UI.saved then f.padlock:Hide() else f.padlock:Show() end
    end
    caption(f.toggle,shared.mint..(f.cfg.mini and "+" or "-"),f.cfg.mini and "Expand" or "Minimize")
end
local function panel(name,key,w,h,x,y)
    local c=shared.db[key] or {width=w,height=h,x=x,y=y}
    shared.db[key]=c
    local f=CreateFrame("Frame",name,UIParent)
    UI.hudRoots[f]=name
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
    f.toggle=button(f.head,4,3,24,function() UI.remember();f.cfg.mini=not f.cfg.mini;visibility(f);place(f);shared.refresh();shared.statsUpdate() end,true)
    if key=="stats" then f.padlock=button(f.head,105,3,54,function() UI.setLock(not UI.unlocked) end) end
    place(f);visibility(f)
    return f
end
local function glass(f,title)
    f.title=text(f.head,11,5,105,nil,"GameFontNormal");f.title:SetText(shared.mint..title)
end
-- Initialized later in shared: pageNames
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
    shared.stats=panel("EchoLedgerStats","stats",274,182,.15,.25)

    glass(shared.stats,"Character")
    shared.stats.title:SetWidth(93)
    if shared.stats.title.SetWordWrap then shared.stats.title:SetWordWrap(false) end
    shared.stats.energy=text(shared.stats.head,106,5,48,"RIGHT")
    shared.stats.page=button(shared.stats.head,30,3,84,function()
        UI.remember();shared.db.page=shared.db.page%#shared.pageNames()+1;shared.statsUpdate();UI.sync()
    end,true)
    shared.stats.talents=button(shared.stats.body,0,0,124,UI.talentWindow)
    shared.stats.talents:ClearAllPoints();shared.stats.talents:SetPoint("BOTTOMLEFT",6,3)
    fill(shared.stats.talents,.08,.17,.23,.96)
    caption(shared.stats.talents,shared.mint.."Talents","Open talents")
    shared.stats.game=button(shared.stats.body,0,0,124,UI.gameWindow)
    shared.stats.game:ClearAllPoints();shared.stats.game:SetPoint("BOTTOMRIGHT",-6,3)
    fill(shared.stats.game,.08,.13,.19,.96)
    caption(shared.stats.game,gold.."Game menu","Open the Escape menu")
    shared.stats.tiles={}
    for i=1,2 do
        local y=5+(i-1)*24
        local back=rect(shared.stats.body,6,y,262,21,.09,.13,.18)
        local bar=rect(shared.stats.body,6,y,262,21,0,0,0)
        bar:SetDrawLayer("BORDER")
        shared.stats.tiles[i]={text(shared.stats.body,12,y+1,60,nil,"GameFontNormal"),
            text(shared.stats.body,73,y+1,138,"RIGHT","GameFontNormal"),
            back=back,bar=bar,percent=text(shared.stats.body,214,y+1,47,"RIGHT")}
    end
    for i=3,10 do
        local x=9+((i-1)%2)*133
        local y=55+math.floor((i-3)/2)*24
        local back=rect(shared.stats.body,5,y-2,264,22,.075,.115,.16)
        shared.stats.tiles[i]={text(shared.stats.body,x,y,67),text(shared.stats.body,x+69,y,54,"RIGHT"),back=back}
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
    if fraction>0 and (shared.stats.cfg.vitals or shared.stats.cfg.layout==4) then
        pair.bar:SetWidth((pair.span or 262)*fraction)
        UI.vitalPaint(shared.stats.body,pair.bar,"stats",pair==shared.stats.tiles[1] and 1 or 2,fraction,pair.span or 262,r,g,b)
        pair.bar:Show()
    else pair.bar:Hide();UI.hideVital(pair.bar) end
end
local function percent(fn,i) if fn then if i then return pct(fn(i)) end return pct(fn()) end return "–" end
shared.pageNames=function()
    return {select(2,UnitClass("player"))=="ROGUE" and "Melee" or "Offense","Defense","Attributes",
        "Magic","Weapons","Recovery","Combat","Resists",UI.class=="SHAMAN" and "Totems" or "Class"}
end
local function statsLayout()
    local c=shared.stats.cfg
    local cols=({2,1,4,2})[c.layout]
    local width=cols==4 and 540 or 274
    local vitals=c.vitals or c.layout==4
    local rows=c.layout==4 and 0 or 8/cols
    c.width=width;c.height=28+(vitals and 50 or 0)+rows*c.spacing+32
    shared.stats:SetWidth(width)
    local function pin(t,x,y,w)
        t:ClearAllPoints();t:SetPoint("TOPLEFT",x,-y);t:SetWidth(w)
    end
    for i=1,2 do
        local pair=shared.stats.tiles[i];local y=5+(i-1)*24
        pair.span=width-12
        pin(pair.back,6,y,pair.span);pin(pair.bar,6,y,1)
        pin(pair[2],73,y+1,width-(c.percent and 136 or 86))
        pin(pair.percent,width-60,y+1,47)
        for _,t in ipairs({pair[1],pair[2],pair.back,pair.bar,pair.percent}) do
            if vitals and (t~=pair.percent or c.percent) and (t~=pair.back or not UI.minimal(c)) then t:Show() else t:Hide() end
        end
    end
    for i=3,10 do
        local pair=shared.stats.tiles[i]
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
    local totals=shared.stats.combatTotals
    if not totals or totals.source~=s or totals.fights~=s.fights then
        totals={source=s,fights=s.fights}
        for i=1,4 do
            local sum=0
            for _,r in pairs(s.rows[i]) do sum=sum+r.n end
            totals[i]=sum
        end
        shared.stats.combatTotals=totals
    end
    return totals[1],totals[2],totals[3],totals[4]
end
local function combatStats(tile)
    local f=EchoLedgerCurrentFight()
    local live=f and not f.stop
    local saved=shared.db.overall and UI.data().total or (not live and UI.data().last)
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
    local duration=EchoLedgerRateSeconds(seconds)
    tile("DPS",number(damage/duration));tile("HPS",number(heal/duration))
    tile("Taken/s",number(taken/duration));tile("Procs",number(procs))
    tile("Dodges",number(role(5)));tile("Parries",number(role(6)))
    tile("Absorbed",number(role(4)));tile("Duration",timeLabel(seconds))
end
local function moreStats(tile)
    if shared.db.page==4 then
        for i,k in ipairs({"Holy","Fire","Nature","Frost","Shadow","Arcane"}) do
            tile(k,number(optional(GetSpellBonusDamage,i+1)))
        end
        tile("S. crit",pct(optional(GetSpellCritChance,4)))
        tile("Healing",number(optional(GetSpellBonusHealing)))
    elseif shared.db.page==5 then

        local main,off
        if UnitAttackSpeed then main,off=UnitAttackSpeed("player") end
        local function speed(n) return n and ("%.2fs"):format(n) or "–" end
        local lo,hi,ol,oh
        if UnitDamage then lo,hi,ol,oh=UnitDamage("player") end
        tile("Main",speed(main));tile("Offhand",speed(off))
        tile("MH avg",number(lo and hi and (lo+hi)/2 or nil));tile("OH avg",number(ol and oh and (ol+oh)/2 or nil))
        tile("Crit",pct(optional(GetCritChance)));tile("Haste",pct(optional(GetCombatRatingBonus,CR_HASTE_MELEE or 18)))
        tile("Hit",pct(optional(GetCombatRatingBonus,CR_HIT_MELEE or 6)));tile("Expert.",number(optional(GetExpertise)))
    elseif shared.db.page==6 then
        local regen,casting
        if GetManaRegen and UnitPowerType("player")==0 then regen,casting=GetManaRegen() end
        tile("MP5",number(regen and regen*5));tile("Cast MP5",number(casting and casting*5))
        tile("HP lost",number(math.max(0,UnitHealthMax("player")-UnitHealth("player"))))
        tile("Pwr lost",number(math.max(0,UnitPowerMax("player")-UnitPower("player"))))
        tile("Spirit",number(select(2,UnitStat("player",5))))
        tile("Intellect",number(select(2,UnitStat("player",4))))
        tile("Healing",number(optional(GetSpellBonusHealing)))
        tile("Speed",pct(GetUnitSpeed and GetUnitSpeed("player")/7*100 or nil))
    elseif shared.db.page==7 then
        combatStats(tile)
    elseif shared.db.page==8 then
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
    local identity=(level and level>0 and gold..level.."|r " or "")..shared.mint..(UnitName("player") or "Player")
    setLabel(shared.stats.title,shared.stats.cfg.mini and shared.mint.."HP "..number(hp) or identity)
    local rogue=select(2,UnitClass("player"))=="ROGUE"
    setLabel(shared.stats.energy,shared.stats.cfg.mini and gold..number(power) or "")
    local names=shared.pageNames()
    caption(shared.stats.page,gold..names[shared.db.page],names[shared.db.page],"Show "..names[shared.db.page%#names+1])
    if shared.stats.cfg.mini then return end
    local maxHP=UnitHealthMax("player")
    local testHP,testPower=UI.vitalDemo("stats")
    if testHP then hp=math.floor(testHP*maxHP);power=math.floor(testPower*UnitPowerMax("player")) end
    UI.previewTag(shared.stats,testHP or shared.stats.cfg.ghost)

    local health=UI.tint(shared.db.hud.healthTint)
    local powerTint=UI.tint(shared.db.hud.powerTint)
    gauge(shared.stats.tiles[1],"Health",hp,maxHP,health and health[3]*.54 or .04,
        health and health[4]*.54 or .46,health and health[5]*.54 or .24)
    gauge(shared.stats.tiles[2],resource[1],power,UnitPowerMax("player"),powerTint and powerTint[3]*.54 or resource[2],
        powerTint and powerTint[4]*.54 or resource[3],powerTint and powerTint[5]*.54 or resource[4])
    local n=2
    local function tile(name,v)
        n=n+1
        local slot=UI.slot(n-2,name)
        if not slot then return end
        local pair=shared.stats.tiles[slot+2]
        pair.used=true;setLabel(pair[1],muted..name);setLabel(pair[2],v)
    end
    if shared.db.page>3 then moreStats(tile);return end
    if shared.db.page==1 then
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
    elseif shared.db.page==2 then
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

shared.statsUpdate=function()
    if not shared.stats or shared.stats.cfg.hidden then return end
    if type(shared.db.page)~="number" or shared.db.page<1 or shared.db.page>9 or shared.db.page%1~=0 then shared.db.page=1 end
    drawStats()
    if shared.stats.cfg.mini then return end
    for i=3,10 do
        local pair=shared.stats.tiles[i]
        if not pair.used then setLabel(pair[1],"");setLabel(pair[2],"") end
        pair.used=nil
    end
end
local meterFallback={
    "Interface\\Icons\\INV_Misc_QuestionMark","Interface\\Icons\\Spell_Nature_HealingWaveGreater",
    "Interface\\Icons\\Ability_Warrior_DefensiveStance","Interface\\Icons\\Spell_Nature_Lightning"
}

shared.driver=driver
shared.modes=modes
shared.colors=colors
shared.gold=gold
shared.muted=muted
shared.say=say
shared.number=number
shared.pct=pct
shared.timeLabel=timeLabel
shared.blank=blank
shared.add=add
shared.readSegment=readSegment
shared.reset=reset
shared.rect=rect
shared.fill=fill
shared.fontRoot=fontRoot
shared.text=text
shared.showButtonTip=showButtonTip
shared.caption=caption
shared.button=button
shared.pos=pos
shared.place=place
shared.zoom=zoom
shared.visibility=visibility
shared.panel=panel
shared.glass=glass
shared.buildStats=buildStats
shared.resources=resources
shared.generic=generic
shared.setLabel=setLabel
shared.statsLayout=statsLayout
shared.optional=optional
shared.meterFallback=meterFallback
end)
