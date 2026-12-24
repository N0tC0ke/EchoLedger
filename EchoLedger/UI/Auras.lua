EchoLedgerModule("Auras", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local place=shared.place
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local active=shared.active
local slot=shared.slot
local clockText=shared.clockText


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
function EchoLedgerIsBoss(name)
    return name and UI.bossNames and UI.bossNames[name]
end
function UI.classification(u)
    if UnitIsPlayer and UnitIsPlayer(u) then return end
    if UI.bossNames and UI.bossNames[UnitName(u)] then return "worldboss" end
    return UnitClassification and UnitClassification(u)
end
function UI.rankLabel(rank,c,short)
    if not c.rank or not ranks[rank] or not (rankTint[rank] or c.commonRanks) then return "" end
    return (rankTint[rank] or muted)..(short and rank=="rareelite" and "Rare+" or ranks[rank]).."|r"
end
function UI.enemyLevel(unit,c,demo,short,header,target)
    local rank=demo and "elite" or UI.classification(unit)
    local tag=UI.rankLabel(rank,c,short)
    if header and rank=="normal" and c.level then tag="" end
    if not c.level and not target then return tag end
    local me=UnitLevel("player") or 0
    local level=demo and me+3 or UnitLevel(unit) or 0
    local diff=level-me
    local danger=target and target.danger and (rank=="worldboss" or level<0 or me>0 and diff>=target.dangerGap)
    local warning=danger and "|cffffffff! |r" or ""
    if not c.level then return warning..tag,rank,danger end
    local s=level<0 and "Lv ??" or level==0 and "" or (short and "" or "Lv ")..level
    if not short and c.delta and level>0 and me>0 and diff~=0 then s=s..string.format(" (%+d)",diff) end
    local tint=(level<0 or diff>=(target and target.dangerGap or 3)) and "|cffff786b" or diff>0 and gold or diff<0 and shared.mint or "|cffffffff"
    if s=="" then return warning..tag,rank,danger end
    if danger then tint="|cffffffff" end
    return warning..tint..s.."|r"..(tag~="" and " "..tag or ""),rank,danger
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
local function entry(f,c,i,good,icon,count,expires,now,u,index,id,name)
    local list=good and f.benefits or f.slots
    local b=list[i]
    if not b then b=slot(f,i);list[i]=b end
    b.tipUnit=u;b.tipIndex=index;b.tipGood=good;b.tipID=id;b.tipName=name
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
-- Pool a separate target strip. Only refresh aura data on changes or the
-- fallback interval, and keep countdowns independent of the nameplate filter.
local function ownEffect(owner)
    return owner=="player" or owner=="pet" or owner=="vehicle"
        or (owner and UnitIsUnit and (UnitIsUnit(owner,"player") or UnitIsUnit(owner,"pet")))
end
local function liveEffect(expires,now)
    return not expires or expires==0 or expires>now
end
function UI.targetDebuffs(f,c,now,demo,hostile)
    local side=f.side
    if not c.sideDebuffs or not hostile then
        if side:IsShown() then side:Hide() end
        side.due=nil;return
    end
    local guid=demo and "demo" or UnitGUID("target")
    if side.guid~=guid or not side.due or now>=side.due then
        side.guid=guid;side.due=now+.5
        local n,size=0,c.sideSize
        local style=shared.db.hud.auraStyle
        local below=c.debuffBelow~=false
        local gap=below and style.gap or 3
        local pitch=size+gap
        local rows=math.max(1,math.floor((f.baseHeight+gap)/pitch))
        local cols=math.max(1,math.floor((f:GetWidth()+gap)/pitch))
        local reverse=below and style.debuffFlow==2
        local function add(name,icon,count,expires,index,id,duration)
            n=n+1
            local b=side.slots[n]
            if not b then
                b=slot(side,n);side.slots[n]=b
                b.note:SetJustifyH("RIGHT")
                b.art=b.icon;b.duration=b.time;b.stack=b.note
                b.source=b;b.box=b;b.spec={kind="debuff"};b.edge={}
                UI.auraEdges(b,b)
                b.plate=rect(b,0,0,1,12,.012,.026,.045,.87);b.plate:SetDrawLayer("ARTWORK")
                b.progress=rect(b,0,0,1,2,1,.25,.28,.98);b.progress:SetDrawLayer("OVERLAY")
                b.progress:ClearAllPoints();b.progress:SetPoint("BOTTOMLEFT");b.progress:Hide()
                UI.fonts[b.note]=nil;UI.fonts[b.time]=nil
            end
            local x=below and (n-1)%cols or math.floor((n-1)/rows)
            local y=below and math.floor((n-1)/cols) or (n-1)%rows
            local point=reverse and "TOPRIGHT" or "TOPLEFT"
            x=x*pitch*(reverse and -1 or 1);y=-y*pitch
            if b.x~=x or b.y~=y or b.anchor~=point then
                b.x=x;b.y=y;b.anchor=point
                b:ClearAllPoints();b:SetPoint(point,side,point,x,y)
            end
            if b.size~=size or b.style~=style.style or b.zoom~=style.zoom or b.fontSize~=style.size then
                b.size=size;b.style=style.style;b.zoom=style.zoom;b.fontSize=style.size
                b:SetSize(size,size);UI.styleTargetAura(b)
            end
            b.span=duration
            b.tipUnit="target";b.tipIndex=index;b.tipName=name;b.tipID=id;b.expires=expires
            b.icon:SetTexture(UI.auraArt(icon,id,name))
            b.note:SetText(style.stacks and count and count>1 and tostring(count) or "")
            if b.note.SetTextColor then b.note:SetTextColor(1,.81,.39) end
            b:Show()
        end
        if demo then
            for i,id in ipairs({8050,8056,8042,324}) do
                local name,_,tex=GetSpellInfo(id)
                add(name,tex,i,now+i*4,i,id,20)
                if n>=c.sideCount then break end
            end
        elseif UnitDebuff then
            -- Retain native order and tooltip indices. On overflow, displace
            -- the last outside effect before dropping one of our own.
            side.pool=side.pool or {}
            local pool,used,mine=side.pool,0,0
            local prioritize=c.sidePriority and not c.sideMine
            for i=1,40 do
                local name,_,tex,count,_,duration,expires,owner,_,_,id=UnitDebuff("target",i)
                if not name then break end
                local own=ownEffect(owner)
                if liveEffect(expires,now) and (own or not c.sideMine) and (own or used<c.sideCount) then
                    if used==c.sideCount then
                        local last=used
                        while pool[last].own do last=last-1 end
                        local reuse=pool[last]
                        for j=last,used-1 do pool[j]=pool[j+1] end
                        pool[used]=reuse
                    else used=used+1 end
                    local a=pool[used] or {}
                    pool[used]=a;a.duration=duration
                    a.name,a.tex,a.count,a.expires,a.index,a.id,a.own=name,tex,count,expires,i,id,own
                    if own then mine=mine+1 end
                    if used==c.sideCount and (not prioritize or mine==used) then break end
                end
            end
            for i=1,used do
                local a=pool[i]
                add(a.name,a.tex,a.count,a.expires,a.index,a.id,a.duration)
                if a.expires and a.expires>now then side.due=math.min(side.due,a.expires) end
            end
        end
        for i=n+1,#side.slots do side.slots[i]:Hide() end
        if n>0 and below then
            local width=math.min(n,cols)*pitch-gap
            local height=math.ceil(n/cols)*pitch-gap
            local anchor=reverse and "TOPRIGHT" or "TOPLEFT"
            if side.width~=width or side.height~=height or side.anchor~=anchor then
                side.width=width;side.height=height;side.anchor=anchor
                side:SetSize(width,height);side:ClearAllPoints()
                side:SetPoint(anchor,f,reverse and "BOTTOMRIGHT" or "BOTTOMLEFT",0,-4)
            end
        elseif n>0 then
            side.anchor=nil
            local width=math.ceil(n/rows)*(size+3)-3
            local height=math.min(rows,n)*(size+3)-3
            side:SetSize(width,height);side:ClearAllPoints()
            local right=f.GetRight and f:GetRight()
            local flip=right and (right+width+4)*f:GetEffectiveScale()>UIParent:GetWidth()*UIParent:GetEffectiveScale()
            side:SetPoint(flip and "TOPRIGHT" or "TOPLEFT",f,flip and "TOPLEFT" or "TOPRIGHT",flip and -4 or 4,-math.floor((f.baseHeight-height)/2))
        end
        side.count=n;show(side,n>0)
    end
    for i=1,side.count do
        local b=side.slots[i]
        local style=shared.db.hud.auraStyle
        local left=b.expires and b.expires-now or 0
        local seconds=c.sideTimers and style.timers and left>0 and (left>=3600 and math.ceil(left/3600).."h" or clockText(left)) or ""
        if b.lastSeconds~=seconds then
            b.lastSeconds=seconds;b.time:SetText(seconds);show(b.plate,seconds~="")
            if b.time.SetTextColor then
                if left<=5 then b.time:SetTextColor(1,.45,.4) else b.time:SetTextColor(1,1,1) end
            end
        end
        local line=style.line and left>0 and b.span and b.span>0
        if b.lineVisible~=line then b.lineVisible=line;show(b.progress,line) end
        if line then b.progress:SetWidth(math.max(1,b.size*math.min(1,left/b.span))) end
    end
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
                    good=good+1;entry(f,c,good,true,UI.auraArt(tex,id,name),count,expires,now,u,i,id,name)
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
                if bad<maxBad and liveEffect(expires,now) and (not c.timedOnly or expires and expires>now) and (not c.watchOnly or UI.watched[id])
                    and (not c.mine or ownEffect(owner)) then
                    bad=bad+1;entry(f,c,bad,false,UI.auraArt(tex,id,name),count,expires,now,u,i,id,name)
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
    local target=UI.widgets.target
    local paired=u=="target" and not f.token and not demo and not UI.saved and not UI.unlocked
        and target and target.cfg and active(target.cfg) and target.badgeText and target.badgeText~=""
    local label=(custom or f.plateDemo or paired) and "" or UI.enemyLevel(u,c,demo)
    local info=c.weak and weak or ""
    local compact=c.iconMode==1
    local count=compact and good+bad or math.max(good,bad)
    local w=math.max(label~="" and 132 or 0,info~="" and 156 or 0,6+count*(iconSide(c)+c.gap)-c.gap)
    local first,n,second,m=f.benefits,good,f.slots,bad
    if c.badFirst then first,n,second,m=second,m,first,n end
    local y=row(f,c,first,n,3,w,0,compact and count)
    y=math.max(y,row(f,c,second,m,compact and 3 or y,w,compact and n or 0,compact and count))
    if y==3 and label=="" and info=="" then f.info:Hide();f.weak:Hide();f:Hide();return end
    if not f.token and not f.plateDemo then
        local bare=not not (paired and info=="" and shared.db.hud.surfaces.plates.preset==1)
        if f.bare~=bare then show(f.bg,not bare);f.bare=bare end
        if f.trim and f.bareTrim~=bare then
            f.bareTrim=bare
            local edge=not bare and shared.db.hud.surfaces.plates.preset==1 and shared.db.hud.edge and not UI.minimal(c)
            for _,line in ipairs(f.trim) do show(line,edge) end
        end
    end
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
    local function add(icon,left,count,key,cooldown,id,name,up,casting,index)
        if used>=c.limit then return end
        used=used+1
        local b=f.slots[used]
        b.tipID=id;b.tipName=name;b.tipIndex=index;b.tipUnit=index and "player";b.tipGood=true
        b.icon:SetTexture(UI.auraArt(icon,id,name))
        b.time:SetText(casting and ("%.1f"):format(left) or up and shared.mint.."UP" or clockText(left))
        b.note:SetText(casting and "C" or count and count>1 and tostring(count) or "")
        if not b.castLine then
            b.castLine=rect(b,0,0,1,2,.29,1,.82,1);b.castLine:SetDrawLayer("OVERLAY")
        end
        show(b.castLine,casting)
        if casting then b.castLine:SetWidth(math.max(1,c.size*(1-left/casting))) end
        UI.cooldownIcon(b,now,cooldown and left or 0,cooldown)
        b:SetAlpha(not cooldown and shared.db.hud.animations and left>0 and left<=shared.db.hud.warning and .76+.24*math.cos(now*shared.db.hud.pulseSpeed) or 1)
        if not casting and not demo and not UI.saved and f.key=="alerts" and shared.db.hud.sound and left>0 and left<=shared.db.hud.warning and b.warned~=key then
            b.warned=key
            if now>(UI.beep or 0) and PlaySound then PlaySound("igQuestLogOpen");UI.beep=now+1 end
        end
        b:Show()
    end
    if demo then
        local samples=shared.rogue and {5277,13877,13750,14278,1752,53} or shared.shaman and {324,8050,17364,16166,403,8004} or UI.classSpec[3]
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
                if name~=castName and (shared.db.hud.filter==2 or UI.watched[id] or UI.watchNames[name]) and duration and duration>0 and expires and expires>now then
                    add(icon,(expires or 0)-now,count,(id or name)..":"..(expires or 0),nil,id,name,nil,nil,i)
                    seen[name]=true;if id then seen[id]=true end
                end
            end
        end
        if c.totems and shared.shaman and GetTotemInfo then
            for i=1,4 do
                local has,name,start,duration,icon=GetTotemInfo(i)
                if has and duration>0 then add(icon,start+duration-now,1,"totem"..i..":"..start,nil,nil,name,true) end
            end
        end
        if c.cooldowns then
            for _,id in ipairs(shared.db.hud.watch) do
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
            add(UI.proc.icon,0,UI.proc.count,"proc",nil,nil,UI.proc.name)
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

shared.timerUpdate=timerUpdate
end)
