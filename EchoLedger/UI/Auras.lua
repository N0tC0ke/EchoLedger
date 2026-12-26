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
-- Geometry in Ranks.tga, in row-major order. Never infer an add from proximity.
UI.rankTypes={"boss","add","trash","rare","rareelite","elite","minor","danger"}
UI.rankNames={"Boss","Add","Trash","Rare","Rare elite","Elite","Minor","Overlevel"}
local glyphs={}
for i,key in ipairs(UI.rankTypes) do
    local x,y=(i-1)%4*.25,math.floor((i-1)/4)*.5
    glyphs[key]={x,x+.25,y,y+.5,key.."Color"}
end
function UI.enemyKind(u,rank,guid,demo,opts)
    if demo and UI.rankSample then return UI.rankSample end
    if rank=="worldboss" then return "boss" end
    if rank=="rare" or rank=="rareelite" then return rank end
    if not demo and guid and EchoLedgerCurrentFight then
        local fight=EchoLedgerCurrentFight()
        local r=fight and not fight.stop and fight.report
        if r and r.boss and r.active and not r.active.defeated then
            if guid==r.boss then return "boss" end
            if (opts.add or opts==shared.db.hud.rankHealth) and r.seen and r.seen[guid]==1 then return "add" end
        end
    end
    if rank=="elite" then return "elite" end
    if rank=="minus" or rank=="trivial" then return "minor" end
    if rank~="normal" then return end
    if opts.danger and not demo then
        local level,me=UnitLevel(u) or 0,UnitLevel("player") or 0
        if level<0 or me>0 and level-me>=opts.levelGap then return "danger" end
    end
    return "trash"
end
function UI.rankHealth(u,rank,guid,demo,c)
    -- Classify adds even when their tint is disabled so they keep the base bar.
    local kind=UI.enemyKind(u,rank,guid,demo,c)
    if kind and c[kind] then return c[kind.."Color"] end
end
function UI.rankIcon(f,kind,c,x,y,size,redraw)
    if not kind or not c[kind] then
        if f.rankKind then f.rankArt:Hide();f.rankKind=nil end
        return 0
    end
    if not f.rankArt then
        local art=f:CreateTexture(nil,"OVERLAY")
        art:SetTexture("Interface\\AddOns\\EchoLedger\\Ranks")
        f.rankArt=art
    end
    if redraw or f.rankKind~=kind then
        local art,g=f.rankArt,glyphs[kind]
        local tint=palette[c.mono and 18 or c[g[5]]] or palette[18]
        art:ClearAllPoints();art:SetPoint("TOPLEFT",x,y);art:SetSize(size,size)
        art:SetTexCoord(g[1],g[2],g[3],g[4])
        art:SetVertexColor(tint[3],tint[4],tint[5]);art:SetAlpha(c.opacity/100)
        art:Show();f.rankKind=kind
    end
    return size+c.gap
