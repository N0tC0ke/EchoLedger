EchoLedgerModule("ActionBars", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local place=shared.place
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local barSlots=shared.barSlots
local barKeys=shared.barKeys
local slot=shared.slot
local clockText=shared.clockText
local stripBuild=shared.stripBuild
local stripLayout=shared.stripLayout
local bindTotem=shared.bindTotem

-- Interpolate only the icon texture between gameplay updates. Countdown
-- text and hotkeys remain legible, and range/resource colors are preserved.
do
    local fading,glowing={},{}
    local function brightness(left,span)
        if left<=0 then return 1 end
        local c=shared.db.hud.cooldownFx
        local p=left>=span and 0 or 1-left/span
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
        local c=shared.db.hud.cooldownFx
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
            if source and now-b.wasCooling<.5 and shared.db.hud.cooldownFx.glow then glowing[b]=now end
            b.wasCooling=nil
        end
        b.tintR,b.tintG,b.tintB=r or 1,g or 1,blue or 1
        b.fadeSpan=duration and duration>0 and duration or 1
        if b.icon then b.icon:SetAlpha(1) end
        paintIcon(b,left)
        if glowing[b] then glow(b,now) end
    end
    local nextFade=0
    function UI.fadeIcons()
        if not next(fading) and not next(glowing) then return end
        local now=GetTime()
        -- Animate shading independently of the frame rate. Gameplay events
        -- and readiness still update immediately through cooldownIcon.
        if now<nextFade and nextFade-now<.025 then return end
        nextFade=now+.025
        local curve=shared.db.hud.cooldownFx.curve
        for b,finish in pairs(fading) do
            -- Instant and unshaded modes have no intermediate frames.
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
        if f.index<=4 and GetTotemInfo then
            for i=1,4 do
                local up,n,s,t,art=GetTotemInfo(i)
                if up and t and t>0 and (n==name or (icon and art==icon)) then
                    left=math.max(0,s+t-now);span=t;break
                end
            end
        end
    end
    local pulse=c.motion and left>0 and left<=shared.db.hud.warning
    UI.cooldownIcon(b,now,cd,duration,nil,nil,nil,c.motion and c.spell or nil)
    if not known and not demo then b.icon:SetAlpha(.32) end
    b.time:SetText(c.timer and cd>0 and "|cffffac57"..clockText(cd) or "")
    b.note:SetText("")
    local element=({"Fire","Earth","Water","Air","Call","Recall"})[f.index]
    local w=UI.totemWidth(c)
    if c.look~=1 then
        local label=c.spell==0 and element or (name or element):gsub(" Totem$","")
        if c.callCells then label=label:gsub("^Call of the ","") end
        local short=c.look==2 and c.timer and cd>0
        f.spellName:SetWidth(math.max(10,c.nameWidth-(short and 34 or 6)))
        f.spellName:SetText((known and (left>0 and shared.mint or "|cffe4f2ff") or muted)..label)
    elseif not demo and not known then b.time:SetText(c.rack and element or "–") end
    show(f.life,left>0);show(f.wait,cd>0);show(f.glow,pulse)
    if left>0 then f.life:SetWidth(math.max(1,w*clamp(left/span,0,1))) end
    if cd>0 then f.wait:SetWidth(math.max(1,w*clamp(cd/duration,0,1))) end
    if pulse then f.glow:SetAlpha(.22+.18*math.cos(now*shared.db.hud.pulseSpeed)) end
    local label=c.bind:gsub("SHIFT%-","S-"):gsub("CTRL%-","C-"):gsub("ALT%-","A-")
    local keys=c.keyText and not UI.minimal(c) and c.size>=28 and c.look~=2
    f.hotkey:SetText(keys and gold..label or "")
    f.tag:SetText(not c.callCells and UI.saved and c.look==1 and c.size>=32 and label=="" and ("#"..f.index) or "")
    if c.callCells then
        local cell=c.callCells[f.cellIndex or 1]
        if c.look==1 then b.note:SetText((f.cellIndex and "|cffffffff" or gold)..cell.page) end
        if not f.cellIndex then
            for i=2,#c.callCells do totemUpdate(f.extraCalls[i],now,demo) end
        end
    end
end
function UI.totemArt(f)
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

local function totemBuild(i)
    local key="totem"..i
    stripBuild(key,1)
    local f=UI.widgets[key];f.index=i
    UI.totemArt(f)
end
function UI.layoutTotemCells(f,c)
    local w=UI.totemWidth(c)
    local cells=c.callCells
    f:SetWidth((w+6)*(cells and #cells or 1))
    if f.extraCalls then
        for _,old in pairs(f.extraCalls) do old.slots[1]:Hide() end
    end
    for i=1,cells and #cells or 1 do
        local cell=cells and cells[i]
        local art=f
        if i>1 then
            f.extraCalls=f.extraCalls or {}
            art=f.extraCalls[i]
            if not art then
                art={index=5,cellIndex=i,slots={slot(f,i)}}
                f.extraCalls[i]=art
                UI.totemArt(art)
            end
            art.cfg=setmetatable({spell=cell.id,bind=""},{__index=c})
        end
        local b=art.slots[1]
        b:ClearAllPoints();b:SetPoint("TOPLEFT",cell and cell.x or 3,-3)
        b:SetSize(w,c.size);b:Show()
        b.icon:ClearAllPoints();b.icon:SetPoint("TOPLEFT");b.icon:SetSize(c.look==2 and w or c.size,c.size)
        art.spellName:ClearAllPoints();art.spellName:SetPoint("LEFT",b,"LEFT",(c.look==3 and c.size or 0)+3,0)
        show(art.spellName,c.look~=1)
        b.time:ClearAllPoints()
        if c.look==2 then b.time:SetWidth(31);b.time:SetPoint("RIGHT",-1,0)
        else b.time:SetWidth(c.size);b.time:SetPoint("LEFT",b,"LEFT",0,0) end
        if cell and i==1 then
            if not b.editMark then
                b.editMark=rect(b,0,0,1,2,.28,.96,.78);b.editMark:SetDrawLayer("OVERLAY")
            end
            b.editMark:SetWidth(w);b.editMark:Show()
        elseif b.editMark then b.editMark:Hide() end
    end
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
function UI.nativeActionKey(c,i,id)
    local action
    if c.external then action="CLICK DragonUI_ExtraBarButton"..i..":LeftButton"
    elseif c.paged then action="ACTIONBUTTON"..i
    else
        for n=1,5 do
            local first=barSlots[n]
            if id>=first and id<first+12 then action=barKeys[n]..(id-first+1);break end
        end
    end
    return action
end
function UI.shortKey(key)
    return key and (key:gsub("SHIFT%-","S"):gsub("CTRL%-","C"):gsub("ALT%-","A"):gsub("NUMPAD","N"):gsub("BUTTON","M")) or ""
end
local function keyText(c,i,id)
    local key=c.bindings[i]
    if not key and GetBindingKey then
        local action=UI.nativeActionKey(c,i,id)
        key=action and GetBindingKey(action)
        if key and UI.claimedKeys and UI.claimedKeys[key] then key=nil end
    end
    return UI.shortKey(key)
end
-- Script text is passed to the native secure macro action only on activation.
-- No Lua evaluation, macro execution or native slot edits during configuration.
function UI.scriptArt(def)
    local label=def.icon
    if not label or label=="" then
        label=def.body:match("#showtooltip[ \t]+([^\r\n]+)") or def.body:match("/cast[ \t]+([^\r\n]+)")
            or def.body:match("/use[ \t]+([^\r\n]+)")
    end
    if label and label~="" then
        label=label:gsub("^%b[]%s*",""):gsub("^!",""):match("^[^;]+")
        if label then
            if label:match("^[%w]+_[%w_]+$") then return "Interface\\Icons\\"..label end
            local spell=tonumber(label) or label
            local name,_,art=GetSpellInfo(spell)
            if name and art then return art,name end
            if GetItemIcon then
                local item=GetItemIcon(spell)
                if item then return item end
            end
        end
    end
    return "Interface\\Icons\\INV_Misc_Note_01"
end
local function editAction(b,drop)
    local c=b.config
    if locked() or UI.unlocked or UI.saved or not c or not c.editSlots or c.external or c.scripts and c.scripts[b.index] then return end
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
        UI.layoutTotemCells(f,c)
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
        panel.keys={};secure[key]=panel;UI.hudRoots[panel]=key.." controls"
        for i=1,(solo==5 and 3 or solo and 1 or 12) do
            local buttonName=solo and "EchoLedgerTotemKey"..solo or "EchoLedgerAction_"..key.."_"..i
            if solo and i>1 then buttonName=buttonName.."Extra"..i end
            local b=CreateFrame("Button",buttonName,panel,"SecureActionButtonTemplate")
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
                if not UI.tips(key) then return end
                if solo then
                    GameTooltip:SetOwner(self,"ANCHOR_TOP")
                    UI.spellTip(self.id,self.id and GetSpellInfo(self.id) or "Totem")
                    if i==1 and panel.cfg.bind~="" then GameTooltip:AddLine(panel.cfg.bind,1,.8,.36) end
                    if panel.cfg.callCells then
                        GameTooltip:AddLine("Click to cast. Click the mana strip above the row to change this set.",.52,.88,1,true)
                    end
                    if panel.cfg.suggested then GameTooltip:AddLine("Direct cast only. Use the arrow to assign to your Call set.",1,.78,.34,true) end
                    GameTooltip:AddLine("Orange: cooldown   Green: active",.7,.85,1);GameTooltip:Show()
                elseif self.config.scripts and self.config.scripts[self.index] then
                    local def=self.config.scripts[self.index]
                    GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(def.label)
                    GameTooltip:AddLine("Custom macro   •   Bar "..f.bar.." / "..self.index,.55,.8,1)
                    GameTooltip:Show()
                elseif self.config.external then
                    local source=sourceButton(self.config,self.index)
                    local hint=source and source.GetScript and source:GetScript("OnEnter")
                    if hint then self.helpSource=source;hint(source) end
                else
                    local slot=slotID(self.config,self.index)
                    if HasAction(slot) then GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetAction(slot);GameTooltip:Show() end
                end
            end
            b:SetScript("OnEnter",function(self) UI.hover(self,true);drawHelp(self) end)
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
                    local cell=c.callCells and c.callCells[i]
                    b.id=cell and cell.id or i==1 and c.spell or nil
                    b:SetAttribute("spell",b.id and GetSpellInfo(b.id) or nil)
                    if i==1 then bindTotem(panel,c,b) end
                else
                    b.config=c;b.id=slotID(c,i)
                    local src=sourceButton(c,i)
                    local def=c.scripts and c.scripts[i]
                    b:SetAttribute("type",def and "macro" or src and "click" or "action")
                    b:SetAttribute("macrotext",def and def.body or nil)
                    b:SetAttribute("clickbutton",not def and src or nil)
                    b:SetAttribute("action",not def and b.id or nil)
                    if def and i<=c.count and GetBindingKey and GetBindingAction and SetOverrideBindingClick then
                        local action=UI.nativeActionKey(c,i,b.id)
                        if action then
                            for _,k in ipairs({GetBindingKey(action)}) do
                                if not UI.claimedKeys[k] and GetBindingAction(k,true)==action then
                                    SetOverrideBindingClick(panel,false,k,"EchoLedgerAction_"..key.."_"..i,"LeftButton")
                                    panel.bound=true
                                end
                            end
                        end
                    end
                    local shortcut=c.bindings[i]
                    if shortcut and i<=c.count and (not c.external or src) and GetBindingAction and SetOverrideBindingClick then
                        local conflict=GetBindingAction(shortcut,true)
                        local source=c.swapSource and c.swapSource[i]
                        local swapped=source and source.key==shortcut and conflict and source.action==conflict
                            and (conflict:match("^ACTIONBUTTON%d+$") or conflict:match("^MULTIACTIONBAR[1-4]BUTTON%d+$")
                                or conflict:match("^CLICK DragonUI_ExtraBarButton%d+:LeftButton$"))
                        if not conflict or conflict=="" or swapped then
                            SetOverrideBindingClick(panel,false,shortcut,"EchoLedgerAction_"..key.."_"..i,"LeftButton")
                            panel.bound=true
                        else say(shortcut.." is occupied. Skipped "..key.." button "..i..".") end
                    end
                end
                b:SetSize(solo and UI.totemWidth(c) or c.size,c.size)
                if solo then b:ClearAllPoints();b:SetPoint("TOPLEFT",c.callCells and c.callCells[i] and c.callCells[i].x or 3,-3)
                else anchorSlot(b,c,i) end
                show(b,i<=(c.callCells and #c.callCells or c.count) and (not c.external or sourceButton(c,i)))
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
    local accent=palette[c.accent-1] or palette[shared.db.hud.accent]
    -- Art and charges are event-driven. Recheck silent macro changes periodically.
    local refreshArt=f.artVersion~=UI.artVersion or not f.artDue or now>=f.artDue
    if refreshArt then f.artVersion=UI.artVersion;f.artDue=now+1 end
    local refreshCount=refreshArt or f.countVersion~=UI.countVersion
    f.countVersion=UI.countVersion
    for i=1,c.count do
        local b,id=f.slots[i],slotID(c,i)
        local icon,start,duration,count,enabled
        local def=c.scripts and c.scripts[i]
        if def then
            if refreshArt or def~=b.customDef then b.customIcon,b.customSpell=UI.scriptArt(def) end
            icon=b.customIcon
            if b.customSpell and GetSpellCooldown then start,duration,enabled=GetSpellCooldown(b.customSpell) end
        elseif c.external then
            local src=sourceButton(c,i)
            if src and src.icon and src.icon:IsShown() then
                icon=src.icon:GetTexture()
                if src.cooldown and src.cooldown.GetCooldownTimes then
                    local a,d=src.cooldown:GetCooldownTimes()
                    if a and d then start,duration=a/1000,d/1000 end
                end
            end
        else
            local read=refreshArt or b.slotNumber~=id or b.customDef~=nil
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
        local changed=b.slotNumber~=id or b.artwork~=icon or b.customDef~=def
        if changed then
            b.slotNumber=id;b.artwork=icon;b.customDef=def
            b.sourceKey=icon and (id..":"..icon)
            if icon then b.icon:SetTexture(icon) else b.icon:SetTexture(.09,.125,.17,.60) end
            show(b.shine,icon and not minimal)
            b.note:SetText(def and gold..def.label or c.numbers and not minimal and ("|cffffde93"..(c.external and i or id)) or "")
        end
        if changed or visible~=b.wasVisible then show(b,visible);b.wasVisible=visible end
        local selected=icon and not def and not c.external and IsCurrentAction and IsCurrentAction(id)
        if changed or b.selectedAction~=selected then
            b.selectedAction=selected
            if selected then b.basePlate:SetTexture(1,.79,.31,1)
            elseif icon then b.basePlate:SetTexture(accent[3]*.40,accent[4]*.40,accent[5]*.40,.92)
            else b.basePlate:SetTexture(.022,.035,.057,.92) end
        end
        local left=enabled~=0 and start and duration and duration>1.5 and start+duration-now or 0
        local r,g,blue=1,1,1
        if icon and not def and c.usable and not c.external and IsUsableAction then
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

shared.totemUpdate=totemUpdate
shared.totemBuild=totemBuild
shared.secure=secure
shared.sourceButton=sourceButton
shared.slotID=slotID
shared.anchorSlot=anchorSlot
shared.slotDrag=slotDrag
shared.actionLayout=actionLayout
shared.actionUpdate=actionUpdate
end)
