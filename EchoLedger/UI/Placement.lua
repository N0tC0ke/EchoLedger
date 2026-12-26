EchoLedgerModule("Placement", function(UI,shared)
local say=shared.say
local number=shared.number
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local pos=shared.pos
local place=shared.place
local resources=shared.resources
local generic=shared.generic
local optional=shared.optional
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local cfg=shared.cfg
local frame=shared.frame
local base=shared.base
local unitUpdate=shared.unitUpdate
local clockText=shared.clockText
local totemUpdate=shared.totemUpdate
local secure=shared.secure
local anchorSlot=shared.anchorSlot
local actionUpdate=shared.actionUpdate
local timerUpdate=shared.timerUpdate
local nearby=shared.nearby
local replacing=shared.replacing
local unitButtons=shared.unitButtons
local panelFont=shared.panelFont
local drawProgress=shared.drawProgress
local drawQuests=shared.drawQuests
local autoDock=shared.autoDock
local screenRect=shared.screenRect
local dockPanel=shared.dockPanel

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
        UI.hudRoots[hit]=f.key.." "..i
        hit:SetFrameStrata("MEDIUM");hit:SetClampedToScreen(true)
        hit:RegisterForClicks("LeftButtonUp","RightButtonUp")
        hit:SetAttribute("type","click")
        UI.highlight(hit)
        local function drawHelp(self)
            if not b.actionName or not UI.tips(f.key) then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if pet and GameTooltip.SetPetAction then GameTooltip:SetPetAction(i)
            elseif not pet and GameTooltip.SetShapeshift then GameTooltip:SetShapeshift(i)
            else GameTooltip:SetText(b.actionName) end
            GameTooltip:Show()
        end
        hit:SetScript("OnEnter",function(self) UI.hover(self,true);drawHelp(self) end)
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
UI.commandKeys={"petCommands","formCommands"}
UI.commandRoots={petCommands={"PetActionBarFrame","DragonUI_PetBar"},
    formCommands={"ShapeshiftBarFrame","DragonUI_StanceBar"}}
function UI.layoutClass(f,c)
    local info=f.key=="classHUD"
    local class=UI.class
    local n=info and 6 or f.key=="petCommands" and 10 or math.min(10,optional(GetNumShapeshiftForms) or 0)
    f.count=n;f.due=0;f.buffDue=0;f.abilityDue=0
    if n==0 and (UI.saved or UI.unlocked) then n=3 end
    n=math.max(1,n)
    local cols=math.min(c.columns,n)
    local head=c.labels and c.fontSize+9 or 4
    local w=info and c.width or cols*(c.size+c.gap)-c.gap+8
    local h=info and c.size or math.ceil(n/cols)*(c.size+c.gap)-c.gap
    if info then
        local active=(c.auraMode or 1)>1
        if active then
            f.auraCells=f.auraCells or {}
            f.auraNames={}
            for _,id in ipairs(UI.classAuras[class] or {}) do
                local name=GetSpellInfo(id)
                if name then f.auraNames[name]=true end
                f.auraNames[id]=true
            end
            local size=math.min(c.size,math.floor((w-8-5*c.gap)/6))
            for i=1,6 do
                local b=f.auraCells[i]
                if not b then
                    b=CreateFrame("Frame",nil,f);f.auraCells[i]=b
                    b.icon=fill(b,1,1,1,1)
                    if b.icon.SetTexCoord then b.icon:SetTexCoord(.07,.93,.07,.93) end
                    b.stack=text(b,0,0,size,"RIGHT");UI.fonts[b.stack]=nil
                    b.clock=text(b,0,0,size,"CENTER");UI.fonts[b.clock]=nil
                    b.clock:ClearAllPoints();b.clock:SetPoint("BOTTOM",0,0)
                    b:EnableMouse(true)
                    b:SetScript("OnEnter",function(self)
                        if not self.index or not UI.tips("classHUD") or not GameTooltip.SetUnitBuff then return end
                        if UnitBuff("player",self.index)~=self.name then return end
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                        GameTooltip:SetUnitBuff("player",self.index);GameTooltip:Show()
                    end)
                    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
                end
                b:ClearAllPoints();b:SetPoint("TOPLEFT",4+(i-1)*(size+c.gap),-head-h-3)
                b:SetSize(size,size);b.stack:SetWidth(size-1);b.clock:SetWidth(size)
                b:EnableMouse(not UI.saved and not UI.unlocked)
                panelFont(b.stack,c,math.min(12,size-2),true)
                panelFont(b.clock,c,math.min(11,size-2),true)
                b:Hide()
            end
            f.auraBase=head+h+4;f.auraHeight=size+3;f.auraExpanded=true
            h=h+size+3
        elseif f.auraCells then
            for _,b in ipairs(f.auraCells) do b:Hide() end
        end
    end
    f:SetSize(w,head+h+4);f.title:SetSize(w-10,head);show(f.title,c.labels)
    panelFont(f.title,c,c.fontSize,c.outline)
    local count=info and (class=="ROGUE" or class=="DRUID") and 5 or n
    f.slotsShown=count
    f.commandsReady=not info and not c.hidden and not c.ghost and f.count>0
        and not UI.saved and not UI.unlocked and not locked()
        and (f.key=="petCommands" and GetPetActionInfo~=nil or f.key=="formCommands" and GetShapeshiftFormInfo~=nil)
    local width=info and (w-8-(count-1)*c.gap)/count or c.size
    for i=1,math.max(#f.classCells,(not c.hidden and count or 0)) do
        local b=cell(f,i)
        local x=4+(i-1)%(info and count or cols)*(width+c.gap)
        local y=head+(info and 0 or math.floor((i-1)/cols)*(c.size+c.gap))
        b:ClearAllPoints();b:SetPoint("TOPLEFT",x,-y);b:SetSize(width,c.size)
        b.strip:SetWidth(width);b.time:SetSize(width,c.size);panelFont(b.time,c,math.min(c.fontSize,c.size-2),true)
        show(b,i<=count)
        if not info then
            hits(f,b,i,x,y,not c.hidden and i<=f.count)
            if i<=f.count and not (b.hit and (b.hit.driver or b.hit:IsShown())) then f.commandsReady=false end
        end
    end
end
local function setAura(b,name,icon,index,stacks,ends)
    b.index=index;b.name=name;b.ends=ends or 0
    if b.art~=icon then b.art=icon;b.icon:SetTexture(icon) end
    put(b.stack,stacks and stacks>1 and tostring(stacks) or "")
    b:Show()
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
    put(f.title,shared.mint..title.."|r  "..suffix)
    local accent=palette[c.accent-1] or palette[UI.classSpec[1]]
    local watches=not combo and class~="DEATHKNIGHT"
    local row=(c.auraMode or 1)>1 and f.auraCells
    if (watches or row) and now>=f.buffDue then
        f.buffDue=now+1
        f.classBuffs=f.classBuffs or {}
        for name in pairs(f.classBuffs) do f.classBuffs[name]=nil end
        local used=0
        if demo and row then
            for i,id in ipairs(UI.classAuras[class] or {}) do
                local name,_,icon=GetSpellInfo(id)
                if icon then
                    used=used+1;setAura(row[used],name,icon,nil,i==1 and 3 or 1,now+i*4)
                end
            end
        elseif not demo and UnitBuff then
            for i=1,40 do
                local name,_,icon,count,_,_,expires,_,_,_,id=UnitBuff("player",i)
                if not name then break end
                local watched=UI.watchNames[name] or UI.watched[id]
                if watched then f.classBuffs[name]=expires or 0 end
                if row and used<6 and (c.auraMode==3 or watched or f.auraNames[name] or f.auraNames[id]) then
                    local art=UI.auraArt(icon,id,name)
                    if art then used=used+1;setAura(row[used],name,art,i,count,expires) end
                end
            end
        end
        f.auraCount=used
        if row then
            for i=used+1,6 do row[i]:Hide() end
            local expanded=used>0 or UI.saved~=nil or UI.unlocked==true
            if expanded~=f.auraExpanded then
                f.auraExpanded=expanded
                f:SetHeight(f.auraBase+(expanded and f.auraHeight or 0))
            end
        end
    end
    if row then
        for i=1,f.auraCount or 0 do
            local b=row[i]
            put(b.clock,c.timers and b.ends>now and clockText(b.ends-now) or "")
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
            local id=shared.db.hud.watch[i] or 0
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
    put(f.title,shared.mint..title)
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
            local a=auto and palette[6] or palette[c.accent-1] or palette[shared.db.hud.accent]
            b.strip:SetTexture(a[3],a[4],a[5],1)
        end
        local left=start and duration and duration>1.5 and start+duration-now or 0
        put(b.time,c.timers and left>0 and clockText(left) or c.keys and not icon and tostring(i) or "")
    end
end
end
local function drawWidget(key,f,now)
    if key=="life" then UI.drawLife(f,now);return end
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
            for _,p in ipairs(shared.platePool) do p:Hide() end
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
        if f==shared.meter then return "meter" end
        if f==shared.stats then return "stats" end
        if f==EchoLedger_chat then return "chat" end
        if f==EchoLedgerInventory then return "inventory" end
        if f==EchoLedgerDungeons then return "dungeons" end
        if f.menuIndex then return "menu"..f.menuIndex end
        if f.slotOwner then return f.slotOwner.key..":"..f.dockIndex end
        return f.key
    end
    local function find(k)
        if k=="meter" then return shared.meter end
        if k=="stats" then return shared.stats end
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
        local h=shared.db.hud
        return not h.freePlacement and h.linkEdges and not h.dockOff[id(f)]
    end
    local function loops(child,parent)
        local seen={}
        while parent do
            if parent==child or seen[parent] then return true end
            seen[parent]=true
            local link=shared.db.hud.dockLinks[parent]
            if parent=="run" and shared.db.hud.run.dock then parent="map"
            else parent=link and link.to end
        end
    end
    -- Transient inventory windows may snap to a control, never own its position.
    function UI.isFollower(f,other)
        local k=id(f)
        local links=shared.db.hud.dockLinks
        local parent=id(other)
        if not k or not parent then return false end
        if (links[parent] or parent=="run") and loops(k,parent) then return true end
        local bar=other.slotOwner and id(other.slotOwner)
        return bar and links[bar] and loops(k,bar)
    end
    local function bagFollower(key)
        return key:match("^bar%d") or key:match("^menu%d")
    end
    function UI.setDock(f,link)
        local child=id(f)
        if not child then return end
        local h=shared.db.hud
        h.dockLinks[child]=nil
        if not link or not UI.dockAllowed(f) then return end
        local parent=id(link.frame)
        if not parent or parent=="inventory" and bagFollower(child) or loops(child,parent) then return end
        h.dockLinks[child]={to=parent,side=link.side,ratio=link.ratio,offset=link.offset}
    end
    function UI.dockDrop(f,c)
        if shared.db.hud.freePlacement then UI.setDock(f);return end
        local _,_,_,link=UI.snapFrame(f,c)
        UI.setDock(f,link)
    end
    -- Limit the whole group with one translation. A pin's Y coordinate
    -- starts at the bottom, and its own scale multiplies the bar scale.
    function UI.barDelta(f,x,y,dx,dy,sw,sh,drag)
        local c=f.cfg
        local w=f:GetWidth()*c.scale/(2*sw)
        local h=f:GetHeight()*c.scale/sh
        local xmin,xmax=w-x,1-w-x
        local ymin,ymax=-y,1-h-y
        for i,pin in pairs(c.pins) do
            if i<=c.count and (drag or not shared.db.hud.dockLinks[f.key..":"..i]) then
                local half=c.size*c.scale*(pin.scale or 1)/2
                local sx,sy=half/sw,half/sh
                xmin=math.max(xmin,sx-pin.x);xmax=math.min(xmax,1-sx-pin.x)
                ymin=math.max(ymin,pin.y+sy-1);ymax=math.min(ymax,pin.y-sy)
            end
        end
        return xmin<=xmax and clamp(dx,xmin,xmax) or 0,ymin<=ymax and clamp(dy,ymin,ymax) or 0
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
        if f.bar and next(c.pins) then
            dx,dy=UI.barDelta(f,c.x,c.y,dx,dy,sw,sh,false)
            x,y=c.x+dx,c.y+dy
        end
        if math.abs(dx)*sw<.1 and math.abs(dy)*sh<.1 then return end
        c.x=x;c.y=y
        if f.bar then
            local p=secure[f.key]
            for i,pin in pairs(c.pins) do
                if i<=c.count and not shared.db.hud.dockLinks[f.key..":"..i] then
                    pin.x=pin.x+dx;pin.y=pin.y-dy;anchorSlot(f.slots[i],c,i)
                    if p and p.committed and not UI.saved then anchorSlot(p.keys[i],c,i) end
                end
            end
        end
        if f==EchoLedgerInventory then
            shared.db.hud.inventory.x=x;shared.db.hud.inventory.y=y
        elseif f==EchoLedgerDungeons then
            shared.db.hud.dungeons.x=x;shared.db.hud.dungeons.y=y
        elseif c.rack or c.ghost and f.key and UI.widgets[f.key] then
            local saved=cfg(f.key)
            saved.x=x;saved.y=y
            if c.rack then saved.rackMoved=true;if c.callCells then saved.callCentered=true end end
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
        local h=shared.db.hud
        if h.freePlacement or not h.linkEdges or not next(h.dockLinks) or locked() or UI.moving then return end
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
    if shared.db.hud.freePlacement or c.snap==false or (IsAltKeyDown and IsAltKeyDown()) then return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local x,y=c.x*sw,c.y*sh
    w=w or f:GetWidth()*(c.scale or 1);h=h or f:GetHeight()*(c.scale or 1)
    local linkable=not f.classPart and UI.dockAllowed(f)
    if f.key=="run" and UI.mapState and shared.db.hud.edgeSnap>0 then
        local left,right,bottom=screenRect(UI.widgets.map)
        if left and x>=left-shared.db.hud.edgeSnap and x<=right+shared.db.hud.edgeSnap and math.abs(y-(sh-bottom))<=shared.db.hud.edgeSnap then
            local center=(left+right)/2
            c.x=center/sw;c.y=1-bottom/sh
            return center,sh-bottom,right-left
        end
    end
    local link,best
    local dx,dy=shared.db.hud.edgeSnap+.001,shared.db.hud.edgeSnap+.001
    local ax,ay
    local function nearX(v) if math.abs(x-v)<dx then ax=v;dx=math.abs(x-v) end end
    local function nearY(v) if math.abs(y-v)<dy then ay=v;dy=math.abs(y-v) end end
    local gap=linkable and shared.db.hud.barGap or 3
    if shared.db.hud.edgeSnap>0 then
        nearX(sw/2);nearX(w/2+gap);nearX(sw-w/2-gap)
        nearY((sh-h)/2);nearY(gap);nearY(sh-h-gap)
        local function align(other,spacing)
            if not other or other==f or other.slotOwner==f then return end
            local l,r,b,t=screenRect(other)
            if l and not f.classPart and UI.isFollower(f,other) then return end
            if not l then return end
            local top,bottom=sh-t,sh-b
            local menuPair=f.menuIndex and other.menuIndex and shared.db.hud.shortcuts.align
            if menuPair and linkable then spacing=shared.db.hud.shortcuts.gap*shared.db.hud.shortcuts.scale end
            local close=shared.db.hud.edgeSnap+spacing
            if x+w/2<l-close or x-w/2>r+close or y+h<top-close or y>bottom+close then return end
            if linkable and not other.slotOwner and other~=f.slotOwner and not (other.key=="run" and f.key=="map" and shared.db.hud.run.dock) then
                local function offer(side,d,overlap)
                    if d>shared.db.hud.edgeSnap or overlap<1 then return end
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
        if f.classPart then
            for _,other in pairs(UI.classParts) do if other.demo then align(other,gap) end end
        end
        align(shared.meter,gap);align(shared.stats,gap);align(EchoLedger_chat,gap);align(EchoLedgerBuffMover,gap)
        if not (f.bar or f.slotOwner or f.menuIndex) then align(EchoLedgerInventory,gap) end
        align(EchoLedgerDungeons,gap)
        for i=1,#UI.shortcuts do align(_G["EchoLedgerMenuTile"..i],gap) end
    end
    UI.snap(c)
    if shared.db.hud.grid and shared.db.hud.snap>0 and (UI.saved or UI.unlocked) then
        ax=ax or c.x*sw;ay=ay or c.y*sh
    end
    if ax then c.x=ax/sw end
    if ay then c.y=ay/sh end
    if link then
        local horizontal=link.side=="below" or link.side=="above"
        gap=link.gap
        if not horizontal and link.menuPair and math.abs(y+h-link.bottom)<=shared.db.hud.edgeSnap then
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
    -- Use the same on-screen rectangle for the preview and the saved anchor.
    local left=clamp(c.x*sw-w/2,0,math.max(0,sw-w))
    local top=clamp(c.y*sh,0,math.max(0,sh-h))
    if math.abs(left+w/2-c.x*sw)>.01 or math.abs(top-c.y*sh)>.01 then link=nil end
    c.x=(left+w/2)/sw;c.y=top/sh
    if f.bar and f.dragX and next(f.cfg.pins) then
        local dx,dy=UI.barDelta(f,f.dragX,f.dragY,c.x-f.dragX,c.y-f.dragY,sw,sh,true)
        local x,y=f.dragX+dx,f.dragY+dy
        if math.abs(x-c.x)*sw>.01 or math.abs(y-c.y)*sh>.01 then link=nil end
        c.x=x;c.y=y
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
        for i=1,5 do guide[i]=rect(guide,0,0,1,1,.35,1,.79,.95) end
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
    edge(5,w/2,-8,1,16)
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
        if not f.classPart then UI.setDock(f,link) end
        if f.key=="run" then f.cfg.dock=dockWidth~=nil end
        if f.cfg.rack then
            local c=cfg(f.key)
            c.rackMoved=true;c.x=f.cfg.x;c.y=f.cfg.y
            if f.cfg.callCells then c.callCentered=true end
        end
    end
    if f.bar and f.dragX then
        local c=f.cfg
        local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
        local dx,dy=0,0
        if not locked() then
            dx,dy=UI.barDelta(f,f.dragX,f.dragY,c.x-f.dragX,c.y-f.dragY,sw,sh,true)
            c.x=f.dragX+dx;c.y=f.dragY+dy
        end
        local panel=secure[f.key]
        for i,pin in pairs(c.pins) do
            if i<=c.count then
                if not locked() and (dx~=0 or dy~=0) then UI.setDock(f.slots[i]) end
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
            local pin=shared.db.hud.shortcuts.offsets[f.menuIndex]
            -- The drop already matched the visible guide. Repacking the row
            -- here would move its neighbours and round the chosen position.
            if pin then pin.free=true end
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
        caption(handle,shared.mint.."Buffs","Move buffs","Drag edges to resize. Icons wrap and shrink to fit.")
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
            local style=shared.db.hud.auraStyle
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
            shared.db.hud.auraStyle.position={right=p.x+box:GetWidth()/(2*UIParent:GetWidth()),top=p.y}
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
    local moved,buffs,harmful={},{},{}
    local function collect(prefix,count,list,anchor,combat,liveCount)
        local used,blocked=0,false
        for i=1,count do
            local b=prefix and _G[prefix..i] or nil
            if not prefix then b=ConsolidatedBuffs end
            if b and b.GetPoint and b.GetNumPoints then
                local parent=b.GetParent and b:GetParent()
                local grouped=b.consolidated or parent and (parent==ConsolidatedBuffsContainer or parent==ConsolidatedBuffs)
                -- A shown child can belong to a hidden enchant frame or a recycled
                -- aura slot. Never reserve a cell for either. Ignore flash alpha.
                local visible=anchor and not grouped and b:IsShown() and (not b.IsVisible or b:IsVisible())
                    and (not liveCount or i<=liveCount) and b:GetWidth()>0 and b:GetHeight()>0
                if combat and b.IsProtected and b:IsProtected() then
                    if visible then blocked=true end
                    if visible or moved[b] then UI.pending=true end
                elseif visible then
                    used=used+1;list[used]=b
                elseif moved[b] then
                    b:SetScale(moved[b].scale)
                    -- The native popover already owns consolidated anchors.
                    if not grouped then
                        b:ClearAllPoints()
                        for _,pt in ipairs(moved[b]) do b:SetPoint(unpack(pt)) end
                    end
                    moved[b]=nil
                end
            end
        end
        for i=#list,used+1,-1 do list[i]=nil end
        return blocked
    end
    local enchants,groupIcon={},{}
    -- Only use the variable-width path for matching buffs. Reuse coordinates between passes.
    local plan,order,weights,baseSizes={},{},{},{}
    local function prepareBuffs(opts)
        if not opts.enabled or not UnitBuff or #opts.rules==0 then return end
        local unit=UnitHasVehicleUI and UnitHasVehicleUI("player") and "vehicle" or "player"
        local any
        for i,b in ipairs(buffs) do
            local index=b.GetID and b:GetID() or 0
            local name,_,_,_,_,_,_,_,_,_,id=UnitBuff(unit,index>0 and index or i)
            local rule,n=UI.priorityMatch(opts,name,id)
            order[b]=i;weights[b]=n or 99;baseSizes[b]=rule and UI.prioritySize(rule)
            if rule then any=true end
        end
        if any then
            table.sort(buffs,function(a,b)
                if weights[a]==weights[b] then return order[a]<order[b] end
                return weights[a]<weights[b]
            end)
        end
        return any
    end
    local function pack(a,width,height,scale)
        local gap=math.floor(a.gap*scale+.5)
        local base=math.max(1,math.floor(a.iconSize*scale+.5))
        local y=0
        local function put(b,x,top,size)
            local p=plan[b] or {};plan[b]=p;p.x=x;p.y=top;p.size=size
        end
        if groupIcon[1] then put(groupIcon[1],0,0,base) end
        local function line(list,flow,reserve)
            local occupied=reserve and base+gap or 0
            local row=reserve and base or 0
            for _,b in ipairs(list) do
                local d=list==buffs and baseSizes[b] and math.max(1,math.floor(baseSizes[b]*scale+.5)) or base
                if occupied+d>width then y=y+row+gap;occupied=0;reserve=false;row=0 end
                if d>width or y+d>height then return false end
                local x=flow==1 and (-width+occupied+d-(reserve and base+gap or 0)) or -occupied
                put(b,x,y,d);occupied=occupied+d+gap;row=math.max(row,d)
            end
            if row>0 then y=y+row+gap end
            return true
        end
        return base<=width and line(buffs,a.buffFlow,groupIcon[1]) and line(harmful,a.debuffFlow) and y-gap<=height
    end
    function UI.flowAuras()
        local a=shared.db.hud.auraStyle
        local custom=replacing("Buffs") and BuffFrame and BuffFrame.GetWidth
        local anchor=custom and (origin() or BuffFrame)
        local combat=locked()
        -- Only move the group toggle when it is independent of our anchor.
        local groupLocked=collect(nil,1,groupIcon,anchor and anchor==DragonUI_Buff and anchor,combat)
        local weaponCount=BuffFrame and BuffFrame.numEnchants
        if anchor and GetWeaponEnchantInfo then
            local main,_,_,off=GetWeaponEnchantInfo()
            weaponCount=(main and 1 or 0)+(off and 1 or 0)
        end
        local weaponLocked=collect("TempEnchant",3,enchants,anchor,combat,weaponCount)
        local buffLocked=collect("BuffButton",40,buffs,anchor,combat,BUFF_ACTUAL_DISPLAY)
        local debuffLocked=collect("DebuffButton",40,harmful,anchor,combat,DEBUFF_ACTUAL_DISPLAY)
        -- Never collapse a row over an icon we cannot move during lockdown.
        if groupLocked or weaponLocked or buffLocked or debuffLocked then return end
        -- DragonUI pins ConsolidatedBuffs to the top right regardless of
        -- SetPoint. Reserve that exact cell instead of inserting a ghost slot.
        local variable=prepareBuffs(shared.db.hud.buffPriority)
        local pinned=#groupIcon
        for i=#enchants,1,-1 do table.insert(buffs,1,enchants[i]) end
        if #buffs+#harmful+pinned==0 then return end
        local width,height=a.width*a.scale,a.height*a.scale
        if mover and mover.sizing then width=mover:GetWidth();height=mover:GetHeight() end
        local gap=a.gap
        local size,cols,rows
        if variable then
            if not pack(a,width,height,a.scale) then
                local lo,hi=0,a.scale
                for pass=1,7 do
                    local mid=(lo+hi)*.5
                    if pack(a,width,height,mid) then lo=mid else hi=mid end
                end
                if not pack(a,width,height,lo) then return end
            end
            size,cols,rows=1,1,1
        end
        for side=variable and 0 or math.floor(a.iconSize*a.scale+.5),1,-1 do
            gap=math.min(math.floor(a.gap*a.scale+.5),math.floor(side/3))
            cols=math.floor((width+gap)/(side+gap))
            if cols>0 then
                rows=math.ceil((#buffs+pinned)/cols)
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
                local p=variable and plan[b]
                local factor=(p and p.size or size)/math.max(b:GetWidth(),b:GetHeight())
                if math.abs(scale-factor)>.0001 then b:SetScale(b:GetScale()*factor/scale) end
                local cell=i-1
                if list==buffs and pinned>0 and (flow~=1 or cell>=cols-1) then cell=cell+1 end
                local col=cell%cols
                local x=(flow==1 and -width+size+col*(size+gap) or -col*(size+gap))/factor
                local y=-(offset+math.floor(cell/cols))*(size+gap)/factor
                if p then x=p.x/factor;y=-p.y/factor end
                local pt,parent,rel,dx,dy=b:GetPoint(1)
                if b:GetNumPoints()~=1 or pt~="TOPRIGHT" or parent~=anchor or rel~="TOPRIGHT"
                    or math.abs((dx or 0)-x)>.05 or math.abs((dy or 0)-y)>.05 then
                    b:ClearAllPoints();b:SetPoint("TOPRIGHT",anchor,"TOPRIGHT",x,y)
                end
            end
        end
        if pinned>0 then arrange(groupIcon,2,0) end
        arrange(buffs,a.buffFlow,0);arrange(harmful,a.debuffFlow,rows)
    end
    -- DragonUI rewrites the grid after Blizzard, including a delayed debuff
    -- pass. Its final preview callback runs after both sets of anchors.
    local function invalidate() UI.aurasDirty=true end
    function UI.watchAuraVisibility(f)
        if f.HookScript then
            f:HookScript("OnHide",invalidate)
            f:HookScript("OnShow",invalidate)
        end
    end
    local function afterLayout()
        if shared.db and shared.db.hud and replacing("Buffs") then
            -- A burst of aura changes can run DragonUI's final hook once per icon.
            -- In combat lay out only the final set, before the next render.
            if locked() then UI.aurasDirty=true;return end
            UI.aurasDirty=nil
            UI.flowAuras()
        end
    end
    function UI.bindAuraLayout()
        if not UI.auraTipHook and GameTooltip and GameTooltip.HookScript and GameTooltip.GetOwner then
            GameTooltip:HookScript("OnShow",function(tip)
                if UI.tips("buffs") then return end
                local owner=tip:GetOwner()
                if owner and moved[owner] then tip:Hide() end
            end)
            UI.auraTipHook=true
        end
        if not hooksecurefunc then return end
        local module=DragonUI and DragonUI.BuffFrameModule
        if not UI.auraModuleHook and module and type(module.UpdateLayoutPreview)=="function" then
            UI.auraModuleHook=pcall(hooksecurefunc,module,"UpdateLayoutPreview",afterLayout)
        end
        if not UI.auraNativeHook and type(BuffFrame_UpdateAllBuffAnchors)=="function" then
            UI.auraNativeHook=pcall(hooksecurefunc,"BuffFrame_UpdateAllBuffAnchors",invalidate)
        end
    end
    function UI.buffLayout()
        local editing=UI.saved or UI.unlocked
        if locked() then
            if mover then mover:Hide() end
            UI.pending=true;return
        end
        if mover and (UI.moving==mover or mover.sizing) then return end
        local a=origin()
        local enabled=shared.db.hud.replace or not shared.db.hud.original.Buffs
        local p=enabled and shared.db.hud.auraStyle.position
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
            width,height=shared.db.hud.auraStyle.width*shared.db.hud.auraStyle.scale,shared.db.hud.auraStyle.height*shared.db.hud.auraStyle.scale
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

shared.drawWidget=drawWidget
shared.report=report
shared.updateWidgets=updateWidgets
end)
