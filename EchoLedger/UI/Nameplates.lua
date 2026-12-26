EchoLedgerModule("Nameplates", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local number=shared.number
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local button=shared.button
local resources=shared.resources
local generic=shared.generic
local palette=shared.palette
local paint=shared.paint
local show=shared.show
local clamp=shared.clamp
local active=shared.active

-- Initialized later in shared: eventFrame
shared.tokens,shared.platePool,shared.auraDirty={},{},{}
-- Inspect visible regions without adding mouse catchers above targeting or dragging.
do
    local owner,lastName,lastIndex,lastUnit,lastID,nextRefresh
    local function over(f)
        return f and f.IsVisible and f:IsVisible() and MouseIsOver(f)
    end
    local function iconAt(list)
        if list then
            for _,b in ipairs(list) do if b.tipName and over(b) then return b end end
        end
    end
    local function inspect(f)
        if over(f) and not f.example then return iconAt(f.slots) or iconAt(f.benefits) end
    end
    local function find()
        local w=UI.widgets
        if UI.tips("life") and over(w.life) then return w.life,"Life bar" end
        if UI.tips("progress") and over(w.progress) then return w.progress,"Experience" end
        local q=w.quests
        if UI.tips("quests") and over(q) and q.questCache then
            local cache=q.questCache
            for i=1,cache.rows do
                local item=cache.entries[cache.offset+i]
                if item and item.label~="" and (over(q.lines[i+1]) or over(q.amounts[i])) then
                    return q,item.quest or "Quests",item
                end
            end
        end
        local b=UI.tips("alerts") and inspect(w.alerts)
        if b then return b,b.tipName end
        if UI.tips("target") and w.target and over(w.target.side) then
            b=iconAt(w.target.side.slots)
            if b then return b,b.tipName end
        end
        if not UI.tips("plates") then return end
        b=inspect(w.plates)
        if b then return b,b.tipName end
        for _,plate in ipairs(shared.platePool) do
            b=inspect(plate)
            if b then return b,b.tipName end
        end
    end
    function UI.passiveTips()
        if not MouseIsOver or not GameTooltip or not GameTooltip.IsOwned then return end
        local b,name,item
        local focus=GetMouseFocus and GetMouseFocus()
        if not (UI.saved or UI.unlocked or UI.moving) and (not focus or focus==WorldFrame or focus==UIParent or focus==UI.widgets.quests) then
            b,name,item=find()
        end
        if owner and owner~=b then
            if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
            owner=nil
        end
        if not b then return end
        local now=GetTime()
        if owner==b and name==lastName and lastIndex==b.tipIndex and lastUnit==b.tipUnit
            and lastID==b.tipID and now<nextRefresh and GameTooltip:IsOwned(b) then return end
        owner=b;lastName=name;lastIndex=b.tipIndex;lastUnit=b.tipUnit;lastID=b.tipID;nextRefresh=now+.5
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        if item then
            GameTooltip:SetText(name)
            GameTooltip:AddLine(item.label..(item.amount and "  "..item.amount or ""),1,1,1,true)
        elseif b==UI.widgets.life then
            GameTooltip:SetText("Health   "..UnitHealth("player").." / "..UnitHealthMax("player"))
            GameTooltip:AddLine((resources[UnitPowerType("player")] or generic)[1].."   "..UnitPower("player").." / "..UnitPowerMax("player"),.55,.78,1)
            if (b.shieldValue or 0)>0 then GameTooltip:AddLine("Shield   "..b.shieldValue,.45,.93,1) end
        elseif b==UI.widgets.progress then
            local xp,max=UnitXP("player"),UnitXPMax("player")
            GameTooltip:SetText("Experience  "..xp.." / "..max)
            GameTooltip:AddLine(math.max(0,max-xp).." to next level")
            local rested=GetXPExhaustion and GetXPExhaustion()
            if rested then GameTooltip:AddLine("Rested  "..rested) end
            if GetWatchedFactionInfo then
                local faction,_,lo,hi,value=GetWatchedFactionInfo()
                if faction and value and hi and lo then GameTooltip:AddLine(faction.."  "..(value-lo).." / "..(hi-lo)) end
            end
        else
            local fn=GameTooltip.SetUnitDebuff
            if b.tipGood then fn=GameTooltip.SetUnitBuff end
            local query=b.tipGood and UnitBuff or UnitDebuff
            if b.tipUnit and fn and query and query(b.tipUnit,b.tipIndex)==name then
                fn(GameTooltip,b.tipUnit,b.tipIndex)
            else UI.spellTip(b.tipID,name) end
        end
        GameTooltip:Show()
    end
end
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
        threat=k==1 or k==4,aggroText=true,aggro=7,rising=9,casts=k~=2,castHeight=k==4 and 18 or 14,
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
function UI.clearPlateAuras(f)
    if not f.token then return end
    f:Hide();f:ClearAllPoints()
    f.token=nil;f.host=nil;f.nativePlate=nil;f.hostGUID=nil
    f.auraHost=nil;f.auraOffset=nil;f.checkRes=nil;f.enemyGUID=nil;f.resHint=nil;f.onPlate=false
end
function UI.releasePlate(token)
    for _,f in ipairs(shared.platePool) do
        if not token or token==f.token then UI.clearPlateAuras(f) end
    end
    for p,f in pairs(live) do if not token or token==f.token then release(p) end end
end
local function category(u)
    local rank=UI.classification(u)
    if rank=="worldboss" then return 4,rank end
    local reaction=UnitReaction and UnitReaction("player",u)
    if reaction==4 then return 3,rank end
    return UnitCanAttack("player",u) and 1 or 2,rank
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
    local focus=c.focusColor==0 and shared.db.hud.accent or c.focusColor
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
local demoRank={boss="worldboss",rare="rare",rareelite="rareelite",elite="elite",minor="minus"}
local function draw(f,u,c,k,now,demo,p,classification)
    local guid=not demo and UnitGUID(u) or k
    local fresh=f.guid~=guid or f.token~=u
    if fresh then
        f.ratio=nil;f.guid=guid;f.token=u;f.dirty=true
    end
    local reset=fresh or f.config~=c or f.version~=UI.plateVersion
    if reset then
        layout(f,c);f.spell=nil;f.lagColor=nil
        f.flag:SetText(gold.."Q|r")
        tint(f.edge,c.focusColor==0 and shared.db.hud.accent or c.focusColor)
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
    local colors=shared.db.hud.rankHealth
    local ink=palette[c.ink][2]
    local w,h,z=c.width,c.height,c.fontSize
    if changed or now>=f.identityDue or target~=f.selected or classification~=f.classification
        or demo and f.rankSample~=UI.rankSample then
        f.classification=classification;f.rankSample=UI.rankSample
        local name=demo and samples[k] or UnitName(u)
        if not name or name=="" then return false end
        f.identityDue=now+1.5+f.phase
        local icons=shared.db.hud.enemyIcons
        local rank=classification
        if demo then
            rank=k==4 and "worldboss" or k==1 and "elite" or "normal"
            if UI.rankSample then rank=demoRank[UI.rankSample] or "normal" end
        end
        local eligible=icons.enabled and icons.plates and (k==1 or k==4 or k==3 and icons.neutral)
            and (not icons.selectedOnly or target)
        local kind=eligible and UI.enemyKind(u,rank,guid,demo,icons) or nil
        f.healthTint=bar and colors.enabled and colors.plates and (k==1 or k==4 or k==3 and colors.neutral)
            and (not colors.selectedOnly or target) and UI.rankHealth(u,rank,guid,demo,colors) or nil
        local dy=bar and z+4+c.nameGap+c.frameSize or (z+4-h)/2
        local iconSize=math.min(icons.size,z+4+c.nameGap)
        local pad=UI.rankIcon(f,kind,icons,icons.side==2 and w-iconSize or 0,dy-(z+4-iconSize)/2,iconSize,changed)
        local noTag=pad>0 and icons.iconsOnly
        local level=UI.enemyLevel(u,c,demo,not full,nil,nil,rank,noTag)
        if demo then
            local tag=noTag and "" or UI.rankLabel(rank,c,not full)
            level=c.level and ((full and "Lv " or "")..(rank=="worldboss" and "??" or "17"..(full and c.delta and " (+3)" or ""))) or ""
            if tag~="" then level=level..(level~="" and " " or "")..tag end
        end
        if changed or level~=f.sourceLabel or pad~=f.rankPad then
            f.rankPad=pad
            local room=w-pad
            local function width(str)
                return #str:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")*math.max(9,z-2)*.61+2
            end
            f.sourceLabel=level
            if width(level)>room*.58 then
                level=level:gsub("Lv ",""):gsub(" %([+-]%d+%)",""):gsub("Rare elite","Rare+")
            end
            if width(level)>room*.62 then level=level:match("|r (|c.+)") or level end
            local size=math.min(room*.68,width(level))
            anchor(f.name,"TOPLEFT",icons.side==1 and pad or 0,dy,room-size,z+4)
            anchor(f.level,"TOPRIGHT",icons.side==2 and -pad or 0,dy,size,z+4)
            f.level:SetText(level);f.levelText=level
        end
        f.unitName=name
    end
    local color=(not f.healthTint or colors.low) and c.low>0 and hp*100<=max*c.low and c.lowTint
        or (not f.healthTint or colors.threat) and (danger and c.aggro or threat==1 and c.rising)
        or f.healthTint or c.color
    if changed or f.displayName~=f.unitName or (not bar and color~=f.color) then
        f.name:SetText((bar and ink or palette[color][2])..f.unitName.."|r")
        f.displayName=f.unitName
    end
    if reset or color~=f.color then
        if UI.themeBars or c.style==2 then paint(f.hp,palette[color][3],palette[color][4],palette[color][5],.95)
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
        show(f.warning,danger and c.aggroText~=false);f.danger=danger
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
BINDING_NAME_ECHOLEDGERQUICKBIND="Quick bind hotbars and class buttons"
function EchoLedgerOpenQuickBind()
    if shared.db and UI.quickBind then UI.quickBind() end
end
_G["BINDING_NAME_CLICK EchoLedgerNextEnemy:LeftButton"]="Nearest enemy if target is dead or missing"
function UI.nextKey()
    local key=CreateFrame("Button","EchoLedgerNextEnemy",UIParent,"SecureActionButtonTemplate")
    key:RegisterForClicks("AnyUp")
    key:SetAttribute("type","macro")
    key:SetAttribute("macrotext","/cleartarget [harm,dead]\n/targetenemy [noexists]")
end
local previousTarget,deadGUID,deadline,marked
function EchoLedgerTargetDied(guid,name)
    if UI.bossDeath then UI.bossDeath(guid,name) end
    local set=shared.db and shared.db.hud and shared.db.hud.nameplates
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
            tag:SetSize(64,18);tag:SetText(shared.mint.."NEXT >|r")
        end
        marked.nextTag:Show()
    end
end
function UI.drawPlates(now,collect)
    local set=shared.db.hud.nameplates
    epoch=epoch+1
    if (set.enabled or collect) and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        for u in pairs(shared.tokens) do
            local p=C_NamePlate.GetNamePlateForUnit(u)
            if not p or not p:IsVisible() or not UnitExists(u) then
                shared.tokens[u]=nil;shared.auraDirty[u]=nil
            else
                -- Pass the validated native frame to the aura sweep, even with custom bars off.
                shared.tokens[u]=collect and p or true
            end
            if set.enabled and shared.tokens[u] and not (UnitIsPlayer and UnitIsPlayer(u)) and (p.GetChildren or p.GetRegions) then
                local k,classification=category(u)
                local c=set[k]
                if c.enabled then
                    local f=live[p] or table.remove(pool) or build()
                    live[p]=f;f.plate=p
                    local ok,shown=pcall(draw,f,u,c,k,now,false,p,classification)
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
                draw(self.sample,nil,shared.db.hud.nameplates[k],k,GetTime(),true)
            end
        end)
    end
    local k=UI.platePick or 1
    local c=shared.db.hud.nameplates[k]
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

end)