end
function UI.enemyLevel(unit,c,demo,short,header,target,knownRank,noTag)
    local rank=knownRank or (demo and "elite" or UI.classification(unit))
    local tag=noTag and "" or UI.rankLabel(rank,c,short)
    if header and rank=="normal" and c.level then tag="" end
    if not c.level and not target then return tag,rank end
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
-- Shared rendering for the preview, target strip, plates and native player buff skins.
function UI.priorityMatch(opts,name,id)
    if not opts.enabled or not name or #opts.rules==0 then return end
    local lower=name:lower()
    for i=1,math.min(12,#opts.rules) do
        local r=opts.rules[i]
        if r.id and r.id==id or r.name and (r.name==lower or r.partial and lower:find(r.name,1,true)) then
            return r,i
        end
    end
end
local function prioritySize(rule,base)
    return rule and clamp(tonumber(rule.size) or 40,16,64) or base
end
UI.prioritySize=prioritySize
function UI.priorityTime(rule,left)
    if not left or left<=0 then return "" end
    local mode=rule.timer or 1
    if mode==5 or mode==4 and left>(rule.warn or 5) then return "" end
    if mode==2 then return tostring(math.ceil(left)) end
    if mode==3 and left<10 then return ("%.1f"):format(left) end
    return left>=3600 and math.ceil(left/3600).."h" or clockText(left)
end
local function priorityPaint(box,rule,left,now)
    local fx=box.ledgerAuraFX
    if not rule then
        if fx then fx:Hide() end
        return
    end
    if not fx then
        fx=CreateFrame("Frame",nil,box);box.ledgerAuraFX=fx
        fx:SetAllPoints(box);fx:EnableMouse(false)
        fx.layers={}
        for i=1,3 do
            local ring=CreateFrame("Frame",nil,fx)
            fx.layers[i]=ring;ring:EnableMouse(false)
            local d=(i-1)*2
            ring:SetPoint("TOPLEFT",-d,d);ring:SetPoint("BOTTOMRIGHT",d,-d)
            for j=1,4 do
                local edge=ring:CreateTexture(nil,"OVERLAY");ring[j]=edge
                local a=j==1 and "TOPLEFT" or j==2 and "BOTTOMLEFT" or j==3 and "TOPLEFT" or "TOPRIGHT"
                edge:SetPoint(a)
                edge:SetPoint(j==1 and "TOPRIGHT" or j==3 and "BOTTOMLEFT" or "BOTTOMRIGHT")
                if j<=2 then edge:SetHeight(2) else edge:SetWidth(2) end
            end
        end
    end
    local color=palette[rule.tint or 3] or palette[3]
    if fx.tone~=color[2] then
        fx.tone=color[2]
        for _,ring in ipairs(fx.layers) do
            for j=1,4 do ring[j]:SetTexture(color[3],color[4],color[5],1) end
        end
    end
    local glow=rule.glow or 2
    local power=glow==1 and 0 or glow==3 and (.58+.40*math.sin(now*5)) or
        glow==4 and ((left and left>0 and left<=(rule.warn or 5)) and 1 or 0) or .76
    fx.layers[2]:SetAlpha(power*.58);fx.layers[3]:SetAlpha(power*.25)
    fx:Show()
end
UI.priorityPaint=priorityPaint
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
local function entry(f,c,i,good,icon,count,expires,now,u,index,id,name,rule)
    local list=good and f.benefits or f.slots
    local b=list[i]
    if not b then b=slot(f,i);list[i]=b end
    b.tipUnit=u;b.tipIndex=index;b.tipGood=good;b.tipID=id;b.tipName=name
    if not b.band then chip(b,c,good) end
    local side=prioritySize(rule,iconSide(c))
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
    if b.auraIcon~=icon then b.auraIcon=icon;b.icon:SetTexture(icon) end
    local left=expires and expires-now or 0
    priorityPaint(b,rule,left,now)
    local seconds=rule and UI.priorityTime(rule,left) or c.times and left>0 and (c.expire==0 or left<=c.expire) and clockText(left) or ""
    local stacks=c.stacks and count and count>1 and tostring(count) or ""
    if b.auraTime~=seconds then b.auraTime=seconds;b.time:SetText(seconds) end
    if b.auraStacks~=stacks then b.auraStacks=stacks;b.note:SetText(stacks) end
    if not b:IsShown() then b:Show() end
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
-- Store real aura indices for tooltips. Sort at most the visible slots and reuse their records.
-- Fixed session-only history, one entry per distinct observed effect.
UI.seenAuras={{},{}}
function UI.rememberAura(buff,name,id,icon,mine)
    if not name then return end
    local recent=UI.seenAuras[buff and 2 or 1]
    local row=recent[name]
    if not row then
        if #recent==64 then row=table.remove(recent,1);recent[row.name]=nil else row={} end
        row.name=name;row.mine=nil;recent[name]=row;recent[#recent+1]=row
    end
    row.id=id;row.icon=icon;row.mine=mine or row.mine
end
local function gather(f,u,c,now,limit,plate)
    local opts=shared.db.hud.debuffPriority
    local priority=limit>0 and opts.enabled and opts[plate and "plates" or "target"]
        and (not plate or opts.nearby or u=="target" or UnitIsUnit and UnitIsUnit(u,"target"))
    local rules=priority and (#opts.rules>0 or opts.only) and opts.rules
    local prioritize=not plate and c.sidePriority and not c.sideMine
    local mine=plate and c.mine or not plate and c.sideMine
    local pool=f.priorityPool or {}
    f.priorityPool=pool
    local used,weak,owned=0,nil,0
    for i=1,40 do
        local name,_,tex,count,_,duration,expires,owner,_,_,id=UnitDebuff(u,i)
        if not name then break end
        if liveEffect(expires,now) then
            if plate and c.weak and not weak then
                local element=name:match("^([%a]+) [Vv]ulnerability$")
                if element then
                    for _,school in ipairs(schools) do
                        if element==school then weak="Weak: "..school.." (debuff)";break end
                    end
                end
            end
            if limit>0 and (not plate or not c.timedOnly or expires and expires>now) then
                local own=ownEffect(owner)
                if u=="target" then UI.rememberAura(false,name,id,tex,own) end
                local rule,rank
                if rules and (own or not opts.personal) then rule,rank=UI.priorityMatch(opts,name,id) end
                local eligible=not mine or own or rank and opts.unknown and not owner
                if eligible and (rank or (not priority or not opts.only) and (not plate or not c.watchOnly or UI.watched[id])) then
                    local weight=rank or 99
                    local pos=used+1
                    while pos>1 and pool[pos-1].weight>weight do pos=pos-1 end
                    local drop=used+1
                    if used==limit then
                        drop=used
                        if prioritize and own and not rank then
                            while drop>0 and (pool[drop].own or pool[drop].weight<99) do drop=drop-1 end
                            if drop>0 then
                                local reuse=pool[drop]
                                for j=drop,used-1 do pool[j]=pool[j+1] end
                                pool[used]=reuse;drop=used;pos=used
                            end
                        end
                    end
                    if pos<=drop then
                        local a=pool[drop] or {}
                        for j=drop,pos+1,-1 do pool[j]=pool[j-1] end
                        pool[pos]=a
                        a.name,a.tex,a.count,a.expires,a.index,a.id,a.own=name,tex,count,expires,i,id,own
                        a.duration,a.weight,a.rule=duration,weight,rule
                        if own then owned=owned+1 end
                        used=drop
                    end
                end
            end
        end
        if used>=limit and not rules and (not prioritize or owned>=limit) and (not plate or not c.weak or weak) then break end
    end
    return pool,used,weak
end
do
local button,caption=shared.button,shared.caption
local panel
local function config()
    local h=(UI.combatDraft and UI.saved or shared.db).hud
    return panel.buff and h.buffPriority or h.debuffPriority
end
local changed
local function book(p)
    p.book={}
    if not GetNumSpellTabs or not GetSpellTabInfo or not GetSpellName then return end
    for tab=1,GetNumSpellTabs() do
        local _,_,offset,count=GetSpellTabInfo(tab)
        if offset and count then
            for i=offset+1,math.min(offset+count,1024) do
                local kind=BOOKTYPE_SPELL or "spell"
                local name=GetSpellName(i,kind)
                if name then
                    local link=GetSpellLink and GetSpellLink(i,kind)
                    p.book[name]={name=name,id=type(link)=="string" and tonumber(link:match("spell:(%d+)")) or nil,
                        icon=GetSpellTexture and GetSpellTexture(i,kind)}
                end
            end
        end
    end
end
local function scan()
    local p=panel
    if not p.book then book(p) end
    local q=(p.input:GetText() or ""):lower():gsub("%*$","")
    local found,seen={},{}
    local function offer(name,id,icon,origin,mine)
        if not name or #found>=120 then return end
        local key=id or name
        if seen[key] or origin=="Book" and seen[name] then return end
        local lower=name:lower()
        if q~="" and not lower:find(q,1,true) and not tostring(id or ""):find(q,1,true) then return end
        seen[key]=true;seen[name]=true
        found[#found+1]={effect=name,id=id,icon=icon,origin=origin,mine=mine}
    end
    local query=not p.buff and UnitDebuff or p.buff and UnitBuff
    local unit=p.buff and "player" or "target"
    if query then
        for i=1,40 do
            local name,_,tex,_,_,_,expires,owner,_,_,id=query(unit,i)
            if not name then break end
            if liveEffect(expires,GetTime()) then
                local mine=ownEffect(owner)
                offer(name,id,tex,mine and "Mine" or "Live",mine)
                UI.rememberAura(p.buff,name,id,tex,mine)
            end
        end
    end
    local recent=UI.seenAuras[p.buff and 2 or 1]
    for i=#recent,1,-1 do
        local a=recent[i]
        offer(a.name,a.id,a.icon,a.mine and "Yours" or "Seen",a.mine)
    end
    if q~="" then
        local id=tonumber(q)
        if id and id>0 and id<2147483648 and id==math.floor(id) then
            local name,_,icon=GetSpellInfo(id)
            offer(name,id,icon,"ID")
        end
        local bookRows={}
        for name,a in pairs(p.book or {}) do
            if name:lower():find(q,1,true) or tostring(a.id or ""):find(q,1,true) then bookRows[#bookRows+1]=name end
        end
        table.sort(bookRows)
        for _,name in ipairs(bookRows) do local a=p.book[name];offer(name,a.id,a.icon,"Book") end
    end
    local n=#found
    p.found=found;p.offset=math.min(p.offset,math.max(0,n-12))
    for i,b in ipairs(p.live) do
        local a=found[i+p.offset]
        if a then
            b.id=a.id;b.effect=a.effect;b.mine=a.mine;b.art=a.icon
            b.icon:SetTexture(UI.auraArt(a.icon,a.id,a.effect))
            caption(b,(a.mine and shared.mint or "|cffe4f2ff")..a.effect,a.effect)
            b.origin:SetText((a.mine and shared.mint or muted)..a.origin)
            b:Show()
        else b:Hide() end
    end
    p.count:SetText(n==0 and muted.."No matches. Enter a name or ID." or gold..(p.buff and "Buffs" or "Debuffs").."   "..(p.offset+1).."-"..math.min(n,p.offset+12).." / "..n)
    p.dirty=nil
end
local glows={"Off","Steady","Pulse","Expiring"}
local timers={"Smart","Seconds","Tenths","Last seconds","Hidden"}
local function preview(p)
    local r=config().rules[p.selected]
    show(p.sample,r~=nil)
    for _,b in ipairs(p.styleButtons) do show(b,r~=nil) end
    p.previewTitle:SetText(r and (r.id and GetSpellInfo(r.id) or r.label) or "Select a rule")
    if not r then return end
    local d=prioritySize(r)
    p.sample:SetSize(d,d)
    local tex=r.icon
    if r.id then tex=select(3,GetSpellInfo(r.id)) or tex end
    if not tex then
        for _,a in ipairs(p.found or {}) do
            if a.effect:lower()==r.name or r.partial and r.name and a.effect:lower():find(r.name,1,true) then tex=a.icon;break end
        end
    end
    p.art:SetTexture(tex or "Interface\\Icons\\Spell_Frost_FrostBrand")
    local tone=palette[r.tint or 3]
    local values={d.." px",tone[2]..tone[1],glows[r.glow or 2],timers[r.timer or 1],(r.warn or 5).."s"}
    for i,v in ipairs(values) do caption(p.styleButtons[i],v) end
    p.start=GetTime()
end
local function stylePanel(p)
    local button=shared.button
    rect(p,625,35,226,427,.035,.075,.11,.99)
    text(p,634,47,208,"CENTER"):SetText(shared.mint.."STYLE   /   LIVE PREVIEW")
    p.previewTitle=text(p,632,74,212,"CENTER")
    local sample=CreateFrame("Frame",nil,p);p.sample=sample
    sample:SetPoint("CENTER",p,"TOPLEFT",738,-148)
    p.art=fill(sample,1,1,1,1)
    p.time=text(sample,0,0,68,"CENTER")
    p.time:ClearAllPoints();p.time:SetPoint("BOTTOM",0,1)
    p.styleButtons={}
    for i,def in ipairs({{"Size","size",40,16,64,2},{"Color","tint",3,1,#palette,1},
        {"Glow","glow",2,1,#glows,1},{"Timer","timer",1,1,#timers,1},{"Warning","warn",5,1,15,1}}) do
        local y=201+(i-1)*38
        text(p,636,y+2,74):SetText(muted..def[1])
        local function shift(delta)
            local r=config().rules[p.selected]
            if not r then return end
            UI.remember()
            local value=(r[def[2]] or def[3])+delta*def[6]
            if i==1 or i==5 then value=clamp(value,def[4],def[5])
            else value=(value-1)%def[5]+1 end
            r[def[2]]=value;changed()
        end
        local b=button(p,708,y,132,function(_,mouse) shift(mouse=="RightButton" and -1 or 1) end)
        p.styleButtons[i]=b;UI.chromeFill(b,"control");b.keepColor=true
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d) shift(d>0 and 1 or -1) end)
    end
    text(p,631,396,212,"CENTER"):SetText(muted.."Scroll or click to adjust")
    local reset=button(p,652,427,170,function()
        local r=config().rules[p.selected]
        if not r then return end
        UI.remember()
        r.size=nil;r.tint=nil;r.glow=nil;r.timer=nil;r.warn=nil;changed()
    end)
    p.styleButtons[6]=reset;caption(reset,"Reset this style")
    p:SetScript("OnUpdate",function(self,dt)
        self.elapsed=(self.elapsed or 0)+dt
        if self.elapsed<.06 then return end
        self.elapsed=0
        local now=GetTime()
        if self.dirty and now>=(self.nextScan or 0) then
            self.nextScan=now+.2;scan()
        end
        local rule=config().rules[self.selected]
        if rule then
            local left=10-(now-(self.start or now))%10
            priorityPaint(sample,rule,left,now)
            self.time:SetText((left<=(rule.warn or 5) and "|cffff8866" or "|cffffffff")..UI.priorityTime(rule,left))
        end
    end)
end

local function redraw()
    local p=panel
    local c=config()
    p.selected=clamp(p.selected or 1,1,math.max(1,#c.rules))
    preview(p)
    caption(p.enemy,(not p.buff and shared.mint or muted).."Enemy debuffs")
    caption(p.player,(p.buff and shared.mint or muted).."My buffs")
    show(p.frost,not p.buff);show(p.buffHint,p.buff)
    for key,b in pairs(p.switches) do
        show(b,not p.buff or key=="enabled")
        caption(b,(c[key] and shared.mint or muted)..b.title..(c[key] and "  On" or "  Off"),b.title,b.help)
    end
    for i,b in ipairs(p.rules) do
        local r=c.rules[i]
        show(b,r~=nil)
        if r then
            local name=r.id and GetSpellInfo(r.id)
            local art=r.icon
            if r.id then art=select(3,GetSpellInfo(r.id)) or art end
            if not art then
                for _,a in ipairs(p.found or {}) do
                    if a.effect:lower()==r.name or r.partial and r.name and a.effect:lower():find(r.name,1,true) then art=a.icon;break end
                end
            end
            b.icon:SetTexture(art or "Interface\\Icons\\INV_Misc_QuestionMark")
            UI.chrome(b.bg,i==p.selected and "selected" or "control")
            b.name:SetText((palette[r.tint or 3] or palette[3])[2]..i.."|r  "..(r.id and ((name or "Spell").." #"..r.id) or r.label))
            show(b.up,i>1);show(b.down,i<#c.rules)
        end
    end
    p.empty:SetText(#c.rules==0 and muted.."Type to search or click an effect." or "")
    p.footer:SetText(p.notice or (UI.saved and not UI.combatDraft and "Previewing changes. Apply in the editor to keep them." or "Saved for this character. First match wins."))
end
changed=function()
    local t=UI.widgets and UI.widgets.target
    if t and t.side then t.side.due=nil end
    panel.notice=nil;UI.aurasDirty=true;UI.playerAuraChanged=true
    redraw()
end
local function add(value,icon)
    local c=config()
    local label=(value or ""):match("^%s*(.-)%s*$")
    local partial=label:sub(-1)=="*"
    local key=partial and label:sub(1,-2) or label
    local id=tonumber(key)
    local errorText
    if key=="" or key:find("[|%c*]") or id and (id<1 or id>2147483647 or id~=math.floor(id)) then
        errorText="Enter a spell name, positive spell ID or text followed by *."
    elseif #c.rules>=12 then errorText="All 12 priorities are in use. Remove a rule first."
    else
        for _,r in ipairs(c.rules) do
            if id and r.id==id or not id and r.label:lower()==label:lower() then errorText="Already in your list." end
        end
    end
    if errorText then panel.notice=gold..errorText;redraw();return end
    UI.remember()
    c.rules[#c.rules+1]={label=label,id=id,name=not id and key:lower() or nil,partial=partial}
    local r=c.rules[#c.rules]
    if type(icon)=="string" or type(icon)=="number" then r.icon=icon end
    r.tint=panel.buff and 1 or 3
    panel.selected=#c.rules
    c.enabled=true
    panel.input:SetText("");panel.input:ClearFocus();changed()
end
function UI.openPriority(buff)
    if not panel then
        local p=CreateFrame("Frame","EchoLedgerDebuffPriority",UIParent)
        panel=p;UI.priorityPanel=p
        p:SetSize(866,518);p:SetPoint("CENTER");p:SetFrameStrata("FULLSCREEN_DIALOG")
        p:SetScale(math.min(1,UIParent:GetWidth()/886,UIParent:GetHeight()/534))
        p:EnableMouse(true);p:SetMovable(true);p:SetClampedToScreen(true);p:RegisterForDrag("LeftButton")
        p:SetScript("OnDragStart",function(self) self:StartMoving() end)
        p:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerDebuffPriority") end
        UI.chromeFill(p,"panel")
        text(p,14,9,130):SetText(shared.mint.."PRIORITY")
        p.enemy=button(p,143,5,170,function() UI.openPriority(false) end)
        p.player=button(p,319,5,149,function() UI.openPriority(true) end)
        fill(p.enemy,.05,.11,.16);fill(p.player,.05,.11,.16)
        p.buffHint=text(p,172,36,438)
        p.buffHint:SetText(muted.."Largest icons shrink to fit your player buff box.")
        caption(button(p,783,5,68,function() p:Hide() end),"Done")
        p.switches={};p.rules={};p.live={}
        local opts={{"enabled","Priority","Enable your custom list."},{"target","Target","Target health frame."},
            {"plates","Plates","Selected enemy debuffs."},{"nearby","Nearby","Also prioritize other visible plates."},
            {"only","Listed only","Hide effects outside this list."},{"personal","My casts","Only prioritize your own effects."},
            {"unknown","No caster","Allow listed effects without a caster through the Mine filter."}}
        for i,opt in ipairs(opts) do
            local k=opt[1]
            local b=button(p,14+(i-1)%4*151,33+math.floor((i-1)/4)*25,146,function()
                UI.remember();local c=config();c[k]=not c[k];changed()
            end)
            p.switches[k]=b;b.title=opt[2];b.help=opt[3];fill(b,.05,.11,.16)
        end
        p.frost=button(p,467,58,146,function() add("Frostbrand*") end)
        caption(p.frost,gold.."+ Frostbrand")
        local input=CreateFrame("EditBox",nil,p);p.input=input
        input:SetSize(259,23);input:SetPoint("TOPLEFT",14,-89)
        input:SetTextInsets(6,5,0,0);input:SetFontObject(GameFontHighlight);input:SetMaxLetters(80);input:SetAutoFocus(false)
        fill(input,.07,.14,.19)
        input:SetScript("OnTextChanged",function() p.offset=0;p.dirty=true end)
        input:SetScript("OnTabPressed",function()
            scan();local first=p.found[1]
            if first then input:SetText(first.effect);input:HighlightText() end
        end)
        local function submit() add(input:GetText()) end
        input:SetScript("OnEnterPressed",submit)
        input:SetScript("OnEscapePressed",function() input:ClearFocus() end)
        caption(button(p,277,89,61,submit),shared.mint.."+ Add")
        text(p,14,118,328):SetText(muted.."Name, ID or text*   /   Tab to fill")
        text(p,352,92,266):SetText(muted.."Click name / right-click ID")
        p.count=text(p,352,118,262);p.empty=text(p,14,150,328)
        for i=1,12 do
            local b=CreateFrame("Button",nil,p);p.rules[i]=b
            b:SetScript("OnClick",function() p.selected=i;redraw() end)
            b:SetSize(324,23);b:SetPoint("TOPLEFT",14,-146-(i-1)*25);b.bg=fill(b,.045,.086,.125)
            b.icon=rect(b,2,2,19,19,1,1,1);b.icon:SetDrawLayer("ARTWORK")
            b.name=text(b,25,3,204)
            local function move(d)
                local a=config().rules
                if not a[i] or d~=0 and not a[i+d] then return end
                UI.remember()
                if d==0 then table.remove(a,i) else a[i],a[i+d]=a[i+d],a[i] end
                p.selected=i+d;changed()
            end
            b.up=button(b,232,0,28,function() move(-1) end);caption(b.up,"^","Move up")
            b.down=button(b,262,0,28,function() move(1) end);caption(b.down,"v","Move down")
            caption(button(b,292,0,28,function() move(0) end),"|cffff9077X","Remove")
        end
        for i=1,12 do
            local b=button(p,352,146+(i-1)*25,260,function(self,mouse)
                add(mouse=="RightButton" and self.id and tostring(self.id) or self.effect,self.art)
            end)
            p.live[i]=b;b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b.icon=rect(b,1,1,20,20,1,1,1);b.icon:SetDrawLayer("ARTWORK")
            b.label:ClearAllPoints();b.label:SetPoint("LEFT",25,0);b.label:SetWidth(178);b.origin=text(b,203,2,54,"RIGHT")
            b:SetScript("OnEnter",function(self)
                UI.hover(self,true)
                if UI.tips("editor") then
                    GameTooltip:SetOwner(self,"ANCHOR_RIGHT");UI.spellTip(self.id,self.effect);GameTooltip:Show()
                end
            end)
        end
        text(p,14,452,600):SetText(muted.."Mine = active   /   Yours = recent   /   Book = spell suggestion")
        p.footer=text(p,14,486,490)
        caption(button(p,510,482,103,function() p.offset=0;scan() end),"Refresh")
        stylePanel(p)
        p:EnableMouseWheel(true)
        p:SetScript("OnMouseWheel",function(self,d) self.offset=math.max(0,self.offset-d*4);scan() end)
        p:SetScript("OnHide",function()
            input:ClearFocus();p.book=nil
            if GameTooltip then
                for _,b in ipairs(p.live) do UI.clearHelp(b) end
            end
        end)
    end
    panel.buff=buff==true;panel.selected=1
    panel.input:SetText("");panel.input:ClearFocus()
    panel.offset=0;panel.notice=nil;panel:Show()
    scan();redraw()
end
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
        local pool,used
        local base=size
        if not demo and UnitDebuff then
            pool,used=gather(side,"target",c,now,c.sideCount,false)
            for i=1,used do size=math.max(size,prioritySize(pool[i].rule,base)) end
        end
        local below=c.debuffBelow~=false
        local gap=below and style.gap or 3
        local pitch=size+gap
        local rows=math.max(1,math.floor((f.baseHeight+gap)/pitch))
        local cols=math.max(1,math.floor((f:GetWidth()+gap)/pitch))
        local reverse=below and style.debuffFlow==2
        local function add(name,icon,count,expires,index,id,duration,rule)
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
            b.priorityRule=rule
            local size=prioritySize(rule,base)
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
        elseif pool then
            for i=1,used do
                local a=pool[i]
                add(a.name,a.tex,a.count,a.expires,a.index,a.id,a.duration,a.rule)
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
        priorityPaint(b,b.priorityRule,left,now)
        local seconds=b.priorityRule and UI.priorityTime(b.priorityRule,left) or c.sideTimers and style.timers and left>0 and (left>=3600 and math.ceil(left/3600).."h" or clockText(left)) or ""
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
local function row(f,c,list,n,y,w,start,total,side)
    local pitch=side+c.gap
    total=total or n
    for i,b in ipairs(list) do
        if i>n then b:Hide()
        else
            local index=(start or 0)+i
            local x=(w-total*pitch+c.gap)/2+(c.flow==2 and total-index or index-1)*pitch+(side-b.side)/2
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
            for i=1,40 do
                local name,_,tex,count,_,_,expires,_,_,_,id=UnitBuff(u,i)
                if not name then break end
                if liveEffect(expires,now) and (not c.timedOnly or expires and expires>now) then
                    good=good+1;entry(f,c,good,true,UI.auraArt(tex,id,name),count,expires,now,u,i,id,name)
                    if good>=maxGood then break end
                end
            end
        end
        if maxBad>0 or c.weak then
            local pool
            pool,bad,weak=gather(f,u,c,now,maxBad,true)
            for i=1,bad do
                local a=pool[i]
                entry(f,c,i,false,UI.auraArt(a.tex,a.id,a.name),a.count,a.expires,now,u,a.index,a.id,a.name,a.rule)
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
    local plate
    if (c.attach or f.token) and not (UI.saved or UI.unlocked) then
        plate=f.nativePlate or (C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(u))
        if not plate and u=="target" then plate=UI.targetPlate end
    end
    local custom=not demo and plate and UI.plateAnchor(plate)
    local target=UI.widgets.target
    local paired=u=="target" and not f.token and not demo and not UI.saved and not UI.unlocked
        and target and target.cfg and active(target.cfg) and target.badgeText and target.badgeText~=""
    local label=(custom or f.plateDemo or paired) and "" or UI.enemyLevel(u,c,demo)
    local info=c.weak and weak or ""
    local compact=c.iconMode==1
    local count=compact and good+bad or math.max(good,bad)
    local side=iconSide(c)
    for i=1,bad do side=math.max(side,f.slots[i].side) end
    local w=math.max(label~="" and 132 or 0,info~="" and 156 or 0,6+count*(side+c.gap)-c.gap)
    local first,n,second,m=f.benefits,good,f.slots,bad
    if c.badFirst then first,n,second,m=second,m,first,n end
    local y=row(f,c,first,n,3,w,0,compact and count,side)
    y=math.max(y,row(f,c,second,m,compact and 3 or y,w,compact and n or 0,compact and count,side))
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
    if plate then
        local yOffset=c.yOffset+(custom and custom.config.fontSize+4+custom.config.nameGap+custom.config.frameSize or 0)
        if ProjectEbonhold and ProjectEbonhold.IsChampionPlate and ProjectEbonhold.IsChampionPlate(plate) then yOffset=yOffset+24 end
        local host=custom or plate
        if not f.token or f.auraHost~=host or f.auraOffset~=yOffset then
            f:ClearAllPoints();f:SetPoint("BOTTOM",host,"TOP",0,yOffset);f.onPlate=true
            if f.token then f.auraHost=host;f.auraOffset=yOffset end
        end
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
