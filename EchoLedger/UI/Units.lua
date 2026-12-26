EchoLedgerModule("Units", function(UI,shared)
local muted=shared.muted
local number=shared.number
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local resources=shared.resources
local generic=shared.generic
local optional=shared.optional
local palette=shared.palette
local paint=shared.paint
local show=shared.show
local clamp=shared.clamp
local base=shared.base
local active=shared.active



local function unitBuild(key)
    local f=base(key)
    f.face=rect(f,5,5,42,42,0,0,0)
    f.face:SetDrawLayer("ARTWORK")
    f.name=text(f,7,0,200,nil,"GameFontNormal")
    if key=="player" then
        f.shieldText=text(f,0,0,100,"RIGHT")
        if f.shieldText.SetWordWrap then f.shieldText:SetWordWrap(false);f.name:SetWordWrap(false) end
        f.shieldText:Hide()
    end
    if key=="target" or key=="focus" then
        f.badge=text(f,0,0,100,"RIGHT")
        if key=="target" then
            f.rankBG=rect(f,0,0,1,16,1,1,1)
            f.rankBG:ClearAllPoints();f.rankBG:SetPoint("TOPRIGHT",-3,-2);f.rankBG:Hide()
            f.side=CreateFrame("Frame",nil,f);f.side.slots={};f.side:EnableMouse(false)
        end
        if f.name.SetWordWrap then f.name:SetWordWrap(false);f.badge:SetWordWrap(false) end
    end
    f.tracks={rect(f,0,0,1,1,0,0,0),rect(f,0,0,1,1,0,0,0)}
    f.hp=rect(f,0,0,1,18,0,0,0);f.hp:SetDrawLayer("BORDER")
    f.absorb=rect(f,0,0,1,3,0,0,0);f.absorb:SetDrawLayer("ARTWORK")
    f.incoming=rect(f,0,0,1,18,.19,.82,.59,.63);f.incoming:SetDrawLayer("ARTWORK")
    f.mp=rect(f,0,0,1,16,0,0,0);f.mp:SetDrawLayer("BORDER")
    f.cast=rect(f,0,0,1,16,0,0,0);f.cast:SetDrawLayer("BORDER")
    f.values={}
    for i=1,3 do f.values[i]=text(f,0,0,180,"CENTER") end
end
local function unitLayout(f,c,noPool)
    local x=c.portrait and not UI.minimal(c) and 51 or 5
    local w=c.width-x-5
    f.noPool=not not noPool
    local swap=c.power and c.powerFirst and not noPool
    local hpHeight=c.hpHeight+(noPool and c.rowGap+c.mpHeight+2 or 0)
    local healthY=20+(swap and c.mpHeight+c.rowGap or 0)
    local powerY=20+(swap and 0 or c.hpHeight+c.rowGap)
    local bottom=20+c.hpHeight+(c.power and c.rowGap+c.mpHeight+2 or 0)
    f.baseHeight=bottom+4
    f:SetSize(c.width,f.baseHeight+(c.cast and not c.headerCast and 18 or 0))
    f.span=w;f.nameInset=x
    f.name:ClearAllPoints();f.name:SetPoint("TOPLEFT",x,-1);f.name:SetWidth(w)
    if f.shieldText then
        f.shieldText:ClearAllPoints();f.shieldText:SetPoint("TOPRIGHT",-6,-1);f.shieldText:SetSize(w,18)
        UI.fonts[f.shieldText]=nil;UI.plateFont(f.shieldText,c,12,true)
        f.shieldValue=nil
    end
    if f.badge then
        f.badge:ClearAllPoints();f.badge:SetPoint("TOPRIGHT",-6,-1);f.badge:SetSize(w,18)
        UI.fonts[f.badge]=nil;UI.plateFont(f.badge,c,11,true)
        f.badgeText=nil
        if f.side then f.side.due=nil end
    end
    show(f.face,c.portrait and not UI.minimal(c))
    local side=math.min(42,f.baseHeight-9)
    f.face:SetSize(side,side)
    for i,t in ipairs({f.hp,f.mp,f.cast}) do
        local y=i==1 and healthY or i==2 and powerY or c.headerCast and 2 or bottom
        local h=i==1 and hpHeight or i==2 and c.mpHeight or 16
        t:ClearAllPoints();t:SetPoint("TOPLEFT",x,-y);t:SetHeight(h)
        local v=f.values[i]
        v:ClearAllPoints();v:SetPoint("TOPLEFT",x+3,-y);v:SetSize(w-6,h)
        if i<3 then
            local track=f.tracks[i]
            track:ClearAllPoints();track:SetPoint("TOPLEFT",x,-y);track:SetSize(w,h)
            track:SetTexture(.006,.012,.026,c.trackOpacity/100)
            show(track,(i==1 or c.power and not noPool) and c.trackOpacity>0)
            UI.fonts[v]=nil
            UI.plateFont(v,c,math.min(h,i==1 and c.hpSize or c.mpSize),c.outlineBars)
            v:SetJustifyH(({"LEFT","CENTER","RIGHT"})[i==1 and c.hpAlign or c.mpAlign])
        end
    end
    local fx=shared.db.hud.healFX
    local tint=palette[fx.prediction]
    f.incoming:SetTexture(tint[3],tint[4],tint[5],fx.opacity/100)
    f.incoming:SetHeight(hpHeight)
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
-- Both Ebonhold libraries report a total for the same GUID. Never add them.
function UI.absorbAmount(unit,guid,kit,now)
    if type(UnitGetTotalAbsorbs)=="function" then
        local ok,value=pcall(UnitGetTotalAbsorbs,unit)
        if ok and tonumber(value) then return math.max(0,tonumber(value)) end
    end
    if type(LibStub)=="table" and type(LibStub.GetLibrary)=="function" then
        if not UI.absorbScan or now>=UI.absorbScan or UI.absorbStub~=LibStub then
            UI.absorbScan=now+5;UI.absorbStub=LibStub
            UI.absorbMonitor=LibStub:GetLibrary("AbsorbsMonitor-1.0",true)
            UI.absorbAlt=LibStub:GetLibrary("SpecializedAbsorbs-1.0",true)
        end
    end
    local source=kit and kit.absorb or UI.absorbMonitor
    if source and source.Unit_Total then
        local ok,value=pcall(source.Unit_Total,guid)
        if ok and (tonumber(value) or 0)>0 then return tonumber(value) end
    end
    if UI.absorbAlt and UI.absorbAlt.UnitTotal then
        local ok,value=pcall(UI.absorbAlt.UnitTotal,guid)
        if ok and (tonumber(value) or 0)>0 then return tonumber(value) end
    end
    return 0
end
local function prediction(unit,now,c)
    local kit=DragonUI and DragonUI.UnitFrameLayersKit
    local guid=UnitGUID(unit)
    local shield,heals=0,0
    if not guid then return 0,0 end
    if c.shield then shield=UI.absorbAmount(unit,guid,kit,now) end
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
    local maxPower=demo and 100 or UnitPowerMax(unit) or 0
    local noPool=not not (f.badge and c.power and maxPower<=0)
    if f.noPool~=noPool then unitLayout(f,c,noPool) end
    local testHP,testPower=UI.vitalDemo(unit)
    if testHP then hp=math.floor(maxHP*testHP);power=math.floor(maxPower*testPower) end
    local kind=demo and (unit=="pet" and UI.class=="HUNTER" and 2 or UnitPowerType("player") or 0) or UnitPowerType(unit)
    local res=resources[kind] or generic
    local shield,heals
    if demo then shield,heals=c.shield and 540 or 0,c.heals and 820 or 0
    else shield,heals=prediction(unit,now,c) end
    local name=demo and (unit=="player" and UnitName("player") or unit=="focus" and "Focus" or "Training target") or UnitName(unit)
    local level,rank,danger,pad="",nil,nil,0
    local hostile=f.badge and (demo or not UnitCanAttack or UnitCanAttack("player",unit))
    local icons=shared.db.hud.enemyIcons
    local colors=shared.db.hud.rankHealth
    local healthTint
    if hostile then
        local known=demo and "elite" or UI.classification(unit)
        local guid=not demo and known and UnitGUID(unit)
        local kind=icons.enabled and icons[unit] and known and UI.enemyKind(unit,known,guid,demo,icons)
        healthTint=colors.enabled and colors[unit] and known and UI.rankHealth(unit,known,guid,demo,colors)
        local x=icons.side==2 and c.width-5-icons.unitSize or f.nameInset
        pad=UI.rankIcon(f,kind,icons,x,-1-(18-icons.unitSize)/2,icons.unitSize,f.badgeText==nil)
        level,rank,danger=UI.enemyLevel(unit,shared.db.hud.plates,demo,false,true,f.side and c,known,pad>0 and icons.iconsOnly)
    elseif f.rankKind then
        f.rankArt:Hide();f.rankKind=nil
    end
    if f.side then UI.targetDebuffs(f,c,now,demo,hostile) end
    local extra=""
    if unit=="pet" then
        if demo then name="Companion" end
        local happiness=c.mood and UI.class=="HUNTER" and (demo and 3 or optional(GetPetHappiness))
        if happiness then extra=({[1]="  |cffff7766Unhappy|r",[2]="  |cffffce7dContent|r",[3]="  |cff76ebceHappy|r"})[happiness] or "" end
        if c.petTarget and (demo or UnitExists("pettarget")) then
            extra=extra..muted.." > "..(demo and "Enemy" or UnitName("pettarget") or "?")
        end
    end
    if f.badge and (f.badgeText~=level or f.lastDanger~=danger or f.lastRank~=rank or f.rankPad~=pad) then
        f.rankPad=pad
        local right=icons.side==2 and pad or 0
        f.name:ClearAllPoints();f.name:SetPoint("TOPLEFT",f.nameInset+pad-right,-1)
        f.badge:ClearAllPoints();f.badge:SetPoint("TOPRIGHT",-6-right,-1)
        if f.rankBG then f.rankBG:ClearAllPoints();f.rankBG:SetPoint("TOPRIGHT",-3-right,-2) end
        f.badgeText=level;f.badge:SetWidth(f.span);f.badge:SetText(level)
        local width=f.badge.GetStringWidth and f.badge:GetStringWidth() or 90
        f.lastDanger=danger;f.lastRank=rank
        local room=(f.span-pad)*.61
        if f.rankBG and f.badge.GetStringWidth and width+4>room then
            local compact=level:gsub("Rare elite","Rare+"):gsub("Lv ",""):gsub(" %(([%+%-]%d+)%)","%1")
            f.badge:SetText(compact)
            width=f.badge:GetStringWidth()
        end
        width=level~="" and math.min(room,math.ceil(width)+4) or 0
        f.badge:SetWidth(math.max(1,width));f.name:SetWidth(math.max(1,f.span-pad-width-5))
        if f.rankBG then
            f.rankBG:SetWidth(width+6)
            if danger or rank=="worldboss" then f.rankBG:SetTexture(.64,.07,.045,.88)
            elseif rank=="rareelite" then f.rankBG:SetTexture(.37,.13,.52,.9)
            elseif rank=="rare" then f.rankBG:SetTexture(.055,.25,.45,.9)
            else f.rankBG:SetTexture(.37,.22,.025,.9) end
            f.showRank=level~="" and (danger or c.rankBadge and (rank=="worldboss" or rank=="rareelite" or rank=="elite" or rank=="rare"))
        end
    end
    if f.shieldText and f.shieldValue~=shield then
        f.shieldValue=shield
        local width=0
        if shield>0 then
            local amount=tostring(math.ceil(shield))
            local label="Shield +"..amount
            if #label*7>f.span*.57 then label="+"..amount end
            width=math.min(f.span*.62,#label*7+6)
            f.shieldText:SetWidth(width)
            f.shieldText:SetText("|cff82eaff"..label.."|r")
        end
        show(f.shieldText,shield>0)
        local remaining=math.max(1,f.span-width-(width>0 and 5 or 0))
        f.name:SetWidth(remaining)
        if c.headerCast then
            f.values[3]:SetWidth(math.max(1,remaining-6))
            f.castSpan=remaining
        end
    end
    f.name:SetText(shared.mint..(name or unit)..(not f.shieldText and shield>0 and ("  |cffabeaff+"..number(shield)) or "")..extra)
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
            UI.vitalPaint(f,t,unit,t==f.hp and 1 or 2,ratio,f.span,r,g,b,t==f.hp and healthTint)
        else UI.hideVital(t) end
        local health=t==f.hp
        local mode=health and c.hpFormat or c.mpFormat
        local text=UI.unitNumber(mode,cur,maxval,ratio,c.percent,c.compactBars)
        local label=health and c.hpLabel and "HP  " or not health and c.mpLabel and res[1].."  " or ""
        v:SetText(mode==6 and "" or palette[health and c.hpInk or c.mpInk][2]..label..text.."|r")
    end
    local color=palette[c.color]
    if healthTint and not (colors.low and c.dynamicHP and maxHP>0 and hp*4<=maxHP) then
        color=palette[healthTint]
    elseif c.dynamicHP and maxHP>0 then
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
    local powerTint=UI.tint(c.mpTint) or UI.tint(shared.db.hud.powerTint)
    if c.power and not noPool then bar(f.mp,f.values[2],power,maxPower,powerTint and powerTint[3]*.54 or res[2],
        powerTint and powerTint[4]*.54 or res[3],powerTint and powerTint[5]*.54 or res[4])
    else f.mp:Hide();UI.hideVital(f.mp);f.values[2]:SetText("") end
    local spell,art,left,span,channel
    if c.cast then
        if demo then spell,left,span="Cast preview",.6,2
        else spell,art,left,span,channel=UI.castWindow(unit,now) end
    end
    local casting=spell~=nil
    show(f.name,not (casting and c.headerCast))
    if f.rankKind then show(f.rankArt,not (casting and c.headerCast)) end
    if f.badge then show(f.badge,level~="" and not (casting and c.headerCast)) end
    if f.rankBG then show(f.rankBG,f.showRank and not (casting and c.headerCast)) end
    local height=f.baseHeight+(casting and not c.headerCast and 18 or 0)
    if f:GetHeight()~=height and UI.moving~=f then f:SetHeight(height) end
    if casting then
        local ratio=1-left/span
        f.cast:Show();f.cast:SetWidth(math.max(1,(c.headerCast and f.castSpan or f.span)*(channel and 1-ratio or ratio)))
        paint(f.cast,.66,.42,.09,.96)
        f.values[3]:SetText(spell.." "..("%.1fs"):format(left))
    else f.cast:Hide();f.values[3]:SetText("") end
end
local function slot(parent,i)
    local b=CreateFrame("Frame",nil,parent)
    b:EnableMouse(false);b.icon=fill(b,.09,.14,.18,1);UI.skinIcon(b,b.icon)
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

shared.unitBuild=unitBuild
shared.unitLayout=unitLayout
shared.unitUpdate=unitUpdate
shared.slot=slot
shared.clockText=clockText
shared.stripBuild=stripBuild
shared.stripLayout=stripLayout
end)
