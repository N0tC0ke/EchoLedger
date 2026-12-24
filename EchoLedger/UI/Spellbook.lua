EchoLedgerModule("Spellbook", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local clockText=shared.clockText
local panelFont=shared.panelFont

-- Build from spellbook indices so pet spells, ranks, links and dragging
-- use the same identifiers as the native client.
-- Detail links are local to the inspector. No link executes or casts a spell.
do
    local glossary,index={},nil
    local function term(name,tint,body)
        glossary[name:lower()]={name=name,tint=tint,body=body}
    end
    local schools={
        Physical={"ffd482","Weapon hits and many melee abilities. Armor usually reduces this damage. Bleeds can be Physical and ignore armor."},
        Fire={"ff854e","Magic from flames and burns. Fire resistance can reduce it."},
        Frost={"78ddff","Cold magic. Frost resistance can reduce it. A slow or freeze requires a separate effect."},
        Nature={"89e678","Magic including lightning and many poisons. Nature resistance can reduce it."},
        Shadow={"c998ff","Dark magic. Shadow resistance can reduce it."},
        Arcane={"f89bdf","Magic such as Arcane Missiles. Arcane resistance can reduce it."},
        Holy={"ffeb9a","Holy magic. Armor does not reduce this damage."}
    }
    for school,info in pairs(schools) do
        term(school,info[1],info[2]);term(school.." damage",info[1],info[2])
    end
    term("Phys damage","ffd482",schools.Physical[2])
    term("Bleed","ff7887","Physical damage over time that usually ignores armor.")
    term("Armor","ffd482","Reduces most incoming Physical hits. It does not reduce spell school damage.")
    term("Attack power","ffd482","Increases weapon damage and abilities that scale with attack power.")
    term("Weapon damage","ffd482","Uses a weapon hit as the basis for the effect. The ability determines the final damage school.")
    term("Spell power","bbacff","Increases damage or healing for spells that scale with this stat.")
    term("Healing","69ebac","Restores health. Healing beyond missing health is overhealing.")
    term("Mana","78baff","A resource spent on spells. Regeneration and some effects restore it.")
    term("Haste","6de4dc","Speeds up affected attacks and casts. It does not shorten every cooldown.")
    term("Critical strike","ffb867","A hit or heal with a bonus multiplier. The multiplier depends on the ability.")
    term("Damage over time","ffa471","Repeated damage ticks over a duration. The effect determines the damage school.")
    term("Cooldown","9dbdff","Time before an ability becomes available again.")
    term("Absorb","8ae1ff","A shield prevents incoming damage up to its remaining capacity.")
    term("Dodge","7be5bc","Avoids an eligible incoming attack.")
    term("Parry","7be5bc","Deflects an eligible incoming attack.")
    term("Block","7be5bc","A shield reduces damage from a blockable attack.")
    term("Agility","8ae795","A primary stat that can improve armor, dodge and critical chance. Benefits depend on class.")
    term("Strength","ff9c78","A primary stat that can increase melee attack power. Benefits depend on class.")
    term("Stamina","ff8895","A primary stat that increases maximum health.")
    term("Intellect","89bbff","A primary stat that increases mana for mana users.")
    term("Spirit","9ae4ea","A primary stat that contributes to health and mana regeneration.")
    function UI.invalidateReferences() index=nil end
    local function build()
        index={}
        local function add(r)
            local key=r.name:lower()
            local word=key:match("^%S+")
            if not word then return end
            local school=schools[r.name:match("^%S+")]
            if school then r.tint=school[1] end
            local bucket=index[word] or {};index[word]=bucket
            if not (r.body and bucket[key] and bucket[key].kind) then bucket[key]=r end
        end
        if GetNumTalentTabs and GetNumTalents and GetTalentInfo then
            for tab=1,GetNumTalentTabs() or 0 do
                for i=1,GetNumTalents(tab) or 0 do
                    local name=GetTalentInfo(tab,i)
                    if name then add({name=name,tab=tab,id=i,tint="ffcf79"}) end
                end
            end
        end
        local function spells(offset,count,kind)
            for i=offset+1,offset+count do
                local name=GetSpellName(i,kind)
                if name then add({name=name,id=i,kind=kind,tint="67e4da"}) end
            end
        end
        if GetNumSpellTabs and GetSpellTabInfo and GetSpellName then
            local pet=HasPetSpells and HasPetSpells()
            if type(pet)=="number" then spells(0,pet,BOOKTYPE_PET or "pet") end
            for i=1,GetNumSpellTabs() do
                local _,_,offset,count=GetSpellTabInfo(i)
                if offset and count then spells(offset,count,BOOKTYPE_SPELL or "spell") end
            end
        end
        for _,r in pairs(glossary) do add(r) end
    end
    local function markup(s,refs)
        if not index then build() end
        local function link(r,label)
            refs[#refs+1]=r
            return "|cff"..r.tint.."|Hechoinfo:"..#refs.."|h"..label.."|h|r"
        end
        local function plain(part)
            local lower=part:lower()
            local out,start,pos={},1,1
            while true do
                local i,j=lower:find("[%w\128-\255]+",pos)
                if not i then break end
                local bucket=index[lower:sub(i,j)]
                local best,len
                if bucket then
                    for name,r in pairs(bucket) do
                        if (not len or #name>len) and lower:sub(i,i+#name-1)==name
                            and not lower:sub(i+#name,i+#name):match("[%w\128-\255]") then
                            best,len=r,#name
                        end
                    end
                end
                if best then
                    out[#out+1]=part:sub(start,i-1);out[#out+1]=link(best,part:sub(i,i+len-1))
                    start=i+len;pos=start
                else pos=j+1 end
            end
            out[#out+1]=part:sub(start)
            return table.concat(out)
        end
        local out,pos={},1
        s=s:gsub("|T.-|t","")
        while true do
            local i,j,target,label=s:find("|H(.-)|h(.-)|h",pos)
            if not i then break end
            out[#out+1]=plain(s:sub(pos,i-1))
            local id=target:match("^spell:(%d+)")
            out[#out+1]=id and link({spell=tonumber(id),name=label,tint="67e4da"},label) or plain(label)
            pos=j+1
        end
        out[#out+1]=plain(s:sub(pos))
        return table.concat(out)
    end
    local function clear(t)
        t.pin=nil
        if GameTooltip:IsOwned(t) then GameTooltip:Hide() end
    end
    local function preview(t,link,click)
        local r=t.refs[tonumber(link:match("^echoinfo:(%d+)$"))]
        if not r then return end
        if not click and (t.pin or not UI.tips(t.key)) then return end
        if click and t.key~="spellbook" and (r.spell or r.kind) then
            clear(t)
            if UI.openBookSpell(r) then return end
        end
        if click and t.pin==r then clear(t);return end
        if click then t.pin=r end
        GameTooltip:SetOwner(t,"ANCHOR_RIGHT")
        if r.body then
            GameTooltip:SetText("|cff"..r.tint..r.name.."|r")
            GameTooltip:AddLine(r.body,.86,.92,1,true)
        elseif r.spell then UI.spellTip(r.spell,r.name)
        elseif r.tab and GameTooltip.SetTalent then GameTooltip:SetTalent(r.tab,r.id,false,false)
        elseif r.kind and GameTooltip.SetSpell then GameTooltip:SetSpell(r.id,r.kind)
        else GameTooltip:SetText(r.name) end
        if not click and t.key~="spellbook" and (r.spell or r.kind) then
            GameTooltip:AddLine("Click for spell and modifiers.",.48,.9,.82)
        end
        GameTooltip:Show()
    end
    function UI.references(d,key,c,body)
        local t=d.refs
        if not t then
            t=CreateFrame("ScrollingMessageFrame",nil,d);d.refs=t;t.key=key
            t:SetAllPoints(d.body);t:SetMaxLines(80);t:SetFading(false);t:SetJustifyH("LEFT")
            if t.SetJustifyV then t:SetJustifyV("TOP") end
            if t.SetHyperlinksEnabled then t:SetHyperlinksEnabled(true) end
            t:EnableMouse(true);t:EnableMouseWheel(true)
            t:SetScript("OnMouseWheel",function(self,v) if v>0 then self:ScrollUp() else self:ScrollDown() end end)
            t:SetScript("OnHyperlinkClick",function(self,link) preview(self,link,true) end)
            pcall(t.SetScript,t,"OnHyperlinkEnter",function(self,link) preview(self,link,false) end)
            pcall(t.SetScript,t,"OnHyperlinkLeave",function(self) if not self.pin then clear(self) end end)
            t:SetScript("OnHide",clear)
        end
        d.body:SetText((body:gsub("|H.-|h(.-)|h","%1")));d.body:SetAlpha(0)
        t:Show()
        if t.source==body and t.catalog==index and t.size==c.fontSize and t.face==c.typeface then return end
        clear(t);t:Clear();t.refs={}
        local tint=body:match("^|cff%x%x%x%x%x%x") or "|cffc2d3e2"
        local rich=markup(body:gsub("^|cff%x%x%x%x%x%x",""),t.refs)
        t.source=body;t.catalog=index;t.size=c.fontSize;t.face=c.typeface
        panelFont(t,c,c.fontSize,false)
        t:AddMessage(tint..rich:gsub("|r","|r"..tint).."|r")
        if t.ScrollToTop then t:ScrollToTop() end
    end
end
function UI.initBook()
    local f,binding,gate
    local playerBook,petBook=BOOKTYPE_SPELL or "spell",BOOKTYPE_PET or "pet"
    local function dirty()
        if f then f.dirty=true end
    end
    local function rebuild()
        local tabs={"All","Favorites"}
        f.tabIcons={"Interface\\Icons\\INV_Misc_Book_09","Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"}
        local families={}
        local list={}
        local function append(tab,offset,n,kind)
            local previous
            for i=offset+1,offset+n do
                local name,rank=GetSpellName(i,kind)
                if name then
                    local a={id=i,kind=kind,name=name,rank=rank or "",tab=tab,tex=GetSpellTexture(i,kind),
                        passive=IsPassiveSpell and IsPassiveSpell(i,kind),key=kind.."/"..name}
                    local family=families[a.key] or {n=0}
                    family.n=family.n+1;families[a.key]=family;a.family=family
                    a.query=(name.." "..a.rank.." "..tabs[tab]):lower()
                    if previous and previous.name==name and previous.rank~="" and a.rank~="" and previous.rank~=a.rank then
                        previous.lower=true
                    end
                    list[#list+1]=a;previous=a
                end
            end
        end
        for i=1,GetNumSpellTabs() do
            local name,texture,offset,n=GetSpellTabInfo(i)
            if name and offset and n and n>0 then
                tabs[#tabs+1]=name;f.tabIcons[#tabs]=texture or f.tabIcons[1];append(#tabs,offset,n,playerBook)
            end
        end
        local n=HasPetSpells and HasPetSpells()
        if type(n)=="number" and n>0 then tabs[#tabs+1]="Pet";f.tabIcons[#tabs]="Interface\\Icons\\Ability_Hunter_BeastCall";append(#tabs,0,n,petBook) end
        f.longest=0
        for _,name in ipairs(tabs) do f.longest=math.max(f.longest,#name) end
        f.jump=nil;f.tabs=tabs;f.list=list;f.dirty=nil;f.filtered=nil;f.focusKey=nil;f.chosen=nil;f.pinned=nil
        if not tabs[f.tab] then f.tab=1 end
    end
    local function favorite(a)
        if locked() or not a then return end
        local stars=shared.db.hud.spellbook.favorites
        UI.remember();stars[a.key]=not stars[a.key] or nil
        UI.paintBook()
    end
    local function placeIn(o,parent,x,y,w,h)
        o:ClearAllPoints();o:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);o:SetSize(w,h)
    end
    local function choose(tab,filter)
        f.tab=tab or f.tab;f.filter=filter or f.filter
        f.jump=nil;f.focusKey=nil;f.page=1;f.chosen=nil;f.pinned=nil;UI.paintBook()
    end
    local function compare(a)
        if not a or locked() then return end
        f.jump=nil
        if f.focusKey then
            f.focusKey=nil;f.page=f.returnPage or 1
        else
            f.returnPage=f.page;f.focusKey=a.key;f.page=1
        end
        f.pinned=nil;UI.paintBook()
    end
    -- Read the client's localized description only when the inspected spell
    -- changes. This tooltip never takes ownership of the user's GameTooltip.
    local function describe(a)
        if a.description then return a.description end
        local tip=f.scanner
        local lines={}
        if tip and tip.SetSpell and tip.NumLines then
            tip:SetOwner(UIParent,"ANCHOR_NONE");tip:ClearLines()
            if pcall(tip.SetSpell,tip,a.id,a.kind) then
                for i=2,math.min(12,tip:NumLines()) do
                    local left=_G["EchoLedgerBookScanTextLeft"..i]
                    local right=_G["EchoLedgerBookScanTextRight"..i]
                    local l=left and left:IsShown() and left:GetText() or ""
                    local r=right and right:IsShown() and right:GetText() or ""
                    if l~="" or r~="" then lines[#lines+1]=l..(r~="" and "   "..r or "") end
                end
            end
            tip:Hide()
        end
        a.description=table.concat(lines,"    "):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
        return a.description
    end
    UI.describeBookSpell=describe
    local function inspect(b)
        if not b or not b.spellData then return end
        local a=b.spellData
        if f.selected and f.selected~=b then f.selected.mark:Hide() end
        f.selected=b;f.chosen=a
        local d=f.info
        if not f.details then b.mark:Hide();d:Hide();return end
        local c=shared.db.hud.spellbook
        b.mark:Show();d:Show()
        d.icon:SetTexture(a.tex)
        d.title:SetText((f.pinned and gold.."• " or "")..UI.textTint(c.ink,"|cfff0f7ff")..a.name)
        local rank=c.ranks and a.rank~="" and a.rank.."  /  " or ""
        d.meta:SetText(f.tone[2]..rank..(a.passive and "Passive" or "Active").."  /  "..f.tabs[a.tab])
        local body=describe(a)
        if body=="" then body=a.passive and "Passive ability" or "Drag to an action bar. Shift-click to link." end
        UI.references(d,"spellbook",c,"|cffc2d3e2"..body)
        caption(d.star,a.star and gold.."Saved" or shared.mint.."Favorite")
        show(d.compare,a.family.n>1 or f.focusKey)
        caption(d.compare,f.focusKey and "Back" or "Ranks "..a.family.n)
    end
    local function buildInfo()
        local d=CreateFrame("Frame",nil,f);f.info=d
        d.bg=fill(d,.038,.071,.104,.98)
        d.rule=rect(d,0,0,2,12,.23,.85,.77)
        d.icon=rect(d,10,10,34,34,1,1,1);d.icon:SetDrawLayer("ARTWORK")
        if d.icon.SetTexCoord then d.icon:SetTexCoord(.06,.94,.06,.94) end
        d.title=text(d,53,7,160,"LEFT","GameFontNormal")
        d.meta=text(d,53,25,160)
        d.body=text(d,10,51,200)
        if d.body.SetWordWrap then d.body:SetWordWrap(true);d.body:SetJustifyV("TOP") end
        d.star=button(d,0,0,82,function()favorite(f.chosen)end)
        d.compare=button(d,0,0,82,function()compare(f.chosen)end)
        fill(d.star,.08,.19,.23);fill(d.compare,.08,.14,.19)
        d.star.keepColor=true;d.compare.keepColor=true
        d:EnableMouse(true)
        d:SetScript("OnEnter",function(self)
            if not f.chosen or not UI.tips("spellbook") or not GameTooltip.SetSpell then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetSpell(f.chosen.id,f.chosen.kind);GameTooltip:Show()
        end)
        d:SetScript("OnLeave",function(self) UI.clearHelp(self) end)
        d:Hide()
        f.scanner=CreateFrame("GameTooltip","EchoLedgerBookScan",UIParent,"GameTooltipTemplate")
        f.scanner:Hide()
    end
    local function pane(c)
        local side=c.width>=832 and c.details
        local bottom=not side and c.height>=432 and c.details
        local sidebar=c.rail and math.min(c.width-251,math.max(164,math.min(222,(f.longest or 12)*8+70))) or 0
        local left=14+(sidebar>0 and sidebar+10 or 0)
        local h=c.height-126-(bottom and 135 or 0)
        local width=c.width-left-14-(side and 240 or 0)
        f.details=side or bottom
        if not f.details and not f.jump then f.pinned=nil end
        if f.details then
            local d=f.info
            local dw,dh=side and 230 or c.width-28,side and h or 125
            placeIn(d,f,side and c.width-244 or 14,side and 84 or c.height-167,dw,dh)
            d.rule:SetHeight(dh);d.rule:SetTexture(f.tone[3],f.tone[4],f.tone[5],.9)
            local w=dw-(side and 64 or 242)
            placeIn(d.title,d,53,6,w,18)
            placeIn(d.meta,d,side and 10 or 53,side and 51 or 25,side and dw-20 or w,18)
            placeIn(d.body,d,11,side and 77 or 49,dw-22,side and dh-118 or 70)
            placeIn(d.star,d,side and 10 or dw-92,side and dh-32 or 11,82,22)
            placeIn(d.compare,d,side and 104 or dw-179,side and dh-32 or 11,82,22)
        end
        return left,width,h,sidebar
    end
    local function navButton(i)
        local b=button(f,0,0,100,function() choose(i) end)
        b.bg=fill(b,.05,.1,.15)
        b.line=rect(b,0,0,3,24,.24,.89,.76);b.line:SetDrawLayer("ARTWORK")
        b.art=rect(b,8,4,20,20,1,1,1);b.art:SetDrawLayer("ARTWORK")
        if b.art.SetTexCoord then b.art:SetTexCoord(.07,.93,.07,.93) end
        b.count=text(b,0,0,32,"RIGHT");b.count:ClearAllPoints();b.count:SetPoint("RIGHT",-5,0)
        b.label:SetJustifyH("LEFT")
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",33,0);b.label:SetWidth(79)
        b.keepColor=true
        b:SetScript("OnEnter",function(self)
            UI.hover(self,true)
            if UI.tips("spellbook") and (self:GetWidth()<100 or #f.tabs[i]>10) then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(f.tabs[i]);GameTooltip:Show()
            end
        end)
        return b
    end
    local function navigation(c,sidebar,h)
        local tone=f.tone
        local n=#f.tabs
        local step=math.min(36,math.floor(h/n))
        local small=step<18
        if small then step=math.floor(h/math.ceil(n/2)) end
        for i=1,n do
            local b=f.nav[i] or navButton(i);f.nav[i]=b
            local on=i==f.tab
            local w=small and math.floor((sidebar-2)/2) or sidebar
            if sidebar>0 then
                placeIn(b,f,14+(small and (i-1)%2*(w+2) or 0),84+(small and math.floor((i-1)/2) or i-1)*step,w,step-3)
                local size=math.max(8,math.min(21,step-8,w-5))
                placeIn(b.art,b,w<100 and (w-size)/2 or 7,(step-3-size)/2,size,size)
                b.art:SetTexture(f.tabIcons[i])
                b.line:SetHeight(step-3);b.line:SetTexture(tone[3],tone[4],tone[5]);show(b.line,on)
                b.bg:SetTexture(tone[3]*.16,tone[4]*.21,tone[5]*.24,on and 1 or .28)
                b.count:SetText((on and tone[2] or muted)..(f.counts[i] or 0))
                caption(b,(on and tone[2] or "|cffc4d2e1")..f.tabs[i])
                local count=w>=#f.tabs[i]*7+65
                local art=w>=136 and step>=24
                local offset=art and 33 or 7
                local room=w-offset-(count and 35 or 5)
                show(b.art,art);show(b.label,true);show(b.count,count)
                b.label:ClearAllPoints();b.label:SetPoint("LEFT",offset,0);b.label:SetSize(room,step-3)
                if b.label.SetWordWrap then b.label:SetWordWrap(true) end
                panelFont(b.label,c,clamp(math.floor(room*1.6/math.max(1,#f.tabs[i])),10,math.min(14,c.fontSize)),false)
            end
            show(b,sidebar>0)
        end
        for i=n+1,#f.nav do f.nav[i]:Hide() end
        for i,b in ipairs(f.filters) do
            local on=f.filter==i
            caption(b,(on and tone[2] or muted)..b.name)
            b.bg:SetTexture(tone[3]*.16,tone[4]*.19,tone[5]*.22,on and 1 or .39)
            b.line:SetTexture(tone[3],tone[4],tone[5]);show(b.line,on)
        end
        caption(f.ranks,f.focusKey and gold.."Back" or c.highest and shared.mint.."Highest" or "All ranks")
        f.title:SetText(tone[2].."SPELLBOOK")
        show(f.view,c.width>=550);show(f.mode,c.width>=636)
        caption(f.view,({"Cards","Compact","Icons"})[c.style])
        caption(f.mode,c.casting and shared.mint.."Cast" or gold.."Browse")
        local category=f.tabs[f.tab]
        local room=math.min(210,c.width-(c.width>=636 and 442 or c.width>=550 and 364 or 280))
        f.category:SetWidth(room);f.category.label:SetWidth(room)
        caption(f.category,muted..category..(#category*8+48<room and "  "..#f.filtered or ""))
    end
    local function tickTimers()
        local now=GetTime()
        for i=1,f.visible do
            local b=f.cells[i]
            local a=b.spellData
            local left,duration=0,0
            if shared.db.hud.spellbook.timers and not a.passive and GetSpellCooldown then
                local start,d,enabled=GetSpellCooldown(a.id,a.kind)
                if enabled~=0 and start and d and d>1.5 then left=start+d-now;duration=d end
            end
            local progress=left>0 and shared.db.hud.spellbook.progress
            if progress then b.progress:SetWidth(math.max(1,(b:GetWidth()-2)*math.min(1,left/duration))) end
            if b.showBar~=progress then b.showBar=progress;show(b.progress,progress) end
            local value=left>0 and clockText(left) or ""
            if b.last~=value then
                b.last=value;b.timer:SetText(value)
                show(b.shade,left>0)
            end
        end
    end
    local function cell()
        local b=CreateFrame("Button",nil,f,"SecureActionButtonTemplate")
        b:RegisterForClicks("LeftButtonUp","RightButtonUp","MiddleButtonUp");b:RegisterForDrag("LeftButton")
        b.bg=fill(b,.05,.1,.15,.95)
        b.mark=rect(b,0,0,2,20,.4,.9,.8);b.mark:SetDrawLayer("OVERLAY");b.mark:Hide()
        b.progress=rect(b,0,0,1,2,1,.69,.27);b.progress:SetDrawLayer("OVERLAY")
        b.progress:ClearAllPoints();b.progress:SetPoint("BOTTOMLEFT",1,0);b.progress:Hide()
        b.icon=rect(b,3,3,32,32,1,1,1);b.icon:SetDrawLayer("ARTWORK")
        if b.icon.SetTexCoord then b.icon:SetTexCoord(.07,.93,.07,.93) end
        b.shade=rect(b,3,3,32,32,.01,.02,.035,.68);b.shade:SetDrawLayer("ARTWORK",1)
        b.timer=text(b,0,0,32,"CENTER","GameFontNormal");b.timer:ClearAllPoints();b.timer:SetPoint("CENTER",b.icon,"CENTER")
        b.title=text(b,40,0,120);b.sub=text(b,40,18,120)
        UI.fonts[b.title]=nil;UI.fonts[b.sub]=nil
        if b.title.SetWordWrap then b.title:SetWordWrap(false);b.sub:SetWordWrap(false) end
        b.star=rect(b,0,0,12,12,1,.74,.24);b.star:SetDrawLayer("OVERLAY")
        b.star:ClearAllPoints();b.star:SetPoint("TOPRIGHT",-3,-3)
        b.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1");UI.highlight(b)
        b:SetAttribute("shift-type1","")
        b:SetScript("PostClick",function(self,mouse)
            local a=self.spellData
            if not a or locked() then return end
            f.search:ClearFocus()
            if mouse=="RightButton" then favorite(a)
            elseif mouse=="MiddleButton" or (mouse=="LeftButton" and not shared.db.hud.spellbook.casting and not (IsShiftKeyDown and IsShiftKeyDown())) then
                if f.details then
                    if f.pinned==a then f.pinned=nil else f.pinned=a end
                    inspect(self)
                end
            elseif IsShiftKeyDown and IsShiftKeyDown() and GetSpellLink and ChatEdit_InsertLink then
                local link,trade=GetSpellLink(a.id,a.kind)
                if trade or link then ChatEdit_InsertLink(trade or link) end
            end
        end)
        b:SetScript("OnDragStart",function(self)
            local a=self.spellData
            if a and not a.passive and not locked() and PickupSpell then PickupSpell(a.id,a.kind) end
        end)
        b:SetScript("OnEnter",function(self)
            UI.hover(self,true)
            if not f.pinned then inspect(self) end
            if not UI.tips("spellbook") or (f.details and not f.pinned and not (IsShiftKeyDown and IsShiftKeyDown())) then return end
            local a=self.spellData
            if not a then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if GameTooltip.SetSpell then GameTooltip:SetSpell(a.id,a.kind) else GameTooltip:SetText(a.name) end
            GameTooltip:AddLine("Right-click to toggle favorite",.48,.9,.82);GameTooltip:Show()
        end)
        b:SetScript("OnLeave",UI.leaveButton)
        return b
    end
    function UI.paintBook(resize,setting)
        if locked() or not f or not f:IsShown() then return end
        if f.dirty then rebuild() end
        if f.mods and not resize then f.mods:Hide() end
        local c=shared.db.hud.spellbook
        local tone=UI.sheetStyle(f,c);f.tone=tone
        if not f.filter or setting=="passive" then f.filter=c.passive and 1 or 2 end
        local left,width,available,sidebar=pane(c)
        if resize and UI.spellbookMenu and UI.spellbookMenu:IsShown() then UI.spellbookMenu:paint() end
        local filtered=(f.sizing or setting=="page") and f.filtered
        if not filtered then
            filtered={}
            local counts={}
            f.counts=counts
            for _,a in ipairs(f.list) do
                a.star=c.favorites[a.key]
                if (f.filter==1 or (f.filter==3 and a.passive) or (f.filter==2 and not a.passive))
                    and (f.query=="" or a.query:find(f.query,1,true)) then
                    local match=not c.highest or not a.lower
                    if match then
                        counts[1]=(counts[1] or 0)+1
                        if a.star then counts[2]=(counts[2] or 0)+1 end
                        counts[a.tab]=(counts[a.tab] or 0)+1
                    end
                    if (f.focusKey and a.key==f.focusKey) or (not f.focusKey and match
                        and (f.tab==1 or f.tab==2 and a.star or a.tab==f.tab)) then
                        filtered[#filtered+1]=a
                    end
                end
            end
            if f.jump then filtered={f.jump} end
            if c.order~=1 then
                table.sort(filtered,function(a,b)
                    if c.order==3 and not not a.star~=not not b.star then return not not a.star end
                    if a.name~=b.name then return a.name<b.name end
                    if a.kind~=b.kind then return a.kind<b.kind end
                    return a.id<b.id
                end)
            end
            f.filtered=filtered
        end
        local gap=c.gap
        local icon=c.style==2 and math.min(c.iconSize,30) or c.iconSize
        local icons=c.style==3
        local height=math.max(icon+8,icons and 1 or c.style==2 and 28 or 46)
        local min=icons and icon+6 or icon+117
        local maxCols=math.max(1,math.floor((width+gap)/(min+gap)))
        local cols=c.columns==0 and math.min(maxCols,icons and 12 or math.max(1,math.floor(width/192))) or math.min(maxCols,c.columns)
        local rows=math.max(1,math.floor((available+gap)/(height+gap)))
        local per=math.min(96,rows*cols)
        local w=math.floor((width+gap)/cols)-gap
        f.pages=math.max(1,math.ceil(#filtered/per));f.page=clamp(f.page,1,f.pages)
        local first=(f.page-1)*per
        f.visible=math.min(per,#filtered-first)
        navigation(c,sidebar,available)
        caption(f.prev,"<");caption(f.next,">")
        f.count:SetText(f.page.." / "..f.pages)
        f.search:SetWidth(c.width-334);f.field:SetWidth(c.width-300)
        f.prompt:SetWidth(c.width-342)
        show(f.prompt,f.query=="");show(f.empty,#filtered==0)
        placeIn(f.empty,f,left,84+math.floor(available/2)-11,width,22)
        f.empty:SetText(f.tab==2 and f.query=="" and "Right-click a spell to save it." or "No matches. Try All or clear search.")
        f.hint:SetWidth(c.width-278)
        show(f.buffs,f.visible>0)
        caption(f.buffs,f.mods and f.mods:IsShown() and "View spell" or "Modifiers")
        f.hint:SetText((c.casting and "Click to cast" or "Browse mode").."  /  Drag to bars"..(c.width>=554 and "  /  Right-click to save" or "")..(f.details and c.width>=710 and "  /  Middle-click to pin" or ""))
        local selected
        if f.selected then f.selected.mark:Hide() end
        f.selected=nil
        for i=1,f.visible do
            local a=filtered[first+i]
            local b=f.cells[i] or cell();f.cells[i]=b
            b.spellData=a
            if a==f.chosen then selected=b end
            b.mark:SetHeight(height);b.mark:SetTexture(tone[3],tone[4],tone[5])
            local row=math.floor((i-1)/cols)
            b:ClearAllPoints();b:SetPoint("TOPLEFT",left+(i-1)%cols*(w+gap),-84-row*(height+gap));b:SetSize(w,height)
            local opacity=c.stripes and row%2==0 and .98 or .7
            if a.star and c.stars then b.bg:SetTexture(.21,.158,.075,opacity)
            elseif a.passive then b.bg:SetTexture(.095,.092,.146,opacity)
            else b.bg:SetTexture(.022+tone[3]*.085,.036+tone[4]*.083,.062+tone[5]*.12,opacity) end
            b.icon:ClearAllPoints();b.icon:SetPoint("LEFT",icons and math.floor((w-icon)/2) or 3,0)
            b.icon:SetSize(icon,icon);b.icon:SetTexture(a.tex)
            b.shade:ClearAllPoints();b.shade:SetAllPoints(b.icon);b.timer:SetWidth(icon)
            local sub=c.ranks and a.rank or ""
            if a.passive then sub="Passive" end
            if c.school and a.tab~=f.tab then sub=(sub~="" and sub.."  /  " or "")..f.tabs[a.tab] end
            local compact=c.style==2 or sub==""
            local label=a.name..(c.style==2 and c.ranks and a.rank~="" and "  "..a.rank or "")
            b.title:SetText((a.passive and UI.textTint(c.passiveTint,muted) or UI.textTint(c.ink,"|cffe3efff"))..label)
            b.sub:SetText(UI.textTint(c.rankTint,tone[2])..sub)
            for _,t in ipairs({b.title,b.sub}) do
                t:ClearAllPoints();t:SetWidth(math.max(10,w-icon-25))
                t:SetPoint("LEFT",icon+10,t==b.title and (compact and 0 or 9) or -9)
                panelFont(t,c,t==b.title and c.fontSize or math.max(10,c.fontSize-2),false)
            end
            show(b.title,not icons);show(b.sub,not icons and not compact);show(b.star,c.stars and a.star)
            if b.assigned~=a or b.casting~=c.casting then
                b.assigned=a;b.casting=c.casting
                b:SetAttribute("type1",c.casting and not a.passive and "spell" or nil)
                b:SetAttribute("spell",a.name..(a.rank~="" and "("..a.rank..")" or ""))
            end
            b:Show()
        end
        for i=f.visible+1,#f.cells do f.cells[i]:Hide();f.cells[i].spellData=nil end
        if not selected then f.pinned=nil end
        if f.visible>0 then inspect(selected or f.cells[1]) else f.info:Hide();f.chosen=nil end
        if f.mods and f.mods:IsShown() then UI.bookSources(f,f.chosen,true) end
        tickTimers()
    end
    local function native(kind)
        if f and not locked() then f:Hide() end
        if ToggleSpellBook then ToggleSpellBook(kind or playerBook)
        elseif SpellbookMicroButton and SpellbookMicroButton.Click then SpellbookMicroButton:Click() end
    end
    local function build()
        gate=CreateFrame("Frame",nil,UIParent);gate:SetAllPoints(UIParent)
        if RegisterStateDriver then RegisterStateDriver(gate,"visibility","[combat] hide; show") end
        f=CreateFrame("Frame","EchoLedgerSpellbook",gate)
        f.cells={};f.tab=1;f.page=1;f.query="";f.visible=0
        f:SetFrameStrata("HIGH");f:SetPoint("CENTER");f:SetSize(620,466)
        f:EnableMouse(true);f:SetMovable(true);f:SetClampedToScreen(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function(self) if not locked() then self:StartMoving() end end)
        f:SetScript("OnDragStop",function(self) if not locked() then self:StopMovingOrSizing() end end)
        f.bg=fill(f,.017,.031,.052,.99);f.edge=rect(f,0,0,620,2,.25,.86,.74)
        f.title=text(f,14,13,214,"LEFT","GameFontNormal")
        f.settings=UI.iconButton(f,44,9,24,"cog",function() UI.quickPanel("spellbook") end,"Spellbook settings")
        f.original=button(f,80,10,78,function() native(f.tabs[f.tab]=="Pet" and petBook or playerBook) end,true)
        caption(f.original,"Native","Original spellbook")
        caption(button(f,9,10,28,function() f:Hide() end,true),"X")
        f.nav={};f.filters={}
        f.view=button(f,165,10,78,function(_,mouse)
            UI.remember();local c=shared.db.hud.spellbook
            c.style=(c.style-1+(mouse=="RightButton" and -1 or 1))%3+1
            UI.paintBook(true)
        end,true)
        f.view:RegisterForClicks("LeftButtonUp","RightButtonUp");fill(f.view,.048,.095,.15)
        f.mode=button(f,248,10,70,function()
            UI.remember();local c=shared.db.hud.spellbook;c.casting=not c.casting
            UI.paintBook(true)
        end,true)
        f.mode.keepColor=true;fill(f.mode,.048,.095,.15)
        f.title:SetWidth(102)
        f.category=button(f,116,11,166,function(_,mouse)
            choose((f.tab-1+(mouse=="RightButton" and -1 or 1))%#f.tabs+1)
        end)
        f.category:RegisterForClicks("LeftButtonUp","RightButtonUp")
        f.category.keepColor=true;f.category.label:SetJustifyH("LEFT")
        f.field=rect(f,14,45,300,28,.046,.09,.13)
        f.prompt=text(f,24,50,164);f.prompt:SetText(muted.."Search spells")
        local search=CreateFrame("EditBox",nil,f);f.search=search;search:SetPoint("TOPLEFT",23,-45)
        search:SetSize(190,28);search:SetAutoFocus(false);search:SetFontObject(GameFontHighlightSmall)
        search:SetScript("OnTextChanged",function(self)
            if f.clearing then return end
            f.jump=nil;f.query=(self:GetText() or ""):lower();f.page=1;f.focusKey=nil;f.chosen=nil;f.pinned=nil;UI.paintBook()
        end)
        search:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
        search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        caption(button(f,287,48,22,function() search:SetText("");search:ClearFocus() end,true),"X")
        for i,label in ipairs({"All","Active","Passive"}) do
            local w=({40,59,68})[i]
            local b=button(f,({237,176,106})[i],45,w,function()
                UI.remember();shared.db.hud.spellbook.passive=i~=2
                choose(nil,i)
                if UI.spellbookMenu and UI.spellbookMenu:IsShown() then UI.spellbookMenu:paint() end
            end,true)
            b.name=label;b.keepColor=true;b:SetHeight(28)
            b.label:ClearAllPoints();b.label:SetPoint("CENTER")
            b.bg=fill(b,.05,.11,.15)
            b.line=rect(b,0,26,w,2,.36,.91,.77);b.line:SetDrawLayer("ARTWORK")
            f.filters[i]=b
        end
        f.ranks=button(f,14,45,85,function()
            f.jump=nil
            if f.focusKey then compare(f.chosen);return end
            UI.remember();local c=shared.db.hud.spellbook;c.highest=not c.highest
            f.page=1;UI.paintBook(true)
        end,true)
        f.ranks:SetHeight(28);f.ranks.label:ClearAllPoints();f.ranks.label:SetPoint("CENTER")
        f.ranks.keepColor=true;fill(f.ranks,.055,.14,.17)
        buildInfo()
        f.empty=text(f,0,0,360,"CENTER");f.empty:ClearAllPoints();f.empty:SetPoint("CENTER")
        f.buffs=button(f,0,0,101,function()
            if f.mods and f.mods:IsShown() then f.mods:Hide() else UI.bookSources(f,f.chosen) end
        end)
        f.buffs:ClearAllPoints();f.buffs:SetPoint("BOTTOMLEFT",14,10);fill(f.buffs,.055,.16,.19)
        f.hint=text(f,0,0,415);f.hint:ClearAllPoints();f.hint:SetPoint("BOTTOMLEFT",124,12)
        local function page(d) f.page=(f.page-1+d)%f.pages+1;UI.paintBook(false,"page") end
        f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) page(d>0 and -1 or 1) end)
        f.prev=button(f,0,0,30,function() page(-1) end)
        f.next=button(f,0,0,30,function() page(1) end)
        f.count=text(f,0,0,66,"CENTER")
        for b,x in pairs({[f.prev]=-110,[f.count]=-44,[f.next]=-14}) do
            b:ClearAllPoints();b:SetPoint("BOTTOMRIGHT",x,b==f.count and 12 or 10)
        end
        UI.sheetResize(f,"spellbook",454,320,UI.paintBook)
        f:SetScript("OnHide",function()
            f.pinned=nil;f.jump=nil
            if f.mods then f.mods:Hide() end
            if UI.spellbookMenu then UI.spellbookMenu:Hide() end
            search:ClearFocus()
        end)
        gate:RegisterEvent("SPELLS_CHANGED");gate:RegisterEvent("UNIT_PET");gate:RegisterEvent("PLAYER_REGEN_ENABLED")
        gate:SetScript("OnEvent",function(_,event,unit)
            if event=="UNIT_PET" and unit~="player" then return end
            if event~="PLAYER_REGEN_ENABLED" then UI.invalidateReferences() end
            if event=="PLAYER_REGEN_ENABLED" and f:IsShown() then
                if f.sizing then f:StopMovingOrSizing();f.sizing=nil end
                f:Hide()
            end
            dirty()
        end)
        f:SetScript("OnUpdate",function(self,dt)
            if locked() then return end
            self.clock=(self.clock or 0)+dt
            if self.dirty and not self.sizing then UI.paintBook()
            elseif self.clock>=.2 and shared.db.hud.spellbook.timers then self.clock=0;tickTimers() end
        end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerSpellbook") end
    end
    function UI.openBookSpell(ref)
        if not shared.db.customWindows then native(ref.kind);return true end
        if locked() then say("Open the spellbook after combat.");return false end
        if not (GetNumSpellTabs and GetSpellTabInfo and GetSpellName and GetSpellTexture) then return false end
        if not f then build();f:Hide();dirty() end
        if f.dirty then rebuild() end
        local name=ref.spell and GetSpellInfo(ref.spell) or ref.name
        local target
        for _,a in ipairs(f.list) do
            if a.name==name and (not ref.kind or a.kind==ref.kind) then
                target=a
                if ref.spell and GetSpellLink then
                    local link=GetSpellLink(a.id,a.kind) or ""
                    if tonumber(link:match("spell:(%d+)"))==ref.spell then break end
                end
            end
        end
        if not target then say("Spell is not in your current spellbook.");return false end
        UI.switchSheet()
        f.clearing=true;f.search:SetText("");f.search:ClearFocus();f.clearing=nil
        f.tab=target.tab;f.filter=1;f.query="";f.page=1;f.focusKey=nil
        f.jump=target;f.chosen=target;f.pinned=target
        f:Show();UI.paintBook(true);UI.bookSources(f,target)
        return true
    end
    function UI.toggleBook(_,mouse)
        if not shared.db.customWindows then native();return end
        if mouse=="RightButton" or locked() or not (GetNumSpellTabs and GetSpellTabInfo and GetSpellName and GetSpellTexture) then
            native();return
        end
        if f and f:IsShown() then f:Hide();return end
        if SpellBookFrame and SpellBookFrame:IsShown() then native(SpellBookFrame.bookType);return end
        UI.switchSheet()
        if not f then build();dirty() end
        f:Show();UI.paintBook(true)
    end
    function UI.bindBook(enabled)
        if not GetBindingKey or not SetOverrideBindingClick or not ClearOverrideBindings or not GetSpellName then return end
        if not binding then
            binding=CreateFrame("Button","EchoLedgerBookKey",UIParent)
            binding:RegisterForClicks("LeftButtonUp");binding:SetScript("OnClick",UI.toggleBook)
        end
        local keys={GetBindingKey("TOGGLESPELLBOOK")}
        local stamp=tostring(enabled)..table.concat(keys,",")
        if binding.stamp==stamp then return end
        binding.stamp=stamp
        if binding.bound then ClearOverrideBindings(binding);binding.bound=nil end
        if enabled then
            for _,key in ipairs(keys) do
                if not GetBindingAction or GetBindingAction(key,true)=="TOGGLESPELLBOOK" then
                    SetOverrideBindingClick(binding,false,key,"EchoLedgerBookKey","LeftButton")
                    binding.bound=true
                end
            end
        elseif f then f:Hide() end
    end
end
UI.initBook()

end)
