EchoLedgerModule("Skins", function(UI,shared)
local gold=shared.gold
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local clockText=shared.clockText
local replacing=shared.replacing
local panelFont=shared.panelFont
local report=shared.report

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
function UI.auraEdges(v,box)
    for i,side in ipairs({"TOP","LEFT","RIGHT","BOTTOM"}) do
        local t=box:CreateTexture(nil,"OVERLAY")
        if i==1 or i==4 then
            t:SetPoint(side.."LEFT");t:SetPoint(side.."RIGHT");t:SetHeight(2)
        else
            t:SetPoint("TOP"..side);t:SetPoint("BOTTOM"..side);t:SetWidth(2)
        end
        v.edge[i]=t
    end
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
    UI.auraEdges(v,box)
    if kind=="map" or kind=="bags" then
        local width=kind=="map" and 100 or 32
        local bg=rect(box,0,0,width,17,.016,.034,.058,.94)
        bg:ClearAllPoints();bg:SetPoint("BOTTOM",box,"BOTTOM",0,kind=="map" and 3 or 0)
        v.label=text(box,0,0,width,"CENTER")
        v.label:ClearAllPoints();v.label:SetPoint("CENTER",bg,"CENTER")
    elseif kind and kind~="trial" then
        if kind=="buff" or kind=="debuff" or kind=="enchant" then
            UI.watchAuraVisibility(f)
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
    local c=palette[shared.db.hud.accent]
    local bad=v.spec.kind=="debuff"
    for i,t in ipairs(v.edge) do
        if i==1 then t:SetTexture(bad and 1 or c[3],bad and .2 or c[4],bad and .25 or c[5],.95)
        else t:SetTexture(.012,.026,.045,.93) end
        show(t,v.spec.kind~="map" and (i==1 or not shared.db.hud.minimal))
    end
    if v.art then
        local a=shared.db.hud.auraStyle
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
    if v.back then v.back:Show();v.back:SetTexture(.02,.04,.07,shared.db.hud.minimal and .2 or .82) end
    v.box:Show()
end
UI.styleTargetAura=applySkin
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
        v.label:SetText(n>0 and shared.mint..n or "|cffff705e0")
    elseif v.progress then
        local start,duration,remaining
        local aura=k=="buff" or k=="debuff"
        local stacks,artwork,rule
        if aura then
            local query=k=="buff" and UnitBuff or UnitDebuff
            local index=f.GetID and f:GetID() or 0
            local name,_,art,count,_,d,expires,_,_,_,spell=query(UnitHasVehicleUI and UnitHasVehicleUI("player") and "vehicle" or "player",index>0 and index or i)
            stacks=count
            if k=="buff" then
                UI.rememberAura(true,name,spell,art,true)
                rule=UI.priorityMatch(shared.db.hud.buffPriority,name,spell)
            end
            if name then artwork=UI.auraArt(art,spell,name) end
            duration=d;remaining=expires and expires-now
        elseif k=="pet" and GetPetActionCooldown then start,duration=GetPetActionCooldown(i)
        elseif k=="stance" and GetShapeshiftFormCooldown then start,duration=GetShapeshiftFormCooldown(i)
        elseif k=="action" and type(f.action)=="number" and f.action>0 then start,duration=GetActionCooldown(f.action)
        elseif k=="enchant" and GetWeaponEnchantInfo then
            local main,mainMs,mainCharges,off,offMs,offCharges=GetWeaponEnchantInfo()
            -- Off hand occupies the first native button when present.
            local slot=f.GetID and f:GetID()
            if slot~=16 and slot~=17 then slot=off and i==1 and 17 or 16 end
            local ms
            if slot==17 and off then ms,stacks=offMs,offCharges
            elseif slot==16 and main then ms,stacks=mainMs,mainCharges end
            remaining=(ms or 0)/1000
            if v.hand~=slot or remaining<=0 then v.longest=0;v.hand=slot end
            v.longest=math.max(v.longest or 0,remaining);duration=v.longest
        end
        if start and duration then remaining=start+duration-now end
        local active=duration and duration>(aura and 0 or 1.5) and remaining and remaining>0
        if v.art then
            local style=shared.db.hud.auraStyle
            local native=f.icon or _G[s.name.."Icon"]
            local tex=artwork or (native and native.GetTexture and native:GetTexture())
            if tex then v.art:SetTexture(tex) end
            show(v.art,tex);UI.auraChrome(v,false)
            UI.priorityPaint(v.box,rule,remaining,now)
            local custom=rule and UI.priorityTime(rule,remaining)
            local timed=active and (rule and custom~="" or not rule and style.timers)
            show(v.plate,timed);show(v.duration,timed)
            if timed then
                local label=remaining>=3600 and math.ceil(remaining/3600).."h" or clockText(remaining)
                v.duration:SetText(custom or label)
                if v.duration.SetTextColor then
                    if remaining<=5 then v.duration:SetTextColor(1,.45,.4) else v.duration:SetTextColor(1,1,1) end
                end
            end
            v.stack:SetText(style.stacks and stacks and stacks>1 and tostring(stacks) or "")
            if v.stack.SetTextColor then v.stack:SetTextColor(1,.81,.39) end
        end
        show(v.progress,active and (not v.art or shared.db.hud.auraStyle.line))
        if v.timer then
            local on=active and shared.db.hud.cleanTimers
            show(v.shade,on)
            UI.cooldownIcon(v,now,on and remaining or 0,duration,nil,nil,nil,shared.db.hud.cleanTimers and (f.action or i))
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
    local changed=UI.playerAuraChanged
    UI.playerAuraChanged=nil
    if not force and not shared.db.hud.replace then return end
    if not force and now<nextPaint then
        -- Native buttons can change occupants while still visible. Refresh
        -- only debuff skins on a burst, once per HUD tick.
        if changed and replacing("Buffs") then
            for _,v in pairs(skins) do
                if v.on and (v.spec.kind=="debuff" or v.spec.kind=="buff" and shared.db.hud.buffPriority.enabled) then updateSkin(v,now) end
            end
        end
        return
    end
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

shared.paintControls=paintControls
end)
