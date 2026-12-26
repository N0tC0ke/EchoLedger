EchoLedgerModule("Editor", function(UI,shared)
local blank=shared.blank
local add=shared.add
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local showButtonTip=shared.showButtonTip
local caption=shared.caption
local button=shared.button
local place=shared.place
local loadView=shared.loadView
local defaults=shared.defaults
local clamp=shared.clamp
local locked=shared.locked
local layoutDefaults=shared.layoutDefaults
local cfg=shared.cfg
local decorate=shared.decorate
local reskin=shared.reskin
local unitLayout=shared.unitLayout
local stripLayout=shared.stripLayout
local actionLayout=shared.actionLayout
local displayCfg=shared.displayCfg
local unitControls=shared.unitControls
local questLayout=shared.questLayout
local report=shared.report
local updateWidgets=shared.updateWidgets
local nativeLayout=shared.nativeLayout
local paintControls=shared.paintControls
local applyBars=shared.applyBars

local function applyLayout()
    if UI.combatDraft and UI.saved then return end
    if UI.betaTargets then UI.restoreBetaHosts(true) end
    UI.plateVersion=(UI.plateVersion or 0)+1
    local run=shared.db.hud.run
    if not run.coinLayout then run.compact=true;run.coins=true;run.coinLayout=true end
    local inv=shared.db.hud.inventory
    if not inv.favoriteView then inv.separate=true;inv.favoriteView=true end
    UI.refreshColors(shared.db.hud)
    UI.closeRack()
    UI.rackReady=false;UI.rackCache={}
    applyBars()
    UI.updateExtras(true)

    local ok,err=pcall(UI.chatLayout,shared.db.hud.chat)
    if not ok then UI.chatFailed(err) end
    reskin()
    UI.watched={};UI.watchNames={};UI.classAuraDirty=true
    for _,id in ipairs(shared.db.hud.watch) do
        if id>0 then
            UI.watched[id]=true
            local name=GetSpellInfo(id)
            if name then UI.watchNames[name]=true end
        end
    end
    for key,f in pairs(UI.widgets) do
        if not f.bar then
            local c=UI.previewCfg(displayCfg(key));f.cfg=c
            if key=="life" then UI.layoutLife(f,c)
            elseif f.classCells then UI.layoutClass(f,c)
            elseif f.groupPanel then UI.groupLayout(f,c)
            elseif key=="map" or key=="run" then
                f:SetSize(c.width or c.size,60)
            elseif f.lines then
                f.dockX=nil;f.due=0;f:SetSize(c.width,48)
                for _,line in ipairs(f.lines) do line:SetWidth(c.width-14) end
            elseif f.index then
                actionLayout(key)
                if c.rack and not c.hidden then UI.rackReady=true end
            elseif key=="plates" then f.bareTrim=nil;f.bare=nil;f.bg:Show();f:SetSize(132,36)
            elseif key=="alerts" then stripLayout(f,c,c.limit,c.limit)
            else unitLayout(f,c);unitControls(key,f) end
            decorate(f,c)
            if key=="quests" then questLayout(f,c) end
            if key=="map" then UI.worldLayout(f) end
        end
    end
    UI.surface(shared.stats,"stats");UI.surface(shared.meter,"meter")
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
    nativeLayout(shared.db.hud)
    UI.flowAuras();UI.buffLayout()
    updateWidgets();shared.statsUpdate();shared.refresh();UI.followDocks();UI.drawRun()
    if not UI.saved then UI.classLayout() end
end
-- Initialized later in shared: edit, render, close
shared.section="Home"
local sections={"Style","Colors","Presets","Vitals","Player","Target","Focus","Action bars","Cooldowns","Timers","Buffs","Watch list","Debuffs","Meter","Character","Stat order","Chat","Minimap","Torment","XP and rep","Quests","Inventory","Bags & menu","Original UI","Clean panels","Party & raid","Profiles","Nameplates","Pet","Class tools","Pet actions","Forms","Dungeons","Docking","Performance","Life bar","HUD tools","Class UI","Experimental"}
local mapping={["Life bar"]="life",Pet="pet",["Class tools"]="classHUD",["Pet actions"]="petCommands",Forms="formCommands",Minimap="map",Torment="run",["XP and rep"]="progress",Quests="quests",Player="player",Target="target",Focus="focus",
    Timers="alerts",Debuffs="plates",Meter="meter",Character="stats"}
function UI.bindSelect(frame,key,other)
    frame:SetScript("OnMouseDown",function() UI.dragged=false end)
    frame:SetScript("OnMouseUp",function(self,mouse)
        if mouse~="LeftButton" then
            if other then other(self,mouse) end
            return
        end
        if UI.dragged or UI.moving then return end
        if key=="meter" and other and not UI.saved then other(self,mouse);return end
        if locked() then return end
        if (key=="buffs" or key=="menu") and UI.unlocked and not UI.saved then UI.toggle() end
        if not UI.saved then return end
        local tab=nil
        local bar=tonumber(key:match("^bar(%d+)$"))
        local totem=tonumber(key:match("^totem(%d+)$"))
        if bar then tab="Action bars";UI.barPick=bar;UI.keyPick=self.dockIndex or 1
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
        if tab and shared.edit.nav[tab] then shared.section=tab;UI.scrollRequest=0;shared.render() end
    end)
end
local function valid() return UI.combatDraft or UI.saved and not locked() end
local function change(fn)
    if not valid() then return end
    UI.remember();fn();applyLayout();shared.render()
end
function UI.plateLook(d)
    change(function()
        local p=shared.db.hud.nameplates[UI.platePick or 1]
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
    local part=UI.classParts[key]
    if part then return part.demo and part.cfg or nil,35,200,100 end
    if key=="inventory" then return shared.db.hud.inventory,55,150,1 end
    if key=="buffs" then return shared.db.hud.auraStyle,50,160,100 end
    if key=="editor" then return shared.db.hud.editor,65,135,100 end
    if b.tile then return UI.tileOptions(shared.db.hud.shortcuts,b.tile),50,175,100 end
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
    popup.value:SetText(shared.mint..value.."%")
    local x=clamp((value-lo)/(hi-lo),0,1)*popup.track:GetWidth()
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
    local part=UI.classParts[b.scaleKey]
    if part then c=UI.touchPart(part);c.scale=value/k;shared.render();return true end
    c.scale=value/k
    if b.scaleKey=="inventory" then UI.refreshBags()
    elseif b.scaleKey=="meter" then
        shared.meter.cfg.scale=c.scale;place(shared.meter);shared.refresh()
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
    p:SetSize(322,73);p:EnableMouse(true);p:EnableMouseWheel(true)
    UI.chromeFill(p,"panel")
    rect(p,0,0,322,2,.29,.92,.78,1)
    p.title=text(p,10,7,212);UI.fonts[p.title]=nil
    p.value=text(p,224,7,54,"RIGHT");UI.fonts[p.value]=nil
    local entry=CreateFrame("EditBox",nil,p);p.entry=entry
    entry:SetAutoFocus(false);entry:SetNumeric(true);entry:SetMaxLetters(3)
    entry:SetFontObject(GameFontHighlight);entry:SetSize(54,22);entry:SetPoint("TOPLEFT",224,-4)
    entry:SetTextInsets(6,4,0,0);UI.chromeFill(entry,"field");entry:Hide()
    local editValue=CreateFrame("Button",nil,p);editValue:SetSize(64,23);editValue:SetPoint("TOPLEFT",218,-4)
    fill(editValue,.1,.4,.45,.12)
    local function finish()
        entry:ClearFocus();entry:Hide();editValue:Show();p.value:Show()
    end
    editValue:SetScript("OnClick",function()
        editValue:Hide();p.value:Hide();entry:SetText(tostring((percent(p.owner))))
        entry:Show();entry:SetFocus();entry:HighlightText()
    end)
    entry:SetScript("OnEscapePressed",finish)
    entry:SetScript("OnEnterPressed",function()
        local value=tonumber(entry:GetText())
        finish()
        if value then resize(p.owner,value) end
    end)
    p.finishEntry=finish;p.editValue=editValue
    p.close=UI.iconButton(p,5,5,22,"close",function() p:Hide() end,"Close scale")
    p.minus=UI.iconButton(p,290,35,26,"minus",function() resize(p.owner,percent(p.owner)-1) end,"Smaller","Decrease by 1%")
    p.plus=UI.iconButton(p,6,35,26,"plus",function() resize(p.owner,percent(p.owner)+1) end,"Larger","Increase by 1%")
    local t=CreateFrame("Frame",nil,p);p.track=t
    t:SetSize(244,28);t:SetPoint("TOPLEFT",39,-34);t:EnableMouse(true)
    rect(t,0,11,244,6,.10,.19,.28,1)
    p.fill=rect(t,0,11,1,6,.22,.79,.69,1);p.fill:SetDrawLayer("BORDER")
    p.knob=rect(t,0,0,8,16,.78,.99,.97,1);p.knob:SetDrawLayer("ARTWORK")
    local function drag()
        if not p.dragging or not usable(p.owner) then return end
        local left=t:GetLeft()
        if not left then return end
        local x=GetCursorPosition()/t:GetEffectiveScale()-left
        local _,lo,hi=percent(p.owner)
        if resize(p.owner,lo+clamp(x/t:GetWidth(),0,1)*(hi-lo),p.changed) then p.changed=true end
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
            if p.clock>=.033 then drag();p.clock=0 end
        end
    end)
    p:SetScript("OnHide",function() finish();p.dragging=nil;p.owner=nil end)
    return p
end
local function open(b)
    if not usable(b) then return end
    if popup and popup:IsShown() and popup.owner==b then popup:Hide();return end
    popup=popup or slider()
    popup.finishEntry();popup.owner=b;popup.dragging=nil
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
        b:SetSize(21,21);b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b.scaleKey=key;b.tile=tile;b.pin=pin;b.scaleName=name
        b.bg=UI.chromeFill(b,"header")
        -- Diagonal arrows mark scale controls, distinct from resize grips.
        for _,v in ipairs({{3,8,2,5},{3,11,5,2},{8,3,5,2},{11,3,2,5},{5,9,2,2},{7,7,2,2},{9,5,2,2}}) do
            rect(b,v[1]+2,v[2]+2,v[3],v[4],.54,.99,.89,1):SetDrawLayer("ARTWORK")
        end
        b:SetScript("OnEnter",function()
            UI.chrome(b.bg,"selected")
            b.tip=name.."  "..percent(b).."%"
            b.hint="Click for 1% controls. Shift-wheel for 1%. Right-click resets."
            showButtonTip(b)
        end)
        b:SetScript("OnLeave",function()
            UI.chrome(b.bg,"header")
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
    if key=="editor" then b:SetPoint("TOPLEFT",f,"TOPLEFT",206*scale,-10*scale)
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
    for key,f in pairs(UI.classParts) do
        if UI.saved and f.demo then handle(f,key,f.label)
        elseif f.scaleHandle then f.scaleHandle:Hide() end
    end
    handle(shared.stats,"stats","Character")
    handle(EchoLedger_chat,"chat","Chat")
    handle(EchoLedgerBuffMover,"buffs","Buffs")
    for i,s in ipairs(UI.shortcuts) do handle(_G["EchoLedgerMenuTile"..i],"menu",s[2],i) end
    if shared.edit and UI.saved then
        shared.edit:SetScale(math.min(shared.db.hud.editor.scale,UIParent:GetHeight()/514,UIParent:GetWidth()/694))
    end
    handle(shared.edit,"editor","Editor")
    draw()
end
function UI.hideScale()
    if popup then popup:Hide() end
end
end
local function restore(value)
    if not value then return end
    change(function() loadView(value);defaults(shared.db,layoutDefaults()) end)
end
local function preview()
    if not valid() then return end
    UI.sample=not UI.sample
    applyLayout();shared.render()
end
local function undo()
    if not valid() then return end
    local last=table.remove(UI.undo)
    if last then
        if last.beforeAll then
            UI.sample=last.beforeAll.sample;UI.peek=last.beforeAll.peek
        end
        UI.classDraft=last.partDraft
        loadView(last);applyLayout();shared.render()
    end
end
local function sampleData()
    local s=blank();s.seconds=25
    local names=shared.rogue and {"Sinister Strike","Auto attack","Counter-strike","Deadly Poison","Unfair Advantage"} or
        {"Lightning Bolt","Chain Lightning","Flame Shock","Searing Totem","Earth Shock"}
    if not shared.rogue and not shared.shaman then
        names={"Auto attack"}
        for i=1,4 do names[i+1]=GetSpellInfo(UI.classSpec[3][i]) or "Ability "..i end
    end
    for i,name in ipairs(names) do
        local n=math.floor(12600/i)
        add(s.rows[1],name,name,n,9-i,2,"Preview")
        local mask=shared.shaman and ({8,8,4,4,8})[i] or shared.rogue and (i==4 and 8 or 1) or i==1 and 1
        if mask then s.rows[1][name].schools={[mask]=n} end
    end
    add(s.rows[1],"E200404","Fire Brand",1860,12,8,"Echo")
    s.rows[1].E200404.schools={[4]=1860};s.rows[1].E200404.triggers=4;s.rows[1].E200404.casts=4
    add(s.rows[2],"h","Healing",2550,3,200,"Healing")
    add(s.rows[3],"d","Melee",1490,9,0,"Incoming")
    add(s.rows[4],"p",shared.rogue and "Counter-strike" or shared.shaman and "Temporal Flow ~" or "Class proc",8,8,0,"Event")
    s.roles={1490,12,120,23,4,2,1,2550,200,1200,8500,10000}
    return s
end
local function layoutGrid()
    if not shared.edit then return end
    local on=UI.saved and shared.db.hud.grid and not shared.db.hud.freePlacement
    local g=UI.grid
    if not on then if g then g:Hide() end;return end
    if not g then
        g=CreateFrame("Frame","EchoLedgerAlignmentGrid",UIParent)
        g:SetAllPoints(UIParent);g:EnableMouse(false);g:SetFrameStrata("BACKGROUND")
        UI.grid=g;g.lines={}
    end
    g:Show()
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local step=shared.db.hud.snap
    if g.sw==w and g.sh==h and g.step==step then return end
    g.sw=w;g.sh=h;g.step=step
    -- At very fine intervals draw major divisions only. The drop outline
    -- still tracks each step. Reuse the same textures across editor changes.
    local stride=step>0 and step*math.max(1,math.ceil(math.max(6,(w+h)/600)/step)) or math.max(w,h)
    local n=0
    local function axis(span,vertical)
        local limit=math.floor(span/(2*stride))
        for i=-limit,limit do
            n=n+1
            local line=g.lines[n] or g:CreateTexture(nil,"BACKGROUND")
            g.lines[n]=line
            local p=span/2+i*stride
            line:ClearAllPoints();line:SetPoint("TOPLEFT",vertical and p or 0,vertical and 0 or -p)
            line:SetSize(vertical and 1 or w,vertical and h or 1)
            line:SetTexture(.64,.85,1,i==0 and .65 or i%5==0 and .22 or .08)
            line:Show()
        end
    end
    axis(w,true);axis(h,false)
    for i=n+1,#g.lines do g.lines[i]:Hide() end
end
local function fixed(f,x,y,w,s,align)
    local t=text(f,x,y,w,align,"GameFontNormal")
    UI.fonts[t]=nil;t:SetText(s)
    return t
end
local function control(f,x,y,w,label,fn,tip)
    local b=button(f,x,y,w,function(...) return UI.editorCall(fn,...) end)
    UI.fonts[b.label]=nil
    caption(b,label,tip or label)
    b.bg=UI.chromeFill(b,"control")
    return b
end

shared.applyLayout=applyLayout
sections[#sections+1]="Astral"
sections[#sections+1]="Themes"
sections[#sections+1]="Motion"
shared.sections=sections
shared.mapping=mapping
shared.valid=valid
shared.change=change
shared.restore=restore
shared.preview=preview
shared.undo=undo
shared.sampleData=sampleData
shared.layoutGrid=layoutGrid
shared.fixed=fixed
shared.control=control
end)
