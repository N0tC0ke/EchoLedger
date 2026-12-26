EchoLedgerModule("ClassHUD", function(UI,shared)
local gold=shared.gold
local number=shared.number
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local place=shared.place
local resources=shared.resources
local generic=shared.generic
local setLabel=shared.setLabel
local optional=shared.optional
local copy=shared.copy
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local frame=shared.frame
local clockText=shared.clockText
local report=shared.report
local valid=shared.valid

-- Class-specific HUD elements and their client spell IDs.
do
local samples={
    {"WARRIOR","Warrior",1,65,"Stances",{2457,71,2458}},
    {"PALADIN","Paladin",0,2930,"Auras",{465,7294,19746,19876,19888,19891,32223}},
    {"HUNTER","Hunter",0,2440,"Pet   89% HP   62 focus",{883,982,136,2641,6197,34026}},
    {"ROGUE","Rogue",3,74,"Stealth and utility",{1784,1856,2983,5277,31224,1766}},
    {"PRIEST","Priest",0,3650,"Forms and wards",{15473,6346,17,33076,47585}},
    {"DEATHKNIGHT","Death Knight",6,68,"Presences and ghoul",{48266,48263,48265,46584,48743,42650}},
    {"SHAMAN","Shaman",0,2810,"Totems / Calls / Recall",{3599,8075,5394,8512,66842,66843,66844,36936}},
    {"MAGE","Mage",0,3420,"Water elemental",{31687,11958,12472}},
    {"WARLOCK","Warlock",0,3240,"Demon   82% HP   690 mana",{688,697,712,691,30146,755,18708}},
    {"DRUID","Druid",3,81,"Forms",{5487,1066,768,783,24858,33891,33943}}
}
UI.classChoices={"All classes"}
for _,spec in ipairs(samples) do UI.classChoices[#UI.classChoices+1]=spec[2] end
-- Class layouts are shared. Secure actions are resolved per character.
local pets={HUNTER=true,WARLOCK=true,MAGE=true,DEATHKNIGHT=true}
local names={power="Power",resource="Timers",buffs="Buffs",skills="Abilities",pet="Pet"}
local titles={WARRIOR="Stances",PALADIN="Auras",HUNTER="Pet skills",ROGUE="Stealth / utility",
    PRIEST="Wards",DEATHKNIGHT="Presences",SHAMAN="Totems / Calls",MAGE="Elemental",
    WARLOCK="Demons",DRUID="Forms"}
local parts={"power","resource","buffs","skills","pet"}
UI.classParts={}
local function defaultPart(f)
    local n,k=f.ordinal,f.part
    local left=n<=5
    local x=left and .147 or .853
    local y=.025+((n-1)%5)*.195
    local bar=k=="power" or k=="pet"
    local wide=k=="skills" or bar and not pets[f.spec[1]]
    if not wide then x=x+((k=="pet" or k=="buffs") and .069 or -.069) end
    local z=math.min(1,UIParent:GetWidth()/1390,UIParent:GetHeight()/940)
    return {x=x,y=y+(bar and 0 or k=="skills" and .113 or .060),
        scale=z,width=wide and 350 or 168,height=bar and 31 or 24,columns=f.count,
        gap=2,opacity=96,accent=UI.classDefaults[f.spec[1]][1],fontSize=11,
        labels=true,timers=true,enabled=false}
end
function UI.touchPart(f)
    if not UI.saved then return end
    f.changed=true
    UI.classDraft=UI.classDraft or copy(EchoLedgerClassLayouts or {})
    if not UI.classDraft[f.key] then
        f.cfg=copy(f.cfg);f.cfg.enabled=true
        UI.classDraft[f.key]=f.cfg
    end
    f.cfg=UI.classDraft[f.key]
    return f.cfg
end
local arrange,paint
local runeLetters={"B","U","F","D"}
function UI.endPartResize()
    local f=UI.resizingPart
    if not f then return end
    f.grip:SetScript("OnUpdate",nil)
    UI.resizingPart=nil
end
-- Resolve learned ranks only when actions change. The visible icons and
-- secure click targets use the same snapshot until combat ends.
local book
local function learned(id,name)
    if not name or not id then return false end
    if IsSpellKnown and IsSpellKnown(id) then return true end
    if not book then
        book={}
        if GetNumSpellTabs and GetSpellTabInfo and GetSpellName then
            for tab=1,GetNumSpellTabs() do
                local _,_,offset,count=GetSpellTabInfo(tab)
                for slot=offset+1,offset+count do
                    local spell=GetSpellName(slot,BOOKTYPE_SPELL or "spell")
                    if spell and not (IsPassiveSpell and IsPassiveSpell(slot,BOOKTYPE_SPELL or "spell")) then
                        book[spell]=true
                    end
                end
            end
        end
    end
    return book[name]==true
end
local function clearKey(b)
    if b.hit and b.hit.bound then
        ClearOverrideBindings(b.hit);b.hit.bound=nil
        b.keyText:Hide()
    end
end
function UI.clearClassKeys()
    if locked() then return end
    for _,f in pairs(UI.classParts) do
        if f.controlsBound then
            for _,b in ipairs(f.cells) do clearKey(b) end
            for _,b in ipairs(f.commands or {}) do clearKey(b) end
        end
    end
end
local function disarm(b)
    clearKey(b)
    local hit=b.hit
    if not hit then return end
    if hit.petDriver then UnregisterStateDriver(hit,"visibility");hit.petDriver=nil end
    hit:Hide()
    hit:SetAttribute("type1",nil);hit:SetAttribute("type2",nil)
    hit:SetAttribute("*type1",nil);hit:SetAttribute("*type2",nil)
    hit:SetAttribute("*spell1",nil)
    hit:SetAttribute("spell1",nil);hit:SetAttribute("clickbutton",nil)
    hit:SetAttribute("action",nil)
end
local function arm(f,b,kind,target,slot)
    local hit=b.hit
    if not hit then
        b.actionName="EchoLedgerClassKey_"..f.key.."_"..b.keyIndex
        hit=CreateFrame("Button",b.actionName,UIParent,"SecureActionButtonTemplate");b.hit=hit
        UI.hudRoots[hit]=b.actionName
        hit:SetFrameStrata("MEDIUM");hit:RegisterForClicks("LeftButtonUp","RightButtonUp")
        UI.highlight(hit)
        hit:SetScript("OnEnter",function(self)
            UI.hover(self,true)
            if not UI.tips("classHUD") then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if b.command and GameTooltip.SetPetAction then GameTooltip:SetPetAction(b.command)
            elseif b.form and GameTooltip.SetShapeshift then GameTooltip:SetShapeshift(b.form)
            elseif b.castID then UI.spellTip(b.castID,b.castName)
            else GameTooltip:SetText("Empty totem slot") end
            if hit.bound then GameTooltip:AddLine(hit.bound,1,.83,.3) end
            if b.picker then GameTooltip:AddLine("Right-click to choose a totem or Call set.",.5,.9,1,true) end
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave",UI.leaveButton)
        hit:SetScript("PostClick",function(_,mouse)
            if mouse=="RightButton" and b.picker and not UI.saved and not UI.unlocked then
                UI.classPicker(b)
            end
        end)
    end
    if kind=="spell" then
        hit:SetAttribute("spell1",target);hit:SetAttribute("*spell1",target)
    elseif kind=="click" then
        hit:SetAttribute("clickbutton",target)
        if b.command then hit:SetAttribute("type2","click") end
    elseif kind=="pet" then
        hit:SetAttribute("action",slot)
    end
    hit:SetAttribute("type1",kind);hit:SetAttribute("*type1",kind)
    if kind=="click" and b.command then hit:SetAttribute("*type2",kind) end
    -- Separate roots avoid protecting the visual layer during combat.
    local scale=f:GetScale()
    local x=f.GetLeft and f:GetLeft() or f.cfg.x*UIParent:GetWidth()/scale-f:GetWidth()/2
    local y=f.GetTop and f:GetTop() or (1-f.cfg.y)*UIParent:GetHeight()/scale
    hit:ClearAllPoints();hit:SetScale(scale);hit:SetSize(b:GetWidth(),b:GetHeight())
    hit:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x+b.dx,y-b.dy)
    hit:SetFrameLevel(f:GetFrameLevel()+6)
    if b.command then
        RegisterStateDriver(hit,"visibility","[pet] show; hide");hit.petDriver=true
    else hit:Show() end
    local keys=shared.db.hud.classKeys and shared.db.hud.classKeys[f.key]
    local key=keys and keys[b.keyIndex]
    if kind and key and SetOverrideBindingClick and ClearOverrideBindings and GetBindingAction
        and (GetBindingAction(key) or "")=="" and (GetBindingAction(key,true) or "")=="" then
        SetOverrideBindingClick(hit,false,key,b.actionName,"LeftButton")
        hit.bound=key
        if not b.keyText then
            b.keyText=text(b,1,0,1,"LEFT");UI.fonts[b.keyText]=nil
        end
        b.keyText:SetSize(b:GetWidth()-1,11)
        UI.plateFont(b.keyText,f.cfg,10,true)
        b.keyText:SetText(gold..UI.shortKey(key));b.keyText:Show()
    end
end
local function resolve(f,b,i)
    local id=f.ids[i]
    local class=f.spec[1]
    local skills=f.part=="skills"
    b.form=nil;b.picker=nil;b.castArt=nil;b.castID=nil;b.castName=nil;b.ready=false
    local available=false
    if skills and class=="SHAMAN" then
        id,available,b.picker=UI.classTotem(i,id)
    elseif f.forms and GetNumShapeshiftForms and GetShapeshiftFormInfo then
        local n=GetNumShapeshiftForms() or 0
        if n>0 then
            if i>n then return end
            local art,name=GetShapeshiftFormInfo(i)
            if not name then return end
            local native=_G["ShapeshiftButton"..i]
            b.form=i;b.castName=name;b.castArt=UI.auraArt(art,nil,name)
            if native and native.Click then
                b.ready=true;arm(f,b,"click",native);return
            end
            b.ready=true;arm(f,b,"spell",name);return
        end
    end
    local name,rank,icon
    if id and id>0 then name,rank,icon=GetSpellInfo(id) end
    b.castID=name and id or nil;b.castName=name;b.castArt=icon or id==0 and "Interface\\Buttons\\UI-GroupLoot-Pass-Up" or b.art
    b.ready=name and (available or learned(id,name)) or false
    if b.ready or b.picker then arm(f,b,b.ready and "spell" or nil,name) end
end
local function refreshControls(paintImmediately)
    if locked() then UI.pending=true;return end
    UI.partsDirty=nil
    for _,f in pairs(UI.classParts) do
        if f.controlsBound then
            for _,b in ipairs(f.cells) do disarm(b) end
            for _,b in ipairs(f.commands or {}) do disarm(b) end
            f.controlsBound=nil
        end
    end
    if UI.saved or UI.unlocked then return end
    for _,f in ipairs(UI.liveParts) do
        if f.spec[1]==UI.class and not f.demo and f.cfg.enabled and
            (f.part=="skills" or f.part=="resource" and not f.combo and not f.runes) then
            f.controlsBound=true
            if f.forms then arrange(f,f.cfg,false) end
            for i=1,f.count do resolve(f,f.cells[i],i) end
            if f.commands and RegisterStateDriver and UnregisterStateDriver and GetPetActionInfo then
                for i,b in ipairs(f.commands) do
                    local native=_G["PetActionButton"..i]
                    arm(f,b,native and native.Click and "click" or "pet",native,i)
                end
            end
            if paintImmediately then paint(f,GetTime()) end
        end
    end
    UI.boundPage=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage
end
function UI.classActionsChanged(spells)
    if spells then book=nil end
    if UI.liveParts and UI.liveParts[1] then UI.partsDirty=true end
end
-- Keep the hot path free of repeated visibility writes, including empty slots.
local function visibleIf(region,enabled)
    if enabled then
        if not region:IsShown() then region:Show() end
    elseif region:IsShown() then region:Hide() end
end
local function drawCommands(f,now)
    local visible=f.demo or (GetPetActionInfo and UnitExists("pet"))
    for i,b in ipairs(f.commands) do
        local name,icon,token,on,auto,start,span
        if f.demo then
            icon=select(3,GetSpellInfo(f.ids[(i-1)%#f.ids+1]))
            on=i==1;auto=i==4
        elseif visible then
            local rank,allowed
            name,rank,icon,token,on,allowed,auto=GetPetActionInfo(i)
            if token and icon then icon=_G[icon] or icon end
            if GetPetActionCooldown then start,span=GetPetActionCooldown(i) end
        end
        visibleIf(b,visible)
        if visible then
            if icon and icon~=b.art then b.icon:SetTexture(icon);b.art=icon end
            visibleIf(b.icon,icon)
            visibleIf(b.strip,on or auto)
            local left=start and span and span>1.5 and start+span-now or 0
            setLabel(b.value,f.cfg.timers and left>0 and clockText(left) or "")
        end
    end
end
local function newPart(i,k)
    local spec=samples[i]
    local class=spec[1]
    local key=class.."_"..k
    local f=frame("EchoLedgerClass_"..key)
    f.key=key;f.classPart=true;f.ordinal=i;f.spec=spec;f.part=k
    f.combo=k=="resource" and (class=="ROGUE" or class=="DRUID")
    f.runes=k=="resource" and class=="DEATHKNIGHT"
    f.barReadout=k=="power" or k=="pet"
    f.partName=k=="skills" and titles[class] or f.combo and "Combo" or f.runes and "Runes" or names[k]
    f.label=spec[2].." / "..f.partName
    f.ids=k=="skills" and spec[6] or k=="buffs" and UI.classAuras[class] or UI.classDefaults[class][3]
    f.forms=k=="skills" and (class=="DRUID" or class=="WARRIOR" or class=="PALADIN")
    f.count=f.barReadout and 1 or f.combo and 5 or #f.ids
    f.bg=fill(f,.025,.048,.075,.94)
    f.edge=rect(f,0,0,2,1,.4,.8,1,1)
    f.title=text(f,5,0,155)
    UI.fonts[f.title]=nil
    f.cells={};f.lookup={}
    if f.barReadout then
        f.fill=rect(f,2,0,1,1,.3,.5,.7,1);f.fill:SetDrawLayer("BORDER")
        if k=="pet" then f.energy=rect(f,2,0,1,4,.2,.6,1,1);f.energy:SetDrawLayer("BORDER") end
        f.value=text(f,2,0,1,"CENTER");UI.fonts[f.value]=nil
    else
        for j=1,f.forms and 10 or f.count do
            local b=CreateFrame("Frame",nil,f);b:EnableMouse(false);f.cells[j]=b;b.keyIndex=j
            b.bg=fill(b,.10,.14,.19,1);b.icon=fill(b,1,1,1,1);b.icon:SetDrawLayer("BORDER");UI.skinIcon(b,b.icon)
            if b.icon.SetTexCoord then b.icon:SetTexCoord(.07,.93,.07,.93) end
            b.value=text(b,0,0,1,"CENTER");UI.fonts[b.value]=nil
            local id=f.ids[j] or f.ids[1]
            local name,_,art=GetSpellInfo(id)
            b.name=name;b.art=UI.auraArt(art,id,name)
            if name then f.lookup[name]=true end
            f.lookup[id]=true
        end
    end
    if k=="skills" and pets[class] then
        f.commands={}
        for slot=1,10 do
            local b=CreateFrame("Frame",nil,f);b.command=slot;b.keyIndex=10+slot;f.commands[slot]=b
            b:EnableMouse(false);b.bg=fill(b,.09,.13,.18,1)
            b.icon=fill(b,1,1,1,1);b.icon:SetDrawLayer("BORDER");UI.skinIcon(b,b.icon)
            b.strip=rect(b,0,0,1,2,.25,1,.65,1);b.strip:SetDrawLayer("ARTWORK")
            b.value=text(b,0,0,1,"CENTER");UI.fonts[b.value]=nil
        end
    end
    local function bind(owner)
        owner:SetScript("OnMouseDown",function() UI.dragged=false end)
        owner:SetScript("OnMouseUp",function(_,mouse)
            if mouse=="LeftButton" and valid() and not UI.dragged and not UI.moving then
                UI.partPick=f;UI.scrollRequest=0;shared.section="Class UI";shared.render()
            end
        end)
        owner:RegisterForDrag("LeftButton")
        owner:SetScript("OnDragStart",function()
            if valid() and not UI.moving then UI.startMove(f);UI.touchPart(f) end
        end)
        owner:SetScript("OnDragStop",function() UI.finishMove(f) end)
        owner:SetScript("OnMouseWheel",function(_,d)
            if not valid() or UI.moving then return end
            UI.remember()
            local c=UI.touchPart(f)
            c.scale=clamp(math.floor(c.scale*100+.5)+5*d,35,200)/100
            shared.render()
        end)
    end
    bind(f)
    if not (f.combo or f.runes) then
        for j,b in ipairs(f.cells) do
            bind(b)
            b:SetScript("OnEnter",function(self)
                if UI.moving or not UI.tips("classHUD") then return end
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                UI.spellTip(f.ids[j],self.name);GameTooltip:Show()
            end)
            b:SetScript("OnLeave",UI.clearHelp)
        end
    end
    local grip=CreateFrame("Button",nil,f);f.grip=grip
    grip:SetSize(14,14);grip:SetPoint("BOTTOMRIGHT");grip:SetFrameLevel(f:GetFrameLevel()+16)
    for j=1,3 do rect(grip,12-j*3,j*3,2,2,.61,.90,1,1) end
    grip:SetScript("OnMouseDown",function(self,button)
        if button~="LeftButton" or not valid() or UI.moving or not GetCursorPosition then return end
        UI.endPartResize();UI.remember()
        local c=UI.touchPart(f)
        local x,y=GetCursorPosition()
        local scale=f:GetEffectiveScale()
        local w,h,left=c.width,c.height,c.x-c.width*c.scale/(2*UIParent:GetWidth())
        local rows=math.ceil(f.count/c.columns)
        UI.resizingPart=f
        self:SetScript("OnUpdate",function()
            if not valid() or not f.demo then UI.endPartResize();return end
            local dx,dy=GetCursorPosition()
            local width=clamp(math.floor(w+(dx-x)/scale+.5),120,600)
            local height=clamp(math.floor(h+(y-dy)/scale/rows+.5),16,80)
            if width==c.width and height==c.height then return end
            c.width=width;c.height=height
            c.x=left+width*c.scale/(2*UIParent:GetWidth())
            arrange(f,c,true);paint(f,GetTime())
        end)
    end)
    grip:SetScript("OnMouseUp",function()
        if UI.resizingPart==f then UI.endPartResize();shared.render() end
    end)
    UI.classParts[key]=f
    return f
end
arrange=function(f,c,demo)
    f.cfg=c;f.demo=demo;show(f.grip,demo)
    f.nextScan=nil;f.lastAmount=nil;f.lastEnergy=nil;f.barTint=nil
    if f.forms then
        local n=not demo and GetNumShapeshiftForms and GetShapeshiftFormInfo and GetNumShapeshiftForms()
        f.count=n and n>0 and math.min(n,#f.cells) or #f.ids
        for j=f.count+1,#f.cells do f.cells[j]:Hide() end
    end
    local a=palette[c.accent]
    local head=(demo or c.labels) and 18 or 2
    local w=c.width
    local h=f.barReadout and head+c.height or head+math.ceil(f.count/c.columns)*(c.height+c.gap)+2
    if f.commands then
        local width=(w-8-9*c.gap)/10
        local size=math.min(width,c.height)
        for i,b in ipairs(f.commands) do
            b.dx=4+(i-1)*(width+c.gap);b.dy=h
            b:ClearAllPoints();b:SetPoint("TOPLEFT",b.dx,-b.dy);b:SetSize(width,size)
            b.strip:SetWidth(width);b.value:SetSize(width,size)
            UI.plateFont(b.value,c,math.min(11,c.fontSize),true)
        end
        h=h+size+3
    end
    f:SetSize(w,h);place(f);f:SetAlpha(c.opacity/100)
    if not UI.skinPanel(f,.94,"header") then f.bg:SetTexture(.025,.048,.075,.94) end
    f:SetFrameStrata(demo and "HIGH" or "MEDIUM")
    f:EnableMouse(demo);f:EnableMouseWheel(demo)
    f.edge:SetSize(2,h);f.edge:SetTexture(a[3],a[4],a[5],1)
    f.title:ClearAllPoints();f.title:SetPoint("TOPLEFT",demo and 19 or 5,0)
    f.title:SetWidth(w-(demo and 21 or 7));UI.plateFont(f.title,c,demo and 10 or math.min(13,c.fontSize),true)
    f.title:SetText((demo and gold.."PREVIEW |r" or "")..a[2]..f.label.."|r")
    show(f.title,demo or c.labels)
    if f.barReadout then
        f.fill:ClearAllPoints();f.fill:SetPoint("TOPLEFT",3,-head)
        f.fill:SetHeight(c.height-(f.energy and 6 or 2))
        f.value:ClearAllPoints();f.value:SetPoint("TOPLEFT",3,-head)
        f.value:SetSize(w-6,c.height-(f.energy and 6 or 2));UI.plateFont(f.value,c,c.fontSize,true)
        if f.energy then f.energy:ClearAllPoints();f.energy:SetPoint("BOTTOMLEFT",3,2) end
    else
        local size=(w-8-(c.columns-1)*c.gap)/c.columns
        for j,b in ipairs(f.cells) do
            local mouse=demo and not (f.combo or f.runes)
            b:EnableMouse(mouse);b:EnableMouseWheel(mouse)
            b.dx=4+(j-1)%c.columns*(size+c.gap);b.dy=head+math.floor((j-1)/c.columns)*(c.height+c.gap)
            b:ClearAllPoints();b:SetPoint("TOPLEFT",b.dx,-b.dy)
            b:SetSize(size,c.height);b.value:SetSize(size,c.height)
            UI.plateFont(b.value,c,math.min(c.fontSize,c.height-1),true)
            b.icon:ClearAllPoints();b.icon:SetPoint("CENTER");b.icon:SetSize(math.min(size,c.height),math.min(size,c.height))
        end
    end
end
paint=function(f,now)
    local c,demo,spec=f.cfg,f.demo,f.spec
    local a=palette[c.accent]
    if f.barReadout then
        local pet=f.part=="pet"
        if pet and not demo and not UnitExists("pet") then visibleIf(f,false);return end
        local u=pet and "pet" or "player"
        local kind=demo and spec[3] or UnitPowerType(u)
        local amount=demo and spec[4] or UnitPower(u)
        local cap=demo and (kind==0 and 4200 or 100) or UnitPowerMax(u)
        if demo and pet then amount=62;cap=100 end
        local title=(resources[kind] or generic)[1]
        if pet then
            if amount~=f.lastEnergy or cap~=f.energyCap then
                f.lastEnergy=amount;f.energyCap=cap
                f.energy:SetWidth(math.max(1,(c.width-6)*clamp(amount/math.max(1,cap),0,1)))
            end
            amount=demo and 870 or UnitHealth(u);cap=demo and 1000 or UnitHealthMax(u)
            title="HP"
        end
        if amount~=f.lastAmount or cap~=f.lastCap or title~=f.lastTitle then
            f.lastAmount=amount;f.lastCap=cap;f.lastTitle=title
            f.fill:SetWidth(math.max(1,(c.width-6)*clamp(amount/math.max(1,cap),0,1)))
            setLabel(f.value,title.." "..number(amount).." / "..number(cap))
        end
        if f.barTint~=a or f.barSkin~=UI.themeBars then
            f.barSkin=UI.themeBars;f.barTint=a;UI.paint(f.fill,a[3]*.56,a[4]*.56,a[5]*.56,.95)
        end
        visibleIf(f,true);return
    end
    local scan=f.part=="buffs" and not demo
    if scan then
        if f.nextScan and now<f.nextScan and not UI.classAuraDirty then
            for i=1,f.auraCount do
                local b=f.cells[i]
                if b.timerEnd then setLabel(b.value,clockText(b.timerEnd-now)) end
            end
            return
        end
        UI.classAuraDirty=nil
        f.nextScan=now+1.5
    end
    local n=0
    if f.commands then drawCommands(f,now) end
    local stance=not demo and f.part=="skills" and UI.formName()
    local points=f.combo and (demo and 3 or optional(GetComboPoints,"player","target") or 0)
    for j=1,(scan and 40 or f.count) do
        local b=f.cells[n+1]
        local art,value,lit=b.art,"",false
        if f.combo then art=nil;lit=j<=points;value=tostring(j)
        elseif f.runes then
            art=nil
            local start,duration,ready
            if demo then start,duration,ready=now-3,10,j%2==1
            elseif GetRuneCooldown then start,duration,ready=GetRuneCooldown(j) end
            lit=ready==true or ready==1
            local rune=demo and math.ceil(j/2) or optional(GetRuneType,j) or 0
            value=runeLetters[rune] or "?"
            if c.timers and not lit and start and duration then value=clockText(start+duration-now) end
        elseif f.part=="buffs" then
            if demo then value=c.timers and (j==1 and "x3" or (j*4).."s") or "";lit=true
            else
                local name,_,icon,count,_,_,expires,_,_,_,id=UnitBuff("player",j)
                if not name then break end
                if f.lookup[name] or f.lookup[id] or UI.watched[id] or UI.watchNames[name] then
                    art=UI.auraArt(icon,id,name);lit=true
                    local timed=expires and expires>now
                    if timed then f.nextScan=math.min(f.nextScan,expires) end
                    local stacked=count and count>1
                    b.timerEnd=not stacked and c.timers and timed and expires or nil
                    value=stacked and "x"..count or b.timerEnd and clockText(expires-now) or ""
                else art=false end
            end
        else
            local start,duration
            if demo then start,duration=now-1,j%2==0 and 8 or 0
            else
                art=b.castArt or b.art
                if b.form and GetShapeshiftFormCooldown then start,duration=GetShapeshiftFormCooldown(b.form)
                elseif b.ready and GetSpellCooldown then start,duration=GetSpellCooldown(b.castName) end
            end
            local left=duration and duration>1.5 and start and start+duration-now or 0
            lit=left>0 or stance and stance==b.castName
            if not demo and spec[1]=="SHAMAN" and f.part=="skills" and j<=4 and GetTotemInfo then
                local up,name=GetTotemInfo(j)
                if up and name==b.castName then lit=true end
            end
            local alpha=(demo or b.ready) and 1 or .28
            if alpha~=b.alpha then b.icon:SetAlpha(alpha);b.alpha=alpha end
            if c.timers and left>0 then value=clockText(left) end
        end
        if art~=false then
            n=n+1
            if art and b.lastArt~=art then b.icon:SetTexture(art);b.lastArt=art end
            visibleIf(b.icon,art);setLabel(b.value,value)
            if b.lit~=lit or b.tint~=a then
                b.lit=lit;b.tint=a
                local base=UI.chromeColor("control")
                if lit then b.bg:SetTexture(a[3],a[4],a[5],.65) else b.bg:SetTexture(base[1],base[2],base[3],1) end
            end
            visibleIf(b,true)
            if n==f.count then break end
        end
    end
    if scan then f.auraCount=n end
    for j=n+1,f.count do visibleIf(f.cells[j],false) end
    visibleIf(f,n>0)
end
function UI.classLayout()
    UI.endPartResize()
    local selection=UI.saved and shared.section=="Class UI" and UI.previewParts
    local saved=UI.classDraft or EchoLedgerClassLayouts or {}
    UI.liveParts=UI.liveParts or {}
    for i=#UI.liveParts,1,-1 do UI.liveParts[i]=nil end
    for _,f in pairs(UI.classParts) do f.activePart=false end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    for i,spec in ipairs(samples) do
        local class=spec[1]
        local demo=selection==0 or selection==i
        if demo or not selection and class==UI.class then
            for _,k in ipairs(parts) do
                local key=class.."_"..k
                local c=saved[key]
                if (k~="pet" or pets[class]) and (demo or c and c.enabled) then
                    local f=UI.classParts[key] or newPart(i,k)
                    if not c then
                        if f.sw~=sw or f.sh~=sh then f.base=defaultPart(f);f.sw=sw;f.sh=sh end
                        c=f.base
                    end
                    f.activePart=true
                    if f.changed or f.cfg~=c or f.demo~=demo or not f:IsShown() then
                        arrange(f,c,demo)
                        paint(f,GetTime())
                        f.changed=nil
                    end
                    if not demo then UI.liveParts[#UI.liveParts+1]=f end
                end
            end
        end
    end
    for _,f in pairs(UI.classParts) do
        if not f.activePart then f:Hide();f.demo=false end
    end
    refreshControls(true)
end
function UI.classTick(now)
    if not UI.liveParts or not UI.liveParts[1] or now<(UI.partDue or 0) then return end
    UI.partDue=now+.2
    if shared.shaman and MultiCastActionBarFrame and UI.boundPage~=MultiCastActionBarFrame.currentPage then UI.partsDirty=true end
    -- A pending full layout already resolves secure buttons. Otherwise
    -- refresh their attributes once and let the normal tick paint them.
    if UI.partsDirty and not (UI.pending or UI.refreshBook or UI.saved or UI.unlocked or locked()) then
        refreshControls(false)
    end
    for i=#UI.liveParts,1,-1 do
        local f=UI.liveParts[i]
        local ok,err=pcall(paint,f,now)
        if not ok then
            table.remove(UI.liveParts,i)
            if locked() and f.controlsBound then UI.pending=true
            else
                f:Hide()
                for _,b in ipairs(f.cells) do disarm(b) end
                for _,b in ipairs(f.commands or {}) do disarm(b) end
            end
            report(f.key,err)
        end
    end
end
-- Width, ability height and resource height reflect each class's controls.
local layouts={
    {248,33,23,"Rage and stances"}, {322,29,22,"Mana and auras"},
    {316,32,23,"Pet health and commands"}, {278,32,30,"Combo points and stealth"},
    {264,29,22,"Wards and mana"}, {332,32,30,"Runes, presences and ghoul"},
    {356,36,26,"Totems, Calls and Recall"}, {256,31,24,"Mana and elemental"},
    {334,32,24,"Demons and pet health"}, {330,33,29,"Forms and combo points"}
}
UI.presetNames={};UI.classFocus={}
for i,spec in ipairs(samples) do
    UI.presetNames[i]=spec[2];UI.classFocus[i]=layouts[i][4]
end
function UI.myClassIndex()
    for i,spec in ipairs(samples) do if spec[1]==UI.class then return i end end
    return 1
end
function UI.tryClass()
    if not valid() then return end
    local i=UI.presetClass
    local class=samples[i][1]
    local layout=layouts[i]
    UI.remember()
    UI.showParts(i)
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local z=math.min(1,sw/1150,sh/800)
    local width=layout[1]
    local y=sh*.54
    local function stage(k,x,w,height)
        local f=UI.classParts[class.."_"..k]
        local c=UI.touchPart(f)
        c.x=x;c.y=y/sh;c.enabled=true;c.scale=z;c.width=w;c.height=height
        c.columns=f.count;c.gap=3;c.labels=true;c.timers=true
        c.accent=UI.classDefaults[class][1];c.opacity=96
    end
    stage("buffs",.5,width,23)
    y=y+49*z
    if pets[class] then
        local half=math.floor((width-6)/2)
        local delta=(half+6)*z/(2*sw)
        stage("power",.5-delta,half,26);stage("pet",.5+delta,half,26)
    else stage("power",.5,width,26) end
    y=y+52*z
    stage("resource",.5,width,layout[3])
    y=y+(layout[3]+26)*z
    stage("skills",.5,width,layout[2])
    shared.render()
end
function UI.enableControls()
    if not valid() then return end
    for i,spec in ipairs(samples) do
        if spec[1]==UI.class then
            UI.remember()
            UI.showParts(i)
            UI.touchPart(UI.classParts[UI.class.."_skills"]).enabled=true
            shared.render()
            return
        end
    end
end
function UI.showParts(index)
    if not valid() then return end
    UI.hideScale();UI.previewParts=index;UI.partPick=nil;UI.scrollRequest=0
    shared.render()
end
end

end)
