EchoLedgerModule("Trees", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local number=shared.number
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local panelFont=shared.panelFont

-- Talent and Soul Ash trees use client rank handlers. Marks are per-character.
function UI.initTrees()
    local frames,binding={},nil
    local passiveKey="passives"
    local poolNames={ash="Soul Ash",shard="Shards",essence="Essence",artisan="Artisan"}
    local function at(o,p,x,y,w,h)
        o:ClearAllPoints();o:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);o:SetSize(w,h)
    end
    local function bridge()
        local st=ProjectEbonhold and ProjectEbonhold.SkillTree
        return st and st.RebuildBridge
    end
    local function passiveSource()
        local state=EbonAPI and EbonAPI.State
        local load=state and state.GetLoadout and state.GetLoadout()
        local br=bridge()
        local ranks=load and load.nodes
        if br and br.ValidatedRanks then ranks=br.ValidatedRanks() or ranks end
        local ct=ProjectEbonhold and ProjectEbonhold.ClassTree
        local ash=state and state.GetAsh and state.GetAsh()
        return ranks,ct and ct.loaded and ct.owned or nil,ash and tonumber(ash.spendable)
    end
    local function add(f,n)
        f.all[#f.all+1]=n;f.byId[n.id]=n
        n.parents={}
        if n.x<f.x1 then f.x1=n.x end
        if n.x>f.x2 then f.x2=n.x end
        if n.y<f.y1 then f.y1=n.y end
        if n.y>f.y2 then f.y2=n.y end
    end
    local function indexPassives(f)
        local data=TalentDatabase and TalentDatabase[0]
        if not data or not data.nodes then return end
        f.source=data;f.hubs=data.classHubs or {};f.bins={}
        local class=select(2,UnitClass("player"))
        for id,hub in pairs(f.hubs) do
            if hub.token==class then f.classId=id end
        end
        for _,raw in ipairs(data.nodes) do
            if raw.id and raw.x and raw.y and raw.spells then
                local n={id=raw.id,raw=raw,x=raw.x,y=-raw.y,spell=raw.spells[1]}
                add(f,n)
                local x,y=math.floor(n.x/300),math.floor(n.y/300)
                local col=f.bins[x] or {};f.bins[x]=col
                local bin=col[y] or {};col[y]=bin;bin[#bin+1]=n
            end
        end
        for _,edge in ipairs(data.links or {}) do
            local parent,child=f.byId[edge[1]],f.byId[edge[2]]
            if parent and child then child.parents[#child.parents+1]=parent end
        end
    end
    local function passiveName(n)
        if not n.name then
            local title=n.raw.title
            local lang=ProjectEbonhold and ProjectEbonhold.L
            n.name=(title and lang and lang[title]) or title or (n.spell and GetSpellInfo(n.spell)) or ("Node "..n.id)
        end
        return n.name
    end
    local function updatePassive(f,n)
        local raw=n.raw
        local ranks=f.ranks
        if raw.classId then ranks=f.owned end
        local value=ranks and (ranks[n.id] or ranks[tostring(n.id)])
        n.rank=ranks and (value==true and 1 or tonumber(value) or 0) or nil
        n.limit=#raw.spells
        if raw.infinite then
            local tiers=ProjectEbonhold and ProjectEbonhold.SkillTree and ProjectEbonhold.SkillTree.InfiniteTiers
            n.limit=tiers and tiers.MaxRank and tiers.MaxRank(n.id) or nil
        end
        local spell=raw.spells[math.min(#raw.spells,math.max(1,n.rank or 0))]
        if spell~=n.spell then n.icon=nil;n.spell=spell end
        if not n.icon and n.spell then n.icon=select(3,GetSpellInfo(n.spell)) end
        passiveName(n)
    end
    -- Only applied points in earlier rows count toward this tier.
    local function tierProgress(f,tab,cells)
        local data=f.tabs[tab]
        data.depth=1;data.open=1;data.spent=0;data.learned=0;data.available=0;data.maxed=0
        local spent={}
        for _,n in pairs(cells) do
            data.depth=math.max(data.depth,n.y)
            spent[n.y]=(spent[n.y] or 0)+(n.rank or 0)
            if (n.rank or 0)>0 then data.learned=data.learned+1 end
            if n.rank and n.rank==n.limit then data.maxed=data.maxed+1 end
        end
        data.gaps={}
        for tier=1,data.depth do
            local gap=math.max(0,5*(tier-1)-data.spent)
            data.gaps[tier]=gap
            if gap==0 then data.open=tier end
            data.spent=data.spent+(spent[tier] or 0)
        end
        data.nextGap=data.gaps[data.open+1]
        for _,n in pairs(cells) do
            local p=n.parents[1]
            n.gap=data.gaps[n.y]
            n.needs=p and (p.rank or 0)<(p.limit or 1) or false
            n.unlocked=n.gap==0 and not n.needs
            if n.unlocked and n.rank and n.limit and n.rank<n.limit then data.available=data.available+1 end
        end
    end
    local function tierState(n)
        if n.gap>0 then return gold..n.gap.." more above" end
        if n.needs then return gold.."Requires full rank" end
        if n.limit and n.rank==n.limit then return shared.mint.."Fully learned" end
        return shared.mint..((n.rank or 0)>0 and "Rank available" or "Unlocked")
    end
    local function readTalents(f)
        f.tabs={};f.group=GetActiveTalentGroup and GetActiveTalentGroup() or 1
        f.points=GetUnspentTalentPoints and GetUnspentTalentPoints(false,false,f.group)
        f.tiers=1
        for tab=1,GetNumTalentTabs and GetNumTalentTabs() or 0 do
            local name,icon,points=GetTalentTabInfo(tab,false,false,f.group)
            local cells={}
            f.tabs[tab]={name=name or ("Tree "..tab),points=points,icon=icon}
            for i=1,GetNumTalents(tab) or 0 do
                local label,art,tier,col,rank,limit=GetTalentInfo(tab,i,false,false,f.group)
                if label and tier and col then
                    local n={id=tab*1000+i,tab=tab,index=i,name=label,icon=art,rank=rank,limit=limit,x=col,y=tier}
                    add(f,n);cells[tier*10+col]=n;f.tiers=math.max(f.tiers,tier)
                end
            end
            if GetTalentPrereqs then
                for _,n in pairs(cells) do
                    local row,col=GetTalentPrereqs(tab,n.index,false,false,f.group)
                    if row and col then n.parents[1]=cells[row*10+col] end
                end
            end
            tierProgress(f,tab,cells)
        end
        if not f.tab or not f.tabs[f.tab] then
            f.tab=1
            for i,v in ipairs(f.tabs) do if (v.points or 0)>(f.tabs[f.tab].points or 0) then f.tab=i end end
        end
    end
    -- Rank tables may be changed in place. Compare only allocated entries while open.
    local function changed(snapshot,src)
        if not src then return snapshot~=nil end
        if not snapshot then return true end
        for id,value in pairs(src) do if snapshot[id]~=value then return true end end
        for id in pairs(snapshot) do if src[id]==nil then return true end end
        return false
    end
    local function snapshot(src)
        if not src then return end
        local copy={}
        for id,value in pairs(src) do copy[id]=value end
        return copy
    end
    local function reload(f)
        if f.pass then
            local ranks,owned,points=passiveSource()
            f.ranks,f.owned,f.points=snapshot(ranks),snapshot(owned),points
            f.dirty=nil;f.results=nil
            local data=TalentDatabase and TalentDatabase[0]
            if data and f.source==data and f.sourceNodes==data.nodes then return end
            f.source=data;f.sourceNodes=data and data.nodes
            f.hubs=nil;f.bins=nil;f.classId=nil
        end
        local id=f.selected and f.selected.id
        f.x1,f.x2,f.y1,f.y2=0,0,0,0
        f.all={};f.byId={}
        if f.pass then
            indexPassives(f)
        else readTalents(f) end
        f.selected=id and f.byId[id] or nil;f.dirty=nil;f.results=nil
    end
    local function matches(f,n,c)
        if not f.pass and n.tab~=f.tab then return false end
        if f.filter==3 and not c.marks[n.id] then return false end
        if f.filter==2 then
            if f.pass then updatePassive(f,n) end
            if not n.rank or n.rank==0 then return false end
        end
        if f.query=="" then return true end
        if not n.search then
            local s=f.pass and passiveName(n) or n.name
            if f.pass then
                local hub=f.hubs[n.raw.classId]
                s=s.." "..n.id.." "..(hub and hub.name or "").." "..(n.raw.currency or "")
            end
            n.search=s:lower()
        end
        return n.search:find(f.query,1,true)~=nil
    end
    local function rankText(n)
        return (n.rank==nil and "?" or n.rank).."/"..(n.limit or "+")
    end
    local function color(c,n)
        if c.marks[n.id] then return palette[c.pinTint-1] or palette[3] end
        if not n.rank or n.rank==0 then return palette[c.emptyTint-1] or palette[17] end
        if n.limit and n.rank>=n.limit then return palette[c.fullTint-1] or palette[6] end
        return palette[c.learnedTint-1] or palette[1]
    end
    local function nodeTooltip(self)
        local f,n=self.host,self.node
        if not n or not UI.tips(f.key) then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        if f.pass and n.spell then UI.spellTip(n.spell,n.name)
        elseif not f.pass and GameTooltip.SetTalent then
            GameTooltip:SetTalent(n.tab,n.index,false,false,f.group,false)
        else GameTooltip:SetText(n.name) end
        GameTooltip:AddLine("Learned   "..rankText(n),.5,.9,.82)
        if not f.pass then
            GameTooltip:AddLine("Tier "..n.y.."   "..tierState(n),.82,.9,1)
            local p=n.parents[1]
            if n.needs then GameTooltip:AddLine("Requires "..p.name.."  "..rankText(p),1,.8,.42,true) end
        end
        GameTooltip:AddLine(self.host.pass and "Select to inspect. Right-click to pin." or "Left-click adds a rank. Right-click removes one. Shift-click inspects. Shift-right-click pins.",.72,.84,.96)
        GameTooltip:Show()
    end
    local function other(f)
        return f.pass and "talents" or passiveKey
    end
    local function mark(f,n)
        if not n then return end
        UI.remember()
        local marks=shared.db.hud[f.key].marks
        marks[n.id]=not marks[n.id] or nil
        f.results=nil;UI.paintTree(f.key)
    end
    local function pick(f,n)
        if f.selected==n and not f.dirty then return end
        local old=f.selected
        f.selected=n;UI.paintTree(f.key,"selection",old)
    end
    local function refund(f,n)
        if not n or n.rank<1 then return say("No rank to remove.") end
        local api=ProjectEbonhold
        local route=api and api.CS and api.CS.REQUEST_APPLY_TALENT_PLAN
        if not (route and api.sendToServer and GetTalentLink) then return say("Talent refunds unavailable.") end
        if locked() or (UnitAffectingCombat and UnitAffectingCombat("player")) or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return say("Refund outside combat while alive.") end
        if f.waitUntil and GetTime()<f.waitUntil then return say("Waiting for the previous change.") end
        local g=f.group
        if (GetActiveTalentGroup and GetActiveTalentGroup() or 1)~=g or f.dirty or
            (api.TalentFrame and api.TalentFrame.IsShown and api.TalentFrame.IsShown()) or
            (GetGroupPreviewTalentPointsSpent and GetGroupPreviewTalentPointsSpent(false,g)~=0) then
            f.dirty=true;return say("Close other talent previews and wait for refresh.")
        end
        local name,_,_,_,rank=GetTalentInfo(n.tab,n.index,false,false,g)
        local link=GetTalentLink(n.tab,n.index,false,false,g)
        local id=link and link:match("talent:(%d+)")
        if not id or rank~=n.rank or name~=n.name then f.dirty=true;return say("Rank changed. Try again.") end
        for _,other in ipairs(f.all) do
            if other.tab==n.tab and other~=n and other.rank>0 then
                if other.parents[1]==n then return say("Required by "..other.name..".") end
                if other.y>n.y then
                    local above=0
                    for _,a in ipairs(f.all) do if a.tab==n.tab and a.y<other.y then above=above+a.rank end end
                    if above-1<(other.y-1)*5 then return say("Required for tier "..other.y.." by "..other.name..".") end
                end
            end
        end
        f.quote=nil;f.dialog:Hide();f.adding=nil;f.waitUntil=GetTime()+5;f.refund={node=n,rank=rank}
        api.sendToServer(route,id..":"..(rank-1))
    end
    local spend
    local function nodeButton(f)
        local b=CreateFrame("Button",nil,f.canvas)
        b.host=f;b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b.rim=fill(b,.18,.28,.37)
        b.bg=rect(b,2,2,24,24,.025,.048,.077);b.bg:SetDrawLayer("BORDER")
        b.icon=rect(b,2,2,24,24,1,1,1);b.icon:SetDrawLayer("ARTWORK")
        if b.icon.SetTexCoord then b.icon:SetTexCoord(.07,.93,.07,.93) end
        b.name=text(b,0,0,100);b.rank=text(b,0,0,32,"CENTER")
        UI.fonts[b.name]=nil;UI.fonts[b.rank]=nil
        b.band=rect(b,0,0,32,14,.01,.025,.045,.93);b.band:SetDrawLayer("ARTWORK",1)
        b:SetScript("OnEnter",function(self) UI.hover(self,true);nodeTooltip(self) end)
        b:SetScript("OnLeave",UI.leaveButton)
        b:SetScript("OnClick",function(self,mouse)
            if f.moved then f.moved=nil;return end
            if mouse=="RightButton" then
                if f.pass or (IsShiftKeyDown and IsShiftKeyDown()) then mark(f,self.node) else refund(f,self.node) end
            else
                local n=self.node
                local direct=mouse=="LeftButton" and not f.pass and not f.dirty and n and n.unlocked
                    and n.rank<n.limit and (f.points or 0)>0 and not (GetCursorInfo and GetCursorInfo())
                    and not (IsShiftKeyDown and IsShiftKeyDown()) and not (IsControlKeyDown and IsControlKeyDown())
                    and not (IsAltKeyDown and IsAltKeyDown())
                pick(f,n)
                if direct and f.selected==n then spend(f,false,true) end
            end
        end)
        b:SetScript("OnMouseDown",f.down);b:SetScript("OnMouseUp",f.up)
        UI.highlight(b)
        return b
    end
    local function outline(f,b,c)
        if not b then return end
        local n=b.node
        local col=color(c,n)
        local alpha=(n==f.selected or n.rank and n.rank>0 or c.marks[n.id]) and 1 or n.unlocked and .78 or .32
        if n==f.selected then b.rim:SetTexture(1,1,1) else b.rim:SetTexture(col[3],col[4],col[5],alpha) end
        if n==f.selected then b.bg:SetTexture(.065,.19,.25,1)
        elseif n.rank and n.rank>0 then b.bg:SetTexture(.04,.115,.14,1)
        elseif n.unlocked then b.bg:SetTexture(.055,.095,.135,1)
        else b.bg:SetTexture(.025,.048,.077,1) end
    end
    local function showNode(f,n,x,y,size,w,card)
        local c=shared.db.hud[f.key]
        if f.pass then updatePassive(f,n) end
        f.used=f.used+1
        local b=f.buttons[f.used] or nodeButton(f);f.buttons[f.used]=b
        b.node=n;f.visible[n.id]=b;b.x=x;b.y=y
        local width=w or card or size
        at(b,f.canvas,x-(card or size)/2,y-size/2,width,size)
        local col=color(c,n)
        outline(f,b,c)
        local inset=2
        b.bg:SetSize(width-4,size-4)
        at(b.icon,b,inset,inset,size-2*inset,size-2*inset)
        b.icon:SetTexture(n.icon or "Interface\\Icons\\INV_Misc_Book_09")
        local dim=c.dim and n.rank==0 and not c.marks[n.id]
        b.icon:SetAlpha(dim and (f.pass and .54 or n.unlocked and .92 or .34) or 1)
        b.name:SetAlpha(dim and not f.pass and not n.unlocked and .57 or 1)
        if not f.pass then
            if b.icon.SetDesaturated then b.icon:SetDesaturated(dim and not n.unlocked or false) end
            if not b.learned then
                b.learned=rect(b,0,0,1,1,1,1,1)
                b.learned:SetDrawLayer("OVERLAY")
                b.pips={}
                b.check=rect(b,0,0,12,12,1,1,1);b.check:SetDrawLayer("OVERLAY")
                b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            end
            local taken=(n.rank or 0)>0
            local full=taken and n.rank==n.limit
            show(b.check,full and size>=26)
            at(b.check,b,size-14,0,15,15)
            for i=1,math.min(5,n.limit or 0) do
                local pip=b.pips[i]
                if not pip then
                    pip=rect(b,0,0,1,1,1,1,1);pip:SetDrawLayer("OVERLAY");b.pips[i]=pip
                end
                local stride=(width-2)/n.limit
                at(pip,b,1+(i-1)*stride,size-3,math.max(1,stride-1),3)
                pip:SetTexture(col[3],col[4],col[5],(n.rank or 0)>=i and 1 or .16)
                show(pip,c.ranks and n.limit<=5)
            end
            for i=(n.limit or 0)+1,#b.pips do b.pips[i]:Hide() end
            show(b.learned,c.ranks and taken and (n.limit or 0)>5)
            if c.ranks and (n.rank or 0)>0 then
                at(b.learned,b,1,size-2,(width-2)*n.rank/math.max(1,n.limit or 1),2)
                b.learned:SetTexture(col[3],col[4],col[5],1)
            end
        end
        local label=w or card or f.pass and c.labels and size>=28
        show(b.name,label)
        if b.name.SetWordWrap then b.name:SetWordWrap(card and size>=30 or false) end
        if card then
            at(b.name,b,size+2,1,width-size-5,size-2)
            b.name:SetJustifyH("LEFT")
            panelFont(b.name,c,math.min(c.fontSize,size>=34 and 12 or 10),false)
            b.name:SetText(UI.textTint(c.ink,"|cffe3edff")..n.name)
        elseif label then
            local room=w and (width-size-67) or (f.pass and size+10 or f.canvas:GetWidth()/4-6)
            at(b.name,b,w and size+4 or (size-room)/2,w and (size-18)/2 or size,room,18)
            b.name:SetJustifyH(w and "LEFT" or "CENTER")
            panelFont(b.name,c,w and c.fontSize or 10,true)
            b.name:SetText(UI.textTint(c.ink,"|cffe3edff")..n.name)
        end
        local showRank=c.ranks and (w or card or size>=23)
        show(b.rank,showRank);show(b.band,showRank and not w)
        if showRank then
            at(b.rank,b,w and width-60 or 0,w and (size-16)/2 or size-15,w and 55 or size,16)
            at(b.band,b,1,size-15,size-2,14)
            panelFont(b.rank,c,w and c.fontSize or clamp(math.floor(size*.4),9,12),true)
            local str=rankText(n)
            b.rank:SetText(col[2]..((f.pass and not w and #str*6>size) and (n.rank or "?") or str))
            if not f.pass and not w then
                at(b.rank,b,0,size-17,size,15)
                at(b.band,b,1,size-17,size-2,14)
            end
        end
        b:Show()
    end
    local function links(f,c)
        local used=0
        local function segment(x,y,w,h,t,a)
            used=used+1
            local bar=f.lines[used]
            if not bar then
                bar=rect(f.canvas,0,0,1,1,1,1,1);bar:SetDrawLayer("BORDER");f.lines[used]=bar
            end
            at(bar,f.canvas,x,y,math.max(w,1),math.max(h,1))
            bar:SetTexture(t[3],t[4],t[5],a);bar:Show()
        end
        if c.links and not f.list then
            for _,b in pairs(f.visible) do
                for _,p in ipairs(b.node.parents) do
                    local a=f.visible[p.id]
                    if a then
                        local hot=f.selected==p or f.selected==b.node
                        local t=hot and palette[3] or palette[c.linkTint-1] or f.tone
                        local alpha=hot and 1 or p.rank and p.rank>0 and .85 or .27
                        if not f.pass and not hot then
                            if b.node.needs then alpha=.19
                            elseif b.node.unlocked then t=palette[c.linkTint-1] or color(c,p);alpha=1 end
                        end
                        local mid=(a.y+b.y)*.5
                        local x=math.min(a.x,b.x)
                        local dy=math.abs(a.y-b.y)
                        if a.y~=b.y then
                            segment(a.x-1,math.min(a.y,mid),2,dy/2+1,t,alpha)
                            segment(b.x-1,math.min(b.y,mid),2,dy/2+1,t,alpha)
                        end
                        if a.x~=b.x then segment(x,mid-1,math.abs(a.x-b.x),2,t,alpha) end
                    end
                end
            end
        end
        for i=used+1,(f.lineCount or 0) do f.lines[i]:Hide() end
        f.lineCount=used
    end
    local function drawTiers(f,c,w,h)
        local data=f.tabs[f.tab]
        local rail=f.rail
        if not data or f.list then rail:Hide();return end
        rail:Show()
        local pitch=(h-27)/data.depth
        local tone=f.tone
        local function tint(bar,alpha)
            bar:SetTexture(tone[3],tone[4],tone[5],alpha)
        end
        local step=data.open
        local finish=27+pitch*step
        local nextText=data.nextGap and (data.nextGap.." to tier "..(step+1)) or "All tiers open"
        rail.label:SetWidth(w-14)
        rail.label:SetText(tone[2].."Tier "..step.."/"..data.depth.."|r   "..gold..data.spent.." spent|r   "..nextText)
        at(rail.bg,rail,0,0,w,24)
        at(rail.line,rail,11,27+pitch/2,2,math.max(1,pitch*(data.depth-1)))
        local length=pitch*(step-1+(data.nextGap and clamp(1-data.nextGap/5,0,1) or 0))
        at(rail.progress,rail,11,27+pitch/2,2,math.max(1,length));tint(rail.progress,.95)
        at(rail.cut,rail,23,finish-2,w-24,2);tint(rail.cut,.94)
        at(rail.shade,rail,24,finish,w-24,math.max(1,h-finish));show(rail.shade,step<data.depth)
        for i=1,data.depth do
            local row=rail.rows[i]
            if not row then
                row={bg=rect(rail,0,0,1,1,0,0,0),num=text(rail,0,0,22,"CENTER")}
                rail.rows[i]=row;UI.fonts[row.num]=nil
                row.bg:SetDrawLayer("ARTWORK")
            end
            local y=27+(i-.5)*pitch
            at(row.bg,rail,1,y-9,22,18)
            at(row.num,rail,1,y-9,22,18)
            panelFont(row.num,c,11,false)
            if i==step then tint(row.bg,1)
            elseif i<step then row.bg:SetTexture(.04,.16,.19,1)
            else row.bg:SetTexture(.052,.073,.10,1) end
            row.num:SetText((i==step and "|cff02111c" or i<step and tone[2] or muted)..i)
            row.bg:Show();row.num:Show()
        end
        for i=data.depth+1,#rail.rows do rail.rows[i].bg:Hide();rail.rows[i].num:Hide() end
        return pitch
    end
    local function drawMap(f,c,w,h)
        local space=c.labels and 16 or 0
        if f.pass then
            local z=c.zoom/100
            f.z=z
            local size=clamp(math.floor(math.min(c.icon*z,56*z-space)),14,66)
            local cx,cy=f.cx,f.cy
            local dx,dy=(w-size)/2/z,(h-size-space)/2/z
            local top=math.floor((cy-dy)/300)
            local bottom=math.floor((cy+dy)/300)
            for x=math.floor((cx-dx)/300),math.floor((cx+dx)/300) do
                local col=f.bins and f.bins[x]
                if col then
                    for y=top,bottom do
                        local bin=col[y]
                        if bin then
                            for _,n in ipairs(bin) do
                                if math.abs(n.x-cx)<=dx and math.abs(n.y-cy)<=dy and f.used<384 then
                                    showNode(f,n,(n.x-cx)*z+w/2,(n.y-cy)*z+(h-space)/2,size)
                                end
                            end
                        end
                    end
                end
            end
        else
            local pitch=drawTiers(f,c,w,h)
            if not pitch then return end
            local grid=w-28
            local card=c.cards~=false and math.floor(grid/4)-6 or nil
            local size=clamp(math.floor(c.icon*c.zoom/85),15,math.floor(pitch-4))
            if card then size=math.min(size,card-46) end
            for _,n in ipairs(f.all) do
                if n.tab==f.tab then
                    showNode(f,n,28+(n.x-.5)*grid/4,27+(n.y-.5)*pitch,size,nil,card)
                end
            end
        end
    end
    local function drawList(f,c,w,h)
        if not f.results then
            local result={}
            for _,n in ipairs(f.all) do if matches(f,n,c) then result[#result+1]=n end end
            f.results=result
        end
        local ncol=math.max(1,math.floor(w/264))
        local size=clamp(math.floor(c.icon*c.zoom/85),26,60)
        local rows=math.max(1,math.floor((h+c.gap)/(size+c.gap)))
        local per=rows*ncol
        local stride=(w+c.gap)/ncol
        f.pages=math.max(1,math.ceil(#f.results/per));f.page=clamp(f.page,1,f.pages)
        local start=(f.page-1)*per
        for i=1,math.min(per,#f.results-start) do
            showNode(f,f.results[start+i],size/2+((i-1)%ncol)*stride,size/2+math.floor((i-1)/ncol)*(size+c.gap),size,stride-c.gap)
        end
    end
    local scanner
    local function describeNode(f,n)
        if n.description and n.describedRank==n.rank then return n.description end
        scanner=scanner or CreateFrame("GameTooltip","EchoLedgerTreeScan",UIParent,"GameTooltipTemplate")
        local tip=scanner
        if not tip.NumLines or not tip.SetOwner then return "" end
        tip:SetOwner(UIParent,"ANCHOR_NONE");tip:ClearLines()
        local ok
        if not f.pass and tip.SetTalent then
            ok=pcall(tip.SetTalent,tip,n.tab,n.index,false,false,f.group,false)
        elseif f.pass and n.spell then
            ok=pcall(tip.SetSpellByID or tip.SetHyperlink,tip,tip.SetSpellByID and n.spell or "spell:"..n.spell)
        end
        local lines={}
        if ok then
            for i=2,math.min(12,tip:NumLines()) do
                local left=_G["EchoLedgerTreeScanTextLeft"..i]
                local s=left and left:IsShown() and left:GetText()
                if s and s~="" then lines[#lines+1]=s end
            end
        end
        tip:Hide()
        n.describedRank=n.rank
        n.description=table.concat(lines,"  "):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
        return n.description
    end
    local function detail(f,c,n)
        local d=f.detail
        local hint=not n and "Select a node" or n.limit and n.rank and n.rank>=n.limit and "Max rank"
            or not f.pass and not n.unlocked and (n.gap>0 and "Tier locked" or "Prerequisite")
            or not f.pass and f.points==0 and "No points" or nil
        local action=c.details and d.game or f.buy
        caption(action,hint and muted..hint or shared.mint.."Buy rank")
        if action.Enable and action.Disable then
            if hint then action:Disable() else action:Enable() end
        end
        if not c.details then d:Hide();return end
        d:Show()
        local fields={}
        local function line(s) fields[#fields+1]=s end
        if n then
            if f.pass then updatePassive(f,n) end
            d.icon:SetTexture(n.icon or "Interface\\Icons\\INV_Misc_Book_09")
            d.title:SetText(UI.textTint(c.ink,"|cffeaf6ff")..n.name)
            line(color(c,n)[2].."Rank   "..rankText(n))
            if f.pass then
                local raw=n.raw
                local hub=f.hubs[raw.classId]
                line(muted..(hub and hub.name or raw.infinite and "Endless" or raw.permanent and "Permanent" or "Soul Tree").."   #"..n.id)
                local br=bridge()
                local btn=br and br.NodeButton and br.NodeButton(n.id)
                if n.rank and (not n.limit or n.rank<n.limit) then
                    local cost
                    if btn and br.Cost then
                        local ok,result=pcall(br.Cost,btn,n.rank+1)
                        if ok then cost=result end
                    end
                    if not cost and not raw.infinite and raw.soulPointsCosts then cost=raw.soulPointsCosts[n.rank+1] end
                    if cost then line(gold..number(cost).." "..(poolNames[raw.currency] or "Ash")) end
                end
                if raw.isStart then line(shared.mint.."Starting node") end
                if not n.rank then line(gold.."Rank not synced") end
            else
                line(muted..f.tabs[n.tab].name.."   /   Tier "..n.y)
                line(tierState(n))
                if n.rank and n.limit and n.rank>0 and n.rank<n.limit then line(shared.mint..(n.limit-n.rank).." more to max") end
            end
            if #n.parents>0 then
                line(f.pass and muted.."Connected from" or muted.."Requires full rank")
                for i,p in ipairs(n.parents) do
                    if i>3 then break end
                    if f.pass then updatePassive(f,p) end
                    line(f.pass and ((p.rank and p.rank>0 and shared.mint or muted)..p.name) or (n.needs and gold or shared.mint)..rankText(p).."  "..p.name)
                end
            end
            caption(d.pin,c.marks[n.id] and gold.."Unpin" or "Pin node")
        else
            local tab=f.tabs and f.tabs[f.tab]
            d.title:SetText(muted..(tab and tab.name or "Select a node"))
            if tab then
                line(gold..(tab.points or 0).." points spent")
                line(shared.mint..tab.learned.." taken   "..gold..tab.maxed.." max")
                line(f.tone[2]..tab.available.." open to rank")
                line(muted.."Left-click adds a rank.")
                line(muted.."Shift-click to inspect.")
            end
            line(f.pass and "Right-click to pin." or "Right-click removes a rank.")
        end
        local y=60+math.min(#fields,8)*17
        local room=d:GetHeight()-y-64
        show(d.body,n and room>=36)
        if n and room>=36 then
            at(d.body,d,8,y,166,room)
            panelFont(d.body,c,c.fontSize,true)
            UI.references(d,f.key,c,UI.textTint(c.ink,"|cffe3edff")..describeNode(f,n))
        elseif d.refs then d.refs:Hide()
        end
        show(d.icon,n);show(d.pin,n);show(d.locate,n)
        for i,t in ipairs(d.lines) do t:SetText(fields[i] or "") end
    end
    local function home(f,own)
        local hub=own and f.hubs and f.hubs[f.classId]
        f.cx=hub and hub.x or -30;f.cy=hub and -hub.y or 0
    end
    local function resetFilter(f)
        f.filter=1;f.query="";f.page=1;f.results=nil
        if f.search:GetText()~="" then f.clearing=true;f.search:SetText("");f.clearing=nil end
        f.search:ClearFocus()
    end
    local function locate(f)
        local n=f.selected
        if not n then return end
        UI.remember()
        shared.db.hud[f.key].view=1
        if f.pass then f.cx=n.x;f.cy=n.y else f.tab=n.tab end
        resetFilter(f);UI.paintTree(f.key)
    end
    local function navigate(f,d)
        if f.list then f.page=(f.page-1+d)%f.pages+1
        else
            local c=shared.db.hud[f.key];c.zoom=clamp(c.zoom+d*5,50,175)
        end
        UI.paintTree(f.key)
    end
    function UI.paintTree(key,setting,old)
        local f=frames[key]
        if not f or not f:IsShown() then return end
        if setting=="selection" and not f.dirty then
            local c=shared.db.hud[key]
            if old then outline(f,f.visible[old.id],c) end
            outline(f,f.visible[f.selected.id],c)
            links(f,c);detail(f,c,f.selected)
            return
        end
        if f.dirty then reload(f) end
        local c=shared.db.hud[key]
        if setting=="view" then resetFilter(f) end
        if not f.drag then f.tone=UI.sheetStyle(f,c) end
        local previous=f.used or 0
        local w,h=c.width-(c.details and 218 or 26),c.height-160
        at(f.canvas,f,13,113,w,h)
        at(f.detail,f,c.width-195,113,182,h)
        f.used=0;f.visible={}
        f.list=c.view==2 or f.query~="" or f.filter~=1
        if f.list and f.rail then f.rail:Hide() end
        if f.list then drawList(f,c,w,h) else drawMap(f,c,w,h) end
        for i=f.used+1,previous do f.buttons[i]:Hide();f.buttons[i].node=nil end
        links(f,c)
        if f.drag then return end
        local current=f.tabs and f.tabs[f.tab]
        f.title:SetText(f.tone[2]..(f.pass and "SOUL ASH" or current and current.name:upper() or "TALENTS").."   "..gold..(f.points and number(f.points) or "–")..(f.pass and " ash" or " free"))
        for i,b in ipairs(f.tabsUI) do
            local data=f.tabs and f.tabs[i]
            if f.pass then
                caption(b,({"Center","My class","My nodes"})[i])
            elseif data then
                local on=i==f.tab
                b.tabBg:SetTexture(on and f.tone[3]*.28 or .046,on and f.tone[4]*.29 or .093,on and f.tone[5]*.32 or .132,1)
                b.emblem:SetTexture(data.icon or "Interface\\Icons\\INV_Misc_Book_09");b.emblem:SetAlpha(on and 1 or .64)
                caption(b,(on and "|cffffffff" or muted)..data.name)
                b.spent:SetText((on and gold or muted)..data.spent)
            end
            show(b,f.pass or data);show(b.line,not f.pass and i==f.tab)
            local width=(c.width-32)/3
            at(b,f,13+(i-1)*(width+3),41,width,25);b.label:SetWidth(width)
            if b.emblem then
                at(b.label,b,31,3,width-65,18);at(b.spent,b,width-32,3,30,18)
                panelFont(b.label,c,width<195 and 12 or 14,false)
            end
            b.line:SetWidth(width);b.line:SetTexture(f.tone[3],f.tone[4],f.tone[5])
        end
        caption(f.view,f.list and "Show tree" or "List")
        caption(f.filterButton,({"All nodes","Learned","Pinned"})[f.filter])
        caption(f.prev,f.list and "<" or "-");caption(f.next,f.list and ">" or "+")
        f.count:SetText(f.list and (f.page.." / "..f.pages) or c.zoom.."%")
        f.search:SetWidth(c.width-312);f.field:SetWidth(c.width-274);show(f.prompt,f.query=="")
        show(f.buy,not c.details)
        f.hint:ClearAllPoints();f.hint:SetPoint("BOTTOMLEFT",c.details and 14 or 127,12)
        f.hint:SetWidth(c.width-(c.details and 191 or 304))
        f.hint:SetText(f.list and (#f.results.." nodes   /   Select, then Locate") or
            (f.pass and "Drag to pan   /   Wheel to zoom   /   Right-click to pin" or current and (shared.mint..current.learned.." taken    "..gold..current.maxed.." maxed    "..muted.."Dim = locked") or ""))
        show(f.empty,f.used==0)
        f.empty:SetText(#f.all==0 and "Open Native to load the tree." or f.list and "No matching nodes" or "Drag the map or click Center.")
        detail(f,c,f.selected)
        local panel=UI[key.."Menu"];if panel and panel:IsShown() and not f.drag then panel:paint() end
    end
    -- Only stage a rank after a second, explicit click. Never apply a shared draft.
    local function blocked()
        return locked() or (UnitAffectingCombat and UnitAffectingCombat("player"))
            or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player"))
            or (UnitCastingInfo and UnitCastingInfo("player"))
            or (UnitChannelInfo and UnitChannelInfo("player"))
    end
    local function quoteTalent(f,n)
        local g=f.group
        if not n.unlocked then return nil,"Check tier and prerequisite ranks." end
        if not (AddPreviewTalentPoints and GetGroupPreviewTalentPointsSpent and LearnPreviewTalents and ResetGroupPreviewTalentPoints) then
            return nil,"Talent preview is unavailable."
        end
        local tf=ProjectEbonhold and ProjectEbonhold.TalentFrame
        if tf and tf.IsShown and tf.IsShown() then return nil,"Close the original talent planner first." end
        if (GetActiveTalentGroup and GetActiveTalentGroup() or 1)~=g or GetGroupPreviewTalentPointsSpent(false,g)~=0 then
            return nil,"Spec changed or another talent preview is pending."
        end
        local name,_,_,_,rank,cap=GetTalentInfo(n.tab,n.index,false,false,g)
        if name~=n.name or rank~=n.rank or not cap or rank>=cap then return nil,"Rank changed or already maxed." end
        if (GetUnspentTalentPoints(false,false,g) or 0)<1 then return nil,"No free talent points." end
        return {price=1,currency="talent point",group=g}
    end
    local function buyTalent(q,n)
        local g=q.group
        AddPreviewTalentPoints(n.tab,n.index,1,false,g)
        local _,_,_,_,rank,_,_,_,preview=GetTalentInfo(n.tab,n.index,false,false,g)
        local count=GetGroupPreviewTalentPointsSpent(false,g)
        if count~=1 or rank~=q.rank or preview~=rank+1 then
            if count==1 then ResetGroupPreviewTalentPoints(false,g) end
            return false,"Talent refused. Check tier and prerequisites."
        end
        LearnPreviewTalents(false)
        return true
    end
    local function quotePassive(f,n)
        local br=bridge()
        local st=ProjectEbonhold and ProjectEbonhold.SkillTree
        local ct=ProjectEbonhold and ProjectEbonhold.ClassTree
        if not (br and br.NodeButton and br.ValidatedRanks and br.Rank and br.Currency and br.Pool
            and br.Cost and st.RefreshTree and ValidateAndSendLoadout) then return nil,"Ebonhold spending controls unavailable." end
        if skillTreeFrame and skillTreeFrame:IsVisible() then return nil,"Close the original passive tree first." end
        if not skillTreeBottomBar then
            -- The client builds its rank handlers in a deferred coroutine on first use.
            -- Run that initializer without showing the journal or changing its tabs.
            local init=skillTreeFrame and skillTreeFrame:GetScript("OnShow")
            if not init then return nil,"Passive controls unavailable." end
            if not f.initializing then f.initializing=true;init(skillTreeFrame) end
            f.loadingId=n.id;f.loadingUntil=GetTime()+15
            caption(f.buy,"Loading...");caption(f.detail.game,"Loading...")
            return nil,"Loading passive controls..."
        end
        if IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then return nil,"Release modifier keys to buy one rank." end
        if ValidateAndSendLoadoutSentAt and GetTime()-ValidateAndSendLoadoutSentAt<5 then return nil,"Waiting for the previous purchase." end
        local btn=br.NodeButton(n.id)
        local base=br.ValidatedRanks()
        if not btn or not base or not btn:GetScript("OnClick") or not n.rank then return nil,"Waiting for passive data." end
        if btn.isMultipleChoice then return nil,"This node requires a choice in the native tree." end
        if ct and ct.HasPending and ct.HasPending() then return nil,"Resolve pending class changes first." end
        for _,node in ipairs(f.all) do
            if not node.raw.classId and br.Rank(node.id)~=(base[node.id] or 0) then
                return nil,"Resolve pending passive changes first."
            end
        end
        if btn.classId then
            if not ct or not ct.loaded or ct.Has(n.id) then return nil,"Class node unavailable or already learned." end
        elseif (base[n.id] or 0)~=n.rank then return nil,"Rank changed. Reselect this node." end
        st.RefreshTree()
        if btn.state~="ready" or btn.infiniteBlock then
            return nil,btn.state=="nopoints" and "Insufficient currency or class level." or "Locked or maxed. Check prerequisites."
        end
        local currency=btn.classId and "ash" or br.Currency(btn)
        local cost=br.Cost(btn,n.rank+1)
        if not cost or cost<0 or cost>(br.Pool(currency) or -1) then return nil,"Insufficient currency." end
        return {price=cost,currency=poolNames[currency] or currency,btn=btn}
    end
    local function buyPassive(q,n)
        local br=bridge()
        local ct=ProjectEbonhold.ClassTree
        local btn=q.btn
        local click=btn:GetScript("OnClick")
        click(btn,"LeftButton")
        if btn.classId then
            if not ct.pending[n.id] then return false,"Class node refused." end
        elseif br.Rank(n.id)~=q.rank+1 then return false,"Passive rank refused." end
        if not ValidateAndSendLoadout() then
            if not btn.classId and br.Rank(n.id)==q.rank+1 then click(btn,"RightButton") end
            return false,"Apply unavailable. Waiting for the server."
        end
        return true
    end
    spend=function(f,confirm,direct)
        local n=f.selected
        local old=f.quote
        if f.loadingId then return end
        f.quote=nil;f.dialog:Hide()
        if not f:IsShown() or not n then return say("Select a node first.") end
        if blocked() then return say("Finish combat or casting before spending.") end
        if f.waitUntil and GetTime()<f.waitUntil then return say("Waiting for the previous purchase.") end
        local quote=f.pass and quotePassive or quoteTalent
        local q,err=quote(f,n)
        if not q then f.dirty=true;return say(err) end
        q.id=n.id;q.rank=n.rank;q.name=n.name
        local immediate=direct and not f.pass
        if not immediate and not confirm then
            f.quote=q
            local d=f.dialog
            d.name:SetText(shared.mint..n.name)
            d.cost:SetText(gold.."Rank "..q.rank.." -> "..(q.rank+1).."    /    "..q.price.." "..q.currency)
            d.note:SetText(f.pass and "Permanent purchase. Stay still while applying." or "Spend one point in your active spec?")
            d:Show()
            return
        end
        if not immediate and (not old or old.id~=q.id or old.name~=q.name or old.rank~=q.rank or old.price~=q.price
            or old.currency~=q.currency or old.group~=q.group or old.btn~=q.btn) then
            return say("Selection or price changed. Review again.")
        end
        local buy=f.pass and buyPassive or buyTalent
        local ok,reason=buy(q,n)
        f.dirty=true
        if not ok then return say(reason) end
        f.waitUntil=GetTime()+5
        if not f.pass then f.refund=nil;f.adding={tab=n.tab,index=n.index,rank=q.rank,group=q.group} end
        say("Requested "..n.name.." rank "..(q.rank+1)..".")
    end
    local function makeConfirmation(f)
        local d=CreateFrame("Frame",nil,f);f.dialog=d
        d:SetAllPoints(f);d:SetFrameLevel(f:GetFrameLevel()+40);d:EnableMouse(true)
        fill(d,.005,.012,.02,.78)
        local box=CreateFrame("Frame",nil,d);box:SetPoint("CENTER");box:SetSize(414,148)
        UI.chromeFill(box,"panel");rect(box,0,0,414,2,.22,.85,.74)
        d.name=text(box,9,13,396,"CENTER","GameFontNormal");d.name:SetHeight(32)
        d.cost=text(box,9,51,396,"CENTER")
        d.note=text(box,9,77,396,"CENTER")
        d.cancel=button(box,16,108,181,function() f.quote=nil;d:Hide() end)
        caption(d.cancel,"Cancel");fill(d.cancel,.09,.15,.19)
        d.accept=button(box,216,108,181,function() if f.quote then spend(f,true) end end)
        caption(d.accept,shared.mint.."Confirm purchase");fill(d.accept,.04,.24,.21)
        d:Hide()
    end
    local function jumpToNode(n)
        local st=ProjectEbonhold and ProjectEbonhold.SkillTree
        local scroll=skillTreeScroll
        if not n or not st or not st.ToCanvas or not scroll or not scroll:IsVisible() or not skillTreeCanvas then return end
        local x,y=st.ToCanvas(n.x,-n.y)
        local scale=skillTreeCanvas:GetEffectiveScale()/scroll:GetEffectiveScale()
        if x and y and scale>0 then
            scroll:SetHorizontalScroll(clamp(x-scroll:GetWidth()/(2*scale),0,scroll:GetHorizontalScrollRange()))
            scroll:SetVerticalScroll(clamp(-y-scroll:GetHeight()/(2*scale),0,scroll:GetVerticalScrollRange()))
        end
    end
    local function native(pass,n)
        if locked() then say("Open the native tree after combat.");return end
        UI.hideTrees()
        if pass then
            if SetCollectionsJournalShown then SetCollectionsJournalShown(true,2)
            elseif SkillTreeMicroButton then SkillTreeMicroButton:Click()
            else say("Soul Ash tree unavailable.");return end
            if n then
                if C_Timer and C_Timer.After then C_Timer.After(.25,function() jumpToNode(n) end)
                else jumpToNode(n) end
            end
        else
            local tf=ProjectEbonhold and ProjectEbonhold.TalentFrame
            if tf and tf.Toggle then
                if not tf.IsShown or not tf.IsShown() then tf.Toggle() end
            else UI.talentWindow() end
        end
    end
    local function build(key)
        local pass=key==passiveKey
        local name=pass and "EchoLedgerPassiveTree" or "EchoLedgerTalentTree"
        local f=CreateFrame("Frame",name,UIParent)
        frames[key]=f;f.pass=pass;f.key=key;f.page=1;f.filter=1;f.query=""
        f.buttons={};f.lines={};f.tabsUI={};f.dirty=true
        f:SetFrameStrata("HIGH");f:SetPoint("CENTER");f:SetSize(710,626)
        f:EnableMouse(true);f:SetMovable(true);f:SetClampedToScreen(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function(self) self:StartMoving() end)
        f:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        if UISpecialFrames then table.insert(UISpecialFrames,name) end
        f.bg=fill(f,.017,.031,.052,.99);f.edge=rect(f,0,0,710,2,.25,.86,.74)
        f.title=text(f,14,12,270,"LEFT","GameFontNormal")
        f.settings=UI.iconButton(f,44,9,24,"cog",function() UI.quickPanel(key) end,pass and "Passive settings" or "Talent settings")
        caption(button(f,9,10,28,function() f:Hide() end,true),"X")
        f.original=button(f,77,10,81,function() native(pass,f.selected) end,true)
        caption(f.original,"Native","Open game controls","Spend points or switch builds in the native window.")
        f.switch=button(f,165,10,95,function() UI.toggleTree(other(f)) end,true)
        caption(f.switch,pass and "Talents" or "Passives");fill(f.switch,.046,.16,.18)
        for i=1,3 do
            local b=button(f,12,41,160,function()
                if pass then
                    if i==3 then f.filter=2;f.page=1;f.results=nil
                    else
                        UI.remember();shared.db.hud[key].view=1;home(f,i==2);resetFilter(f)
                    end
                else
                    f.tab=i;f.selected=nil;f.results=nil;f.page=1
                end
                UI.paintTree(key)
            end)
            b.keepColor=true;b.tabBg=fill(b,.046,.093,.132);b.line=rect(b,0,23,160,2,.2,.9,.8)
            if not pass then
                b.emblem=rect(b,5,2,20,20,1,1,1);b.emblem:SetDrawLayer("ARTWORK")
                b.emblem:SetTexCoord(.07,.93,.07,.93)
                b.spent=text(b,0,0,32,"CENTER")
                b.label:SetJustifyH("LEFT")
            end
            b.line:SetDrawLayer("ARTWORK");f.tabsUI[i]=b
        end
        f.field=rect(f,13,75,260,27,.046,.09,.13)
        f.prompt=text(f,22,79,177);f.prompt:SetText(muted.."Find a node")
        local search=CreateFrame("EditBox",nil,f);f.search=search;search:SetPoint("TOPLEFT",21,-75)
        search:SetSize(200,27);search:SetAutoFocus(false);search:SetFontObject(GameFontHighlightSmall)
        search:SetScript("OnTextChanged",function(self)
            if f.clearing then return end
            f.query=(self:GetText() or ""):lower();f.page=1;f.results=nil;UI.paintTree(key)
        end)
        search:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
        search:SetScript("OnEnterPressed",function(self)
            self:ClearFocus()
            if f.list and f.used==1 then f.selected=f.buttons[1].node;locate(f) end
        end)
        caption(button(f,262,77,24,function()search:SetText("");search:ClearFocus()end,true),"X")
        f.filterButton=button(f,154,77,99,function()
            f.filter=f.filter%3+1;f.results=nil;f.page=1;UI.paintTree(key)
        end,true)
        f.view=button(f,61,77,88,function()
            UI.remember();shared.db.hud[key].view=f.list and 1 or 2;resetFilter(f);UI.paintTree(key)
        end,true)
        caption(button(f,13,77,43,function()
            local c=shared.db.hud[key];UI.remember();c.zoom=85
            home(f,false);c.view=1;resetFilter(f);UI.paintTree(key)
        end,true),"Fit","Reset tree view")
        local v=CreateFrame("Frame",nil,f);f.canvas=v;v:EnableMouse(true)
        fill(v,.024,.051,.076,.88)
        if not pass then
            local r=CreateFrame("Frame",nil,v);f.rail=r;r.rows={}
            r:SetAllPoints(v);r:EnableMouse(false);r:SetFrameLevel(v:GetFrameLevel())
            r.bg=rect(r,0,0,1,1,.04,.096,.134)
            r.label=text(r,7,3,200);UI.fonts[r.label]=nil;panelFont(r.label,shared.db.hud.talents,12,false)
            r.shade=rect(r,0,0,1,1,.008,.015,.025,.48)
            r.line=rect(r,0,0,1,1,.19,.28,.35,.85)
            r.progress=rect(r,0,0,1,1,1,1,1);r.progress:SetDrawLayer("BORDER")
            r.cut=rect(r,0,0,1,1,1,1,1);r.cut:SetDrawLayer("ARTWORK")
        end
        f.empty=text(v,0,0,300,"CENTER");f.empty:ClearAllPoints();f.empty:SetPoint("CENTER")
        f.down=function(_,mouse)
            f.moved=nil
            if not pass or f.list or mouse~="LeftButton" or not GetCursorPosition then return end
            local x,y=GetCursorPosition()
            f.drag={x=x,y=y,cx=f.cx,cy=f.cy}
        end
        f.up=function() f.drag=nil end
        v:SetScript("OnMouseDown",f.down);v:SetScript("OnMouseUp",f.up)
        v:EnableMouseWheel(true);v:SetScript("OnMouseWheel",function(_,d) navigate(f,f.list and -d or d) end)
        local d=CreateFrame("Frame",nil,f);f.detail=d
        fill(d,.046,.085,.118,.98)
        d.icon=rect(d,8,9,36,36,1,1,1);d.icon:SetDrawLayer("ARTWORK")
        d.title=text(d,51,7,125,"LEFT","GameFontNormal")
        if d.title.SetWordWrap then d.title:SetWordWrap(true) end
        d.title:SetHeight(40)
        d.lines={}
        for i=1,8 do d.lines[i]=text(d,8,54+(i-1)*17,166) end
        d.body=text(d,8,194,166);UI.fonts[d.body]=nil
        if d.body.SetWordWrap then d.body:SetWordWrap(true) end
        if d.body.SetJustifyV then d.body:SetJustifyV("TOP") end
        local function bottom(parent,x,y,w,fn,right)
            local b=button(parent,0,0,w,fn)
            b:ClearAllPoints();b:SetPoint(right and "BOTTOMRIGHT" or "BOTTOMLEFT",x,y)
            return b
        end
        d.pin=bottom(d,6,34,83,function() mark(f,f.selected) end);fill(d.pin,.085,.143,.193)
        d.locate=bottom(d,93,34,83,function() locate(f) end);caption(d.locate,"Locate");fill(d.locate,.085,.143,.193)
        makeConfirmation(f)
        d.game=bottom(d,6,7,170,function() spend(f) end)
        caption(d.game,shared.mint.."Buy rank");fill(d.game,.045,.22,.21)
        f.buy=bottom(f,13,10,106,function() spend(f) end)
        caption(f.buy,shared.mint.."Buy rank");fill(f.buy,.045,.22,.21)
        f.hint=text(f,0,0,420);f.hint:ClearAllPoints();f.hint:SetPoint("BOTTOMLEFT",14,12)
        f.prev=bottom(f,-124,10,34,function() navigate(f,-1) end,true)
        f.next=bottom(f,-13,10,34,function() navigate(f,1) end,true)
        f.count=text(f,0,0,76,"CENTER");f.count:ClearAllPoints();f.count:SetPoint("BOTTOMRIGHT",-47,12)
        UI.sheetResize(f,key,560,420,function() UI.paintTree(key) end)
        f:SetScript("OnHide",function()
            f.drag=nil;f.quote=nil;f.dialog:Hide();search:ClearFocus()
            f.loadingId=nil;caption(f.buy,shared.mint.."Buy rank");caption(d.game,shared.mint.."Buy rank")
            if UI[key.."Menu"] then UI[key.."Menu"]:Hide() end
        end)
        f:SetScript("OnUpdate",function(_,dt)
            f.clock=(f.clock or 0)+dt
            if f.drag and f.clock>=.025 then
                f.clock=0
                local x,y=GetCursorPosition()
                local a=f.drag
                local dx,dy=x-a.x,y-a.y
                if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then f.up();return end
                if math.abs(dx)+math.abs(dy)>4 then
                    f.moved=true
                    local scale=f:GetEffectiveScale()*f.z
                    local nx,ny=clamp(a.cx-dx/scale,f.x1,f.x2),clamp(a.cy+dy/scale,f.y1,f.y2)
                    if nx~=f.cx or ny~=f.cy then f.cx=nx;f.cy=ny;UI.paintTree(key) end
                end
            elseif not f.drag and (f.dirty or f.clock>=.6) then
                f.clock=0
                if f.adding then
                    local a=f.adding
                    local rank=select(5,GetTalentInfo(a.tab,a.index,false,false,a.group))
                    if rank~=a.rank or GetTime()>=(f.waitUntil or 0) then
                        if rank==a.rank then say("No talent change confirmed.") end
                        f.adding=nil;f.waitUntil=nil;f.dirty=true
                    end
                end
                if f.refund then
                    local n=f.refund.node
                    local rank=select(5,GetTalentInfo(n.tab,n.index,false,false,f.group))
                    if rank~=f.refund.rank or GetTime()>=(f.waitUntil or 0) then
                        if rank==f.refund.rank then say("No talent change confirmed.") end
                        f.refund=nil;f.waitUntil=nil;f.dirty=true
                    end
                end
                if pass then
                    local ranks,owned,points=passiveSource()
                    local data=TalentDatabase and TalentDatabase[0]
                    if f.source~=data or f.sourceNodes~=(data and data.nodes) or f.points~=points
                        or changed(f.ranks,ranks) or changed(f.owned,owned) then f.dirty=true end
                end
                if f.dirty then UI.paintTree(key) end
                if f.loadingId and (skillTreeBottomBar or GetTime()>f.loadingUntil) then
                    local id=f.loadingId;f.loadingId=nil;f.initializing=nil
                    caption(f.buy,shared.mint.."Buy rank");caption(d.game,shared.mint.."Buy rank")
                    if not skillTreeBottomBar then say("Passive data timed out. Try again.")
                    elseif f.selected and f.selected.id==id then spend(f) end
                end
            end
        end)
        if not pass then
            for _,e in ipairs({"PLAYER_TALENT_UPDATE","ACTIVE_TALENT_GROUP_CHANGED","CHARACTER_POINTS_CHANGED","PLAYER_LEVEL_UP"}) do
                pcall(f.RegisterEvent,f,e)
            end
            f:SetScript("OnEvent",function() f.dirty=true;UI.invalidateReferences() end)
        end
        return f
    end
    -- Only resolve a spell's candidate IDs on demand. No tooltip scans or per-frame searches.
    local rawSource,rawById,classRequestAt
    local function echoStacks()
        local state=EbonAPI and EbonAPI.State
        local stacks={}
        if not state or not state.GetOwned or not state.GetLocked then return stacks,false end
        local owned,held=state.GetOwned(),state.GetLocked()
        local function collect(data)
            if not data or not data.perks then return end
            for _,p in ipairs(data.perks) do
                local id,n=tonumber(p.spellId),tonumber(p.stack or p.stacks)
                if id and n and n>0 then stacks[id]=math.max(stacks[id] or 0,n) end
            end
        end
        collect(owned);collect(held)
        return stacks,owned and held and true or false
    end
    local function amountString(key,value)
        local unit=key:find("%%") and "%" or ""
        local label=key:gsub("%%","")
        if key=="Crit" or key=="Proc" or key=="Scaling" then unit=" pp"
        elseif key=="Cooldown" or key=="Duration" or key=="Cast" then unit="s" end
        if key=="School%" then label="General dmg"
        elseif key=="Power%" then label="Direct"
        elseif key=="Scaling" then label="Coefficient" end
        return label.." "..(value>0 and "+" or "")..("%.4g"):format(value)..unit
    end
    local function measure(n,totals)
        local effect=n.effect
        if effect=="Mention" then n.amount=n.echo and "Script" or "Mention";return end
        if not n.rank then n.amount="Not synced";return end
        local flat,unit=effect:match("^Flat:([%d%.]+)(.*)$")
        if flat then n.amount="Conditional  "..("%.4g"):format(tonumber(flat)*n.rank)..unit;n.conditional=true;return end
        if effect:find("^PPM:") then n.amount=effect:sub(5).." PPM";n.conditional=true;return end
        if effect:find("^Script:") then n.amount="Script  "..effect:sub(8);n.conditional=true;return end
        local amounts={}
        for part in effect:gmatch("[^;]+") do
            local flag,key,values=part:match("^(!?)([^:]+):(.+)$")
            local value
            if values then
                local wanted=n.echo and 1 or math.max(1,n.rank)
                for v in values:gmatch("[^,]+") do
                    wanted=wanted-1
                    if wanted==0 then value=tonumber(v);break end
                end
            end
            if value then
                if n.echo then value=value*n.rank end
                if flag=="!" then n.conditional=true
                elseif n.rank>0 then totals[key]=(totals[key] or 0)+value end
                amounts[#amounts+1]=(flag=="!" and "If active  " or "")..amountString(key,value)
            else
                amounts[#amounts+1]="See tooltip"
            end
        end
        n.amount=(n.rank==0 and "Next  " or "")..table.concat(amounts,"  /  ")
    end
    local function summary(m)
        local totals,labels={},{}
        local learned,echoes,unknown=0,0,m.missing
        for _,n in ipairs(m.items) do
            measure(n,totals)
            if n.echo then echoes=echoes+1 end
            if n.rank==nil then unknown=true end
            if (n.rank or 0)>0 and not n.echo and n.effect~="Mention" then learned=learned+1 end
        end
        for key,value in pairs(totals) do labels[#labels+1]=amountString(key,value) end
        table.sort(labels)
        m.totals=totals
        m.summary:SetText(shared.mint..learned..muted.." learned   "..gold..(m.synced and echoes.." Echoes" or "Echoes pending")..(unknown and "   Partial" or ""))
        m.totalText=#labels>0 and table.concat(labels,"   /   ") or "No fixed bonuses found"
    end
    local function echoTip(row)
        local n=row.source
        GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
        if utils and utils.GetSpellDescription then
            local ok,desc=pcall(utils.GetSpellDescription,n.id,4000,n.rank)
            if ok and desc and desc~="" then
                GameTooltip:SetText(n.name.."  x"..n.rank)
                GameTooltip:AddLine(desc,1,.84,.44,true)
            else UI.spellTip(n.id,n.name) end
        else UI.spellTip(n.id,n.name) end
        GameTooltip:AddLine(n.amount,.5,.92,.84,true)
        GameTooltip:Show()
    end
    local function sources(a)
        local link=GetSpellLink and GetSpellLink(a.id,a.kind)
        local id=tonumber((link or ""):match("spell:(%d+)"))
        local group=id and EchoLedgerSpellSources and EchoLedgerSpellSources[id]
        local effects=group and EchoLedgerSpellGroups[group]
        local result={}
        local stacks,synced=echoStacks()
        local missing=false
        if not effects then return result,synced end
        for spell,count in pairs(stacks) do
            if effects[spell] then
                local name,_,icon=GetSpellInfo(spell)
                result[#result+1]={id=spell,echo=true,rank=count,name=name or ("Echo "..spell),icon=icon,effect=effects[spell]}
            end
        end
        local g=GetActiveTalentGroup and GetActiveTalentGroup() or 1
        local _,class=UnitClass("player")
        for tab=1,GetNumTalentTabs() or 0 do
            local tree=GetTalentTabInfo(tab,false,false,g)
            for i=1,GetNumTalents(tab) or 0 do
                local name,icon,row,col,rank,cap=GetTalentInfo(tab,i,false,false,g)
                local ref=GetTalentLink and GetTalentLink(tab,i,false,false,g)
                local tid=EchoLedgerTalentID(class,tree,row,col,ref)
                if name and effects[tid] then
                    result[#result+1]={id=tab*1000+i,tab=tab,index=i,name=name,icon=icon,rank=rank,limit=cap,effect=effects[tid]}
                end
            end
        end
        local data=TalentDatabase and TalentDatabase[0]
        if data and data.nodes then
            if rawSource~=data.nodes then
                rawSource=data.nodes;rawById={}
                for _,raw in ipairs(rawSource) do rawById[raw.id]=raw end
            end
            local ranks,owned=passiveSource()
            local state={ranks=ranks,owned=owned}
            local ct=ProjectEbonhold and ProjectEbonhold.ClassTree
            if not owned and ct and ct.Request and GetTime()>=(classRequestAt or 0) then
                classRequestAt=GetTime()+10;ct.Request()
            end
            for source,effect in pairs(effects) do
                local raw=source<0 and rawById[-source]
                if raw and raw.spells then
                    local n={id=raw.id,raw=raw,effect=effect}
                    updatePassive(state,n)
                    if n.rank==nil then missing=true end
                    if not effect:match("^School%%:") and not effect:match("^Healing%%:") or (n.rank or 0)>0 then
                        result[#result+1]=n
                    end
                end
            end
        else
            for source in pairs(effects) do if source<0 then missing=true;break end end
        end
        local function priority(n)
            return ((n.rank or 0)>0 and 0 or 6)+(n.effect=="Mention" and 3 or 0)+(n.echo and 2 or n.raw and 1 or 0)
        end
        table.sort(result,function(x,y)
            local xp,yp=priority(x),priority(y)
            if xp~=yp then return xp<yp end
            if x.name~=y.name then return x.name<y.name end
            return x.id<y.id
        end)
        return result,synced,missing
    end
    local function visit(row)
        if locked() then return end
        local n=row.source
        if n.echo then echoTip(row);return end
        local key=n.raw and "passives" or "talents"
        UI.toggleTree(key)
        if not shared.db.customWindows then return end
        local f=frames[key]
        local node=f.byId[n.id]
        if node then f.selected=node;locate(f) end
    end
    function UI.bookSources(f,a,resize)
        local m=f.mods
        if not a then if m then m:Hide() end;return end
        if not m then
            m=CreateFrame("Frame",nil,f);f.mods=m;m.rows={}
            m:SetScript("OnHide",function() caption(f.buffs,"Modifiers") end)
            m:SetFrameLevel(f:GetFrameLevel()+15);m:EnableMouse(true);m:EnableMouseWheel(true)
            UI.chromeFill(m,"panel")
            m.icon=rect(m,9,7,32,32,1,1,1);m.icon:SetDrawLayer("ARTWORK")
            m.title=text(m,50,5,220,"LEFT","GameFontNormal");m.summary=text(m,50,23,260)
            m.body=text(m,10,46,360);UI.fonts[m.body]=nil
            m.total=button(m,9,47,300,function() UI.bookSources(f,m.spell) end)
            m.total.label:SetJustifyH("LEFT")
            if m.total.label.SetWordWrap then m.total.label:SetWordWrap(true) end
            fill(m.total,.035,.15,.17)
            m.total:SetScript("OnEnter",function(self)
                if not UI.tips("spellbook") then return end
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText("Listed bonuses by effect")
                GameTooltip:AddLine(m.totalText,.5,1,.85,true)
                GameTooltip:AddLine("Sums use learned ranks and granted stacks. Separate categories can overlap. pp = percentage points.",.82,.9,1,true)
                GameTooltip:AddLine("Conditional and scripted effects are excluded. Click to refresh.",1,.8,.42,true)
                GameTooltip:Show()
            end)
            local function invalidate()
                if m:IsShown() then m.pending=true end
            end
            if EbonAPI and EbonAPI.On then
                EbonAPI:On("SERVER_PERKS",invalidate);EbonAPI:On("SERVER_LOADOUT",invalidate)
            end
            m:RegisterEvent("PLAYER_TALENT_UPDATE");m:SetScript("OnEvent",invalidate)
            m:SetScript("OnUpdate",function()
                if m.waitClass and ProjectEbonhold.ClassTree.loaded then m.pending=true end
                if m.pending and not locked() then UI.bookSources(f,m.spell) end
            end)
            m.back=button(m,9,10,101,function() m:Hide() end,true);caption(m.back,shared.mint.."View spell")
            fill(m.back,.06,.17,.22)
            local function move(d)
                m.page=(m.page-1+d)%m.pages+1;UI.bookSources(f,m.spell,true)
            end
            m:SetScript("OnMouseWheel",function(_,d) move(d>0 and -1 or 1) end)
            m.prev=button(m,0,0,29,function() move(-1) end)
            m.next=button(m,0,0,29,function() move(1) end)
            caption(m.prev,"<");caption(m.next,">")
            m.count=text(m,0,0,60,"CENTER");m.note=text(m,8,0,286)
        end
        if not resize or a~=m.spell then
            if not m.pending or a~=m.spell then m.page=1 end
            m.pending=nil;m.spell=a;m.items,m.synced,m.missing=sources(a);summary(m)
            local ct=ProjectEbonhold and ProjectEbonhold.ClassTree
            m.waitClass=ct and not ct.loaded
        end
        local c=shared.db.hud.spellbook
        local w,h=c.width-28,c.height-126
        at(m,f,14,84,w,h);m:Show();caption(f.buffs,"View spell")
        m.icon:SetTexture(a.tex);m.title:SetWidth(w-170);m.summary:SetWidth(w-165)
        m.title:SetText(f.tone[2]..a.name.."  "..muted..a.rank)
        local strip=h<250 and 27 or h>=360 and 60 or 43
        at(m.total,m,8,46,w-16,strip-3);at(m.total.label,m.total,7,0,w-30,strip-3)
        panelFont(m.total.label,c,12,false)
        m.total.label:SetText(shared.mint.."Totals   "..m.totalText)
        local desc=UI.describeBookSpell(a)
        local extra=desc~="" and h>=265 and (h>=350 and 55 or 38) or 0
        if extra>0 then
            at(m.body,m,10,46+strip,w-20,extra-6)
            UI.references(m,"spellbook",c,"|cffc2d3e2"..desc)
        elseif m.refs then m.refs:Hide() end
        local per=math.max(1,math.floor((h-80-extra-strip)/29))
        m.pages=math.max(1,math.ceil(#m.items/per));m.page=math.min(m.page,m.pages)
        local start=(m.page-1)*per
        local count=math.min(#m.items-start,per)
        for i=1,count do
            local b=m.rows[i]
            if not b then
                b=button(m,0,0,240,visit);m.rows[i]=b
                b.bg=fill(b,.04,.08,.12)
                b.icon=rect(b,4,2,22,22,1,1,1);b.icon:SetDrawLayer("ARTWORK")
                b.kind=text(b,32,4,64);b.label:SetJustifyH("LEFT")
                b.effect=text(b,0,0,105,"RIGHT");b.rank=text(b,0,0,48,"RIGHT")
                b:SetScript("OnEnter",function(self)
                    UI.hover(self,true)
                    if not UI.tips("spellbook") then return end
                    local n=self.source
                    if n.echo then echoTip(self);return end
                    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                    if n.raw then UI.spellTip(n.spell,n.name)
                    elseif GameTooltip.SetTalent then GameTooltip:SetTalent(n.tab,n.index,false,false)
                    else GameTooltip:SetText(n.name) end
                    GameTooltip:AddLine(n.amount,.5,1,.85,true)
                    if n.effect=="Mention" then GameTooltip:AddLine("Description reference only. A bonus is not confirmed.",1,.78,.34,true) end
                    GameTooltip:AddLine("Click to locate in tree.",.5,.9,.8);GameTooltip:Show()
                end)
            end
            local n=m.items[start+i];b.source=n
            at(b,m,6,47+extra+strip+(i-1)*29,w-12,26)
            b.icon:SetTexture(n.icon)
            b.bg:SetTexture(.044,.109,.15,(n.rank or 0)>0 and 1 or .53)
            b.kind:SetText(n.echo and gold.."Echo" or n.raw and "|cffcba3ffPassive" or "|cff70caffTalent")
            local ew=clamp(math.floor(w*.33),130,275)
            at(b.label,b,100,4,w-171-ew,18)
            b.label:SetText(((n.rank or 0)>0 and "|cffeff6ff" or muted)..n.name..(n.raw and " #"..n.id or ""))
            at(b.effect,b,w-69-ew,4,ew,18);at(b.rank,b,w-65,4,46,18)
            panelFont(b.effect,c,11,false)
            b.effect:SetText(((n.conditional or n.effect=="Mention") and gold or f.tone[2])..n.amount)
            b.rank:SetText(((n.rank or 0)>0 and shared.mint or muted)..(n.echo and "x"..n.rank or rankText(n)));b:Show()
        end
        for i=count+1,#m.rows do m.rows[i]:Hide() end
        at(m.note,m,9,h-25,w-144,18)
        m.note:SetText(muted..(count==0 and "No spell-specific links found." or "Fixed sums only. Hover for details."))
        at(m.prev,m,w-122,h-28,29,22);at(m.next,m,w-37,h-28,29,22)
        at(m.count,m,w-92,h-26,54,18);m.count:SetText(m.page.." / "..m.pages)
    end
    function UI.hideTrees()
        for key,frame in pairs(frames) do
            frame:Hide()
            if UI[key.."Menu"] then UI[key.."Menu"]:Hide() end
        end
    end
    function UI.toggleTree(key)
        if not shared.db.customWindows then
            if key==passiveKey then native(true);return end
            local tf=ProjectEbonhold and ProjectEbonhold.TalentFrame
            if tf and tf.Toggle then tf.Toggle() else UI.talentWindow() end
            return
        end
        local f=frames[key]
        if f and f:IsShown() then f:Hide();return end
        UI.switchSheet()
        if not f then f=build(key) end
        if f.pass then f.dirty=true end
        if not f.cx then home(f,false) end
        f:Show();UI.paintTree(key)
    end
    function UI.talentShortcut(_,mouse)
        if mouse=="RightButton" and not locked() then native(false)
        else UI.toggleTree("talents") end
    end
    function UI.bindTrees(enabled)
        if not GetBindingKey or not SetOverrideBindingClick or not ClearOverrideBindings then return end
        local keys={GetBindingKey("TOGGLETALENTS")}
        local stamp=tostring(enabled)..table.concat(keys,",")
        if not binding then
            binding=CreateFrame("Button","EchoLedgerTalentKey",UIParent)
            binding:RegisterForClicks("LeftButtonUp");binding:SetScript("OnClick",UI.talentShortcut)
        end
        if binding.stamp==stamp then return end
        binding.stamp=stamp
        if binding.bound then ClearOverrideBindings(binding);binding.bound=nil end
        if enabled then
            for _,key in ipairs(keys) do
                if not GetBindingAction or GetBindingAction(key,true)=="TOGGLETALENTS" then
                    SetOverrideBindingClick(binding,false,key,"EchoLedgerTalentKey","LeftButton")
                    binding.bound=true
                end
            end
        else UI.hideTrees() end
    end
end
UI.initTrees()

end)
