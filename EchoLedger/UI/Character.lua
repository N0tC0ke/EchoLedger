EchoLedgerModule("Character", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local number=shared.number
local pct=shared.pct
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local optional=shared.optional
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local panelFont=shared.panelFont
local nativeCharacter=shared.nativeCharacter

function UI.initPaper()
    local sheet,binding
    local slots={1,2,3,15,5,4,19,9,10,6,7,8,11,12,13,14,16,17,18}
    local labels={"Head","Neck","Shoulder","Shirt","Chest","Waist","Legs","Feet","Wrist","Hands","Ring","Ring","Trinket","Trinket","Back","Main","Off","Ranged","Tabard"}
    local groups={"Melee","Spells","Defense","Ranged"}
    local weights={1,.5625,.75,0,1,.75,1,.75,.5625,.75,.5625,.5625,.5625,.5625,.5625,1,1,.3164,0}
    -- Approximate Wrath item budget. Server-specific scaling and heirloom
    -- curves may differ. Never count cosmetics or missing item metadata.
    local function itemScore(id,l,q,equip)
        if not q or not l or not weights[id] then return 0 end
        local w=equip=="INVTYPE_2HWEAPON" and 2 or weights[id]
        if select(2,UnitClass("player"))=="HUNTER" then
            if id==18 then w=w*5.3224 elseif id==16 or id==17 then w=w*.3164 end
        end
        if q==7 then q=3;l=math.floor(UnitLevel("player")*1.35) end
        local factor=q==5 and 1.3 or q<2 and .005 or 1
        local a,b
        if l>120 then
            if q>=4 then a,b=91.45,.65 elseif q==3 then a,b=81.375,.8125 else a,b=73,1 end
        else
            if q>=4 then a,b=26,1.2 elseif q==3 then a,b=0,2 else a,b=8,2 end
        end
        return math.max(0,math.floor(1.8618*w*factor*(l-a)/b))
    end
    local art={Strength="Ability_Warrior_StrengthOfArms",Agility="Ability_Rogue_QuickRecovery",Stamina="Spell_Holy_WordFortitude",
        Intellect="Spell_Holy_MagicalSentry",Spirit="Spell_Holy_DivineSpirit",Armor="INV_Chest_Plate04",Damage="INV_Sword_04",
        Speed="Ability_Rogue_Sprint",Power="Ability_Warrior_BattleShout",Hit="Ability_Marksmanship",Crit="Ability_CriticalStrike",
        Expertise="Ability_Parry",Haste="Spell_Nature_BloodLust",Dodge="Spell_Nature_Invisibilty",Parry="Ability_Parry",
        Block="Ability_Defend",Fire="Spell_Fire_FlameBolt",Frost="Spell_Frost_FrostBolt02",Nature="Spell_Nature_Lightning",
        Holy="Spell_Holy_HolyBolt",Shadow="Spell_Shadow_ShadowBolt",Arcane="Spell_Arcane_Arcane01",Healing="Spell_Holy_Heal"}
    local statColors={"|cffff8874","|cff9fe870","|cffffcd73","|cff85caff","|cffc2a2ff","|cffb4c6de"}
    local combatColors={"|cffffad68","|cff88cbff","|cff72ebbb","|cffb0e47d"}
    local function native(tab)
        if sheet then sheet:Hide() end
        if tab and ToggleCharacter then ToggleCharacter(tab) else nativeCharacter() end
    end
    local explanations={
        Strength="Contributes to attack power and shield block value depending on class.",
        Agility="Contributes to armor, dodge and critical strikes. Attack power gains depend on class.",
        Stamina="Increases maximum health.",Intellect="Increases mana and spell critical chance for mana users.",
        Spirit="Contributes to health and mana regeneration. Regeneration while casting depends on your build.",
        Armor="Reduces incoming physical damage. The reduction depends on attacker level.",
        Damage="Weapon damage range per normal hit before target mitigation.",
        Speed="Seconds between normal attacks. A lower value means faster swings.",
        Power="Attack power increases weapon damage and abilities that scale with attack power.",
        Hit="Additional chance to hit from hit rating. This is not your total chance to hit.",
        Crit="Chance to deal a critical strike before target-specific modifiers.",
        Haste="Attack speed bonus from haste rating.",Expertise="Reduces the chance for enemies to dodge or parry your attacks.",
        Dodge="Chance to avoid an eligible attack by dodging.",Parry="Chance to deflect an eligible attack.",
        Block="Chance to reduce an incoming hit with your shield.",Healing="Bonus healing before individual spell scaling.",
        Attributes="Current primary stats and armor, including equipment and active effects.",
        ["Item level"]="Average level of equipped items, excluding shirt and tabard.",
        GearScore="GearScoreLite when available. Est. GS is an estimate based on item level, quality and slot.",
        Durability="Remaining durability across equipment. Broken items lose their benefits until repaired.",
        Health="Current and maximum health.",Resource="Current and maximum class resource."
    }
    local function statTip(self)
        if not UI.tips("paper") then return end
        local k=self.key
        if not k then return end
        local group=self.combat and groups[shared.db.hud.paper.stats]
        local tip=explanations[k] or (k:find(" res$") and "Resistance against "..k:gsub(" res$","").." damage. This value is not a percentage."
            or "Bonus "..k.." spell damage before individual spell scaling.")
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText((group and group.."  /  " or "")..k)
        if self.value then GameTooltip:AddLine(tostring(self.value),.4,1,.85) end
        GameTooltip:AddLine(tip,.86,.92,1,true)
        if self.attr and self.attr<=5 then
            local base,_,plus,minus=UnitStat("player",self.attr)
            if base and plus and minus then GameTooltip:AddLine("Base "..base.."    +"..plus.."    "..minus,.68,.8,.93) end
        end
        GameTooltip:Show()
    end
    local function hoverStat(parent,k,x,y,w,h,anchor)
        local b=CreateFrame("Frame",nil,parent);b.key=k;b:EnableMouse(true)
        if anchor then b:SetAllPoints(anchor) else b:SetPoint("TOPLEFT",x,-y);b:SetSize(w,h) end
        b:SetScript("OnEnter",statTip);b:SetScript("OnLeave",UI.clearHelp)
        return b
    end
    local fits={HEAD=1,NECK=2,SHOULDER=3,BODY=4,CHEST=5,ROBE=5,WAIST=6,LEGS=7,FEET=8,WRIST=9,HAND=10,
        FINGER=11,TRINKET=13,CLOAK=15,WEAPON=16,WEAPONMAINHAND=16,["2HWEAPON"]=16,WEAPONOFFHAND=17,
        SHIELD=17,HOLDABLE=17,RANGED=18,RANGEDRIGHT=18,THROWN=18,RELIC=18,TABARD=19}
    local function candidates(id)
        local list={}
        for bag=0,NUM_BAG_SLOTS or 4 do
            for index=1,GetContainerNumSlots(bag) or 0 do
                local link=GetContainerItemLink(bag,index)
                if link then
                    local name,_,q,level,req,_,kind,_,loc,icon=GetItemInfo(link)
                    local key=loc and loc:gsub("^INVTYPE_","")
                    local dest=fits[key]
                    if name and (dest==id or id==12 and dest==11 or id==14 and dest==13 or id==17 and
                        ((key=="WEAPON" and CanDualWield and CanDualWield()) or (key=="2HWEAPON" and type(TitanGrip)=="function" and TitanGrip()))) then
                        list[#list+1]={bag=bag,index=index,link=link,name=name,q=q,level=level or 0,req=req or 0,kind=kind,icon=icon,loc=loc}
                    end
                end
            end
        end
        table.sort(list,function(a,b) if a.level==b.level then return a.name<b.name end return a.level>b.level end)
        return list
    end
    local function picker(id,page)
        local p=sheet.picker
        if not p then
            p=CreateFrame("Frame",nil,sheet);sheet.picker=p;p.rows={}
            p:SetSize(356,344);p:SetPoint("RIGHT",sheet,"RIGHT",-5,0)
            p:SetFrameLevel(sheet:GetFrameLevel()+30);p:EnableMouse(true);fill(p,.016,.034,.057,1)
            p.title=text(p,10,9,306);p.current=text(p,10,32,334)
            p.status=text(p,48,314,260,"CENTER")
            caption(button(p,320,6,30,function() p:Hide() end),"X")
            caption(button(p,8,312,34,function() picker(p.slot,p.page-1) end),"<")
            caption(button(p,313,312,34,function() picker(p.slot,p.page+1) end),">")
            p:EnableMouseWheel(true);p:SetScript("OnMouseWheel",function(_,d) picker(p.slot,p.page-d) end)
            for i=1,6 do
                local row=button(p,7,56+(i-1)*42,342,function(self)
                    if HandleModifiedItemClick then HandleModifiedItemClick(self.item.link) end
                end)
                p.rows[i]=row;row.label:Hide();row:SetHeight(39);fill(row,.043,.082,.126)
                row.art=rect(row,4,3,33,33,1,1,1);row.art:SetDrawLayer("ARTWORK")
                row.name=text(row,42,2,225);row.note=text(row,42,20,225)
                row:SetScript("OnEnter",function(self)
                    if UI.tips("paper") then
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetHyperlink(self.item.link);GameTooltip:Show()
                        if GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem() end
                    end
                end)
                row.equip=button(row,270,8,65,function()
                    local a=row.item
                    if locked() or not a or a.req>UnitLevel("player") then return end
                    if GetContainerItemLink(a.bag,a.index)~=a.link or p.equipped~=GetInventoryItemLink("player",p.slot) then
                        picker(p.slot,1);return say("Equipment changed. Check the refreshed list.")
                    end
                    if (GetCursorInfo and GetCursorInfo()) or not (PickupContainerItem and EquipCursorItem and CursorHasItem and ClearCursor) then return end
                    if GetContainerItemInfo and select(3,GetContainerItemInfo(a.bag,a.index)) then return end
                    PickupContainerItem(a.bag,a.index)
                    if CursorHasItem() then
                        EquipCursorItem(p.slot)
                        if CursorHasItem() then ClearCursor() end
                    end
                    p:Hide();sheet.dirty=true
                end)
                fill(row.equip,.04,.18,.19)
            end
        end
        local items=candidates(id)
        local pages=math.max(1,math.ceil(#items/6))
        p.slot=id;p.page=clamp(page or 1,1,pages)
        p.equipped=GetInventoryItemLink("player",id)
        local name,level
        if p.equipped then name=GetItemInfo(p.equipped);level=select(4,GetItemInfo(p.equipped)) end
        p.title:SetText(shared.mint..labels[id].."   "..muted..#items.." in bags")
        p.current:SetText(muted.."Wearing   "..gold..(level or "-").."  "..(name or (p.equipped and "Loading" or "Empty")))
        p.status:SetText(muted..(#items==0 and "No matching gear in bags" or "Item level    "..p.page.." / "..pages))
        for i,row in ipairs(p.rows) do
            local a=items[(p.page-1)*6+i];row.item=a;show(row,a)
            if a then
                local diff=level and a.level-level
                row.art:SetTexture(a.icon)
                row.name:SetText((ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[a.q] and ITEM_QUALITY_COLORS[a.q].hex or shared.mint)..a.name)
                row.note:SetText(muted.."iLvl "..a.level..(diff and (diff<0 and "|cffff8989" or shared.mint)..("  %+d"):format(diff) or "")..muted.."  "..(a.kind or ""))
                caption(row.equip,a.req>UnitLevel("player") and muted.."Lv "..a.req or shared.mint.."Equip")
            end
        end
        p:Show()
    end
    local function gearTip(b)
        UI.hover(b,true)
        if not UI.tips("paper") then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        if not b.link or not GameTooltip.SetInventoryItem then GameTooltip:SetText(labels[b.slot])
        else GameTooltip:SetInventoryItem("player",b.slot) end
        GameTooltip:AddLine("Click to compare matching items in your bags.",.43,.94,.84,true)
        GameTooltip:Show()
    end
    local function equip(b,mouse)
        if b.link and HandleModifiedItemClick and HandleModifiedItemClick(b.link) then return end
        if locked() then say("Change equipment outside combat.");return end
        if b.link and IsModifiedClick and IsModifiedClick("SOCKETITEM") and SocketInventoryItem then
            SocketInventoryItem(b.slot);return
        end
        if (mouse=="RightButton" or mouse=="LeftButton") and GetContainerItemLink and GetContainerNumSlots and GetItemInfo
            and not (GetCursorInfo and GetCursorInfo()) then
            if sheet.picker and sheet.picker:IsShown() and sheet.picker.slot==b.slot then sheet.picker:Hide() else picker(b.slot) end
            return
        end
        if PickupInventoryItem then PickupInventoryItem(b.slot) end
    end
    local function gear(f,id,x,y)
        local b=CreateFrame("Button",nil,f);b:SetSize(42,42);b:SetPoint("TOPLEFT",x,-y)
        b.slot=id;f.gear[id]=b
        b.edge=fill(b,.1,.16,.22);b.back=rect(b,1,1,40,40,.033,.063,.096)
        b.icon=rect(b,2,2,38,38,1,1,1);b.icon:SetDrawLayer("ARTWORK")
        if b.icon.SetTexCoord then b.icon:SetTexCoord(.065,.935,.065,.935) end
        b.empty=text(b,0,12,42,"CENTER");b.empty:SetText(muted..labels[id]:sub(1,5))
        b.mask=rect(b,2,23,38,16,.01,.02,.03,.87);b.mask:SetDrawLayer("ARTWORK",1)
        b.level=text(b,1,22,40,"CENTER")
        b.wear=rect(b,1,39,40,3,.2,.9,.6);b.wear:SetDrawLayer("OVERLAY")
        UI.highlight(b);b:RegisterForClicks("AnyUp");b:RegisterForDrag("LeftButton")
        b:SetScript("OnEnter",gearTip);b:SetScript("OnLeave",UI.leaveButton)
        b:SetScript("OnClick",equip);b:SetScript("OnDragStart",function(self) equip(self) end);b:SetScript("OnReceiveDrag",function(self) equip(self) end)
    end
    local function build()
        local f=CreateFrame("Frame","EchoLedgerCharacterSheet",UIParent)
        sheet=f;f:SetFrameStrata("HIGH");f:SetSize(636,468);f:SetPoint("CENTER")
        f:SetMovable(true);f:EnableMouse(true);f:SetClampedToScreen(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function(self) self:StartMoving() end)
        f:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        f:SetScript("OnHide",function() if f.picker then f.picker:Hide() end;if UI.paperMenu then UI.paperMenu:Hide() end end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerCharacterSheet") end
        f.bg=fill(f,.017,.031,.052,.99);f.edge=rect(f,0,0,636,2,.25,.86,.74)
        f.name=text(f,14,11,346,"LEFT","GameFontNormal")
        f.info=text(f,14,32,346)
        f.settings=UI.iconButton(f,44,10,24,"cog",function() UI.quickPanel("paper") end,"Character settings")
        caption(button(f,9,11,32,function() f:Hide() end,true),"X")
        f.original=button(f,76,11,78,function() native() end,true)
        caption(f.original,"Native","Original character window")
        caption(button(f,160,11,72,function() UI.records(1) end,true),"Skills")
        f.gear={};f.lines={}
        for i,id in ipairs(slots) do
            if i<=16 then gear(f,id,i<=8 and 13 or 342,59+((i-1)%8)*46)
            else gear(f,id,132+(i-17)*46,376) end
        end
        f.stage=rect(f,61,59,275,309,.029,.063,.089)
        local m=CreateFrame("PlayerModel",nil,f);f.model=m
        m:SetSize(275,309);m:SetPoint("TOPLEFT",61,-59)
        f.left=button(f,75,386,45,function() m:SetFacing(m:GetFacing()+.4) end)
        f.right=button(f,276,386,45,function() m:SetFacing(m:GetFacing()-.4) end)
        caption(f.left,"<","Rotate left");caption(f.right,">","Rotate right")
        f.vitals=text(f,66,182,264,"CENTER","GameFontNormal")
        f.power=text(f,66,206,264,"CENTER")
        local stats=CreateFrame("Frame",nil,f);f.stats=stats
        stats:SetPoint("TOPRIGHT",-13,-59);stats:SetSize(228,380)
        f.card=rect(stats,0,0,228,48,.053,.113,.154)
        text(stats,8,5,45):SetText(muted.."iLvl")
        f.itemLevel=text(stats,49,5,43,"LEFT","GameFontNormal")
        f.score=text(stats,91,5,129,"RIGHT","GameFontNormal")
        f.condition=text(stats,8,26,210)
        f.tab=button(f,395,273,228,function(_,mouse)
            local c=shared.db.hud.paper;UI.remember();c.stats=(c.stats-1+(mouse=="RightButton" and -1 or 1))%4+1
            UI.paintPaper()
        end)
        f.tab:RegisterForClicks("LeftButtonUp","RightButtonUp");fill(f.tab,.043,.15,.19)
        text(stats,8,55,200):SetText(muted.."ATTRIBUTES")
        hoverStat(stats,"Attributes",0,-55,228,18)
        hoverStat(stats,"Item level",0,0,92,24)
        hoverStat(stats,"GearScore",92,0,136,24)
        hoverStat(stats,"Durability",0,-24,228,24)
        f.healthTip=hoverStat(f,"Health",0,0,264,22)
        f.powerTip=hoverStat(f,"Resource",0,0,264,22)
        for i=1,13 do
            local row=hoverStat(stats,nil,0,0,228,20);row.attr=i;row.combat=i>6
            row.bg=fill(row,.037,.067,.1)
            row.icon=rect(row,4,2,16,16,1,1,1);row.icon:SetDrawLayer("ARTWORK")
            row[1]=text(row,25,1,106);row[2]=text(row,133,1,88,"RIGHT")
            UI.fonts[row[1]]=nil;UI.fonts[row[2]]=nil
            f.lines[i]=row
        end
        f.hint=text(f,14,440,608)
        f.hint:SetText(muted.."Click a slot to compare gear   /   Drag to equip   /   Shift-click to link")
        UI.sheetResize(f,"paper",636,468,UI.paintPaper)
        f:SetScript("OnUpdate",function(self,dt)
            self.elapsed=(self.elapsed or 0)+dt
            if self.elapsed>=1 or self.dirty then
                self.elapsed=0;local dirty=self.dirty;self.dirty=nil;UI.paintPaper(dirty)
            end
        end)
    end
    local function layout(f,c)
        local function at(o,x,y,w,h)
            o:ClearAllPoints();o:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y)
            if w then o:SetSize(w,h) end
        end
        local area=c.width-252
        local size=math.min(c.gearSize,math.floor((c.height-87)/8))
        local dy=(c.height-105-size)/7
        local mid=area/2
        for i,id in ipairs(slots) do
            local b=f.gear[id]
            local x=i<=8 and 13 or area-size-2
            local y=59+((i-1)%8)*dy
            if i>=17 then x=mid-size/2+(i-18)*(size+4);y=c.height-size-50 end
            at(b,x,y,size,size);b.back:SetSize(size-2,size-2);b.icon:SetSize(size-4,size-4)
            b.empty:SetWidth(size);b.level:SetWidth(size-2)
            b.mask:ClearAllPoints();b.mask:SetPoint("BOTTOM",0,3);b.mask:SetWidth(size-4)
            b.level:ClearAllPoints();b.level:SetPoint("BOTTOM",0,2)
            b.wear:ClearAllPoints();b.wear:SetPoint("BOTTOMLEFT",1,0)
        end
        local x,y=19+size,c.height-size-50
        at(f.stage,x,59,area-x-size-8,y-66);at(f.model,x,59,area-x-size-8,y-66)
        at(f.left,mid-size*1.5-55,y+(size-22)/2);at(f.right,mid+size*1.5+10,y+(size-22)/2)
        at(f.healthTip,mid-132,y/2);at(f.powerTip,mid-132,y/2+24)
        at(f.vitals,mid-132,y/2);at(f.power,mid-132,y/2+24);at(f.hint,14,c.height-28)
        local step=(c.height-190)/13
        at(f.tab,c.width-241,138+6*step)
        for i,row in ipairs(f.lines) do
            local top=134+(i-1)*step+(i>6 and 32 or 0)
            at(row,c.width-241,top,228,step-1)
            show(row.bg,c.stripes and i%2==1);show(row.icon,c.statIcons)
            row[1]:ClearAllPoints();row[1]:SetPoint("LEFT",c.statIcons and 25 or 7,0)
            row[2]:ClearAllPoints();row[2]:SetPoint("RIGHT",-7,0)
            row.icon:ClearAllPoints();row.icon:SetPoint("LEFT",4,0)
            for j=1,2 do panelFont(row[j],c,c.fontSize,false) end
        end
    end
    local function range(lo,hi)
        return lo and hi and (number(lo).."-"..number(hi)) or "–"
    end
    function UI.paintPaper(gearChanged)
        local f=sheet
        if not f or not f:IsShown() then return end
        local c=shared.db.hud.paper
        local tone=palette[c.accent-1] or palette[shared.db.hud.accent]
        if gearChanged then
            UI.sheetStyle(f,c);layout(f,c)
            if f.sizing then
                if UI.paperMenu and UI.paperMenu:IsShown() then UI.paperMenu:paint() end
                return
            end
            f.card:SetTexture(tone[3]*.13,tone[4]*.13,tone[5]*.13,.96)
            f.stage:SetTexture(tone[3]*.075,tone[4]*.075,tone[5]*.075,.84)
            f.name:SetText(tone[2]..UnitName("player").."|r   "..gold.."Lv "..UnitLevel("player"))
            local spec,points="",0
            if GetNumTalentTabs and GetTalentTabInfo then
                for i=1,GetNumTalentTabs() do
                    local name,_,n=GetTalentTabInfo(i)
                    if type(n)=="number" and n>points then spec=(name or "").." ";points=n end
                end
            end
            f.info:SetText(muted..spec..(UnitClass("player") or ""))
            local model=c.model and f.model.SetUnit
            show(f.model,model);show(f.left,model and f.model.GetFacing);show(f.right,model and f.model.GetFacing)
            show(f.healthTip,not model);show(f.powerTip,not model)
            show(f.vitals,not model);show(f.power,not model)
            if model and not f.sizing then
                local angle=f.model.GetFacing and f.model:GetFacing()
                f.model:SetUnit("player")
                if angle and f.model.SetFacing then f.model:SetFacing(angle) end
            end
            local total,n,wear,maxWear,score=0,0,0,0,0
            f.waiting=false
            for id,b in pairs(f.gear) do
                b.link=GetInventoryItemLink("player",id)
                local tex=GetInventoryItemTexture("player",id)
                local level,quality
                if b.link and GetItemInfo then
                    local _,_,q,l,_,_,_,_,equip=GetItemInfo(b.link);level=l;quality=q
                    score=score+itemScore(id,l,q,equip)
                    if not level then f.waiting=true end
                    if id~=4 and id~=19 and level then total=total+level;n=n+1 end
                end
                show(b.icon,tex);show(b.empty,not tex)
                if tex then b.icon:SetTexture(tex) end
                if c.quality and quality and GetItemQualityColor then
                    local r,g,blue=GetItemQualityColor(quality);b.edge:SetTexture(r,g,blue)
                else b.edge:SetTexture(.1,.16,.22) end
                show(b.mask,c.levels and level);b.level:SetText(c.levels and level and UI.textTint(c.levelTint,"|cffffffff")..level or "")
                local a,z
                if GetInventoryItemDurability then a,z=GetInventoryItemDurability(id) end
                show(b.wear,c.durability and a and z and z>0)
                if a and z and z>0 then
                    wear=wear+a;maxWear=maxWear+z
                    b.wear:SetWidth(math.max(1,(b:GetWidth()-2)*a/z));b.wear:SetTexture(1-a/z,a/z,.23)
                end
            end
            f.itemLevel:SetText(n>0 and gold..number(total/n) or "–")
            local provider=type(GearScoreLite)=="table" and GearScoreLite.GetScore
            local label="Est. GS "
            if provider and c.gearScore then
                local ok,v,_,complete=pcall(provider,"player")
                if ok and type(v)=="number" and complete~=false then score=v;label="GS " end
            end
            f.score:SetText(c.gearScore and tone[2]..label..(f.waiting and "..." or number(score)) or "")
            f.condition:SetText(muted.."Durability   "..(maxWear>0 and pct(100*wear/maxWear) or "–"))
        end
        f.vitals:SetText(shared.mint.."Health   "..number(UnitHealth("player")).." / "..number(UnitHealthMax("player")))
        f.power:SetText("Power   "..number(UnitPower("player")).." / "..number(UnitPowerMax("player")))
        local function stat(i,k,v)
            local row=f.lines[i];row.key=k;row.value=v
            local color=i<=6 and UI.textTint(c.baseTint,statColors[i]) or UI.textTint(c.combatTint,combatColors[c.stats])
            row[1]:SetText(UI.textTint(c.ink,c.coded and color or "|cffe3efff")..k)
            row[2]:SetText(UI.textTint(c.valueTint,c.coded and c.ink~=1 and color or tone[2])..v)
            if c.statIcons and row.art~=k then
                row.art=k;row.icon:SetTexture("Interface\\Icons\\"..(art[k:gsub(" res$","")] or "INV_Misc_Book_09"))
            end
        end
        for i,k in ipairs({"Strength","Agility","Stamina","Intellect","Spirit"}) do stat(i,k,number(select(2,UnitStat("player",i)))) end
        stat(6,"Armor",number(select(2,UnitArmor("player"))))
        caption(f.tab,tone[2].."<   "..groups[c.stats].."   >","Cycle stat groups")
        if c.stats==1 then
            local lo,hi
            if UnitDamage then lo,hi=UnitDamage("player") end
            local speed=optional(UnitAttackSpeed,"player")
            local base,pos,neg=UnitAttackPower("player")
            stat(7,"Damage",range(lo,hi));stat(8,"Speed",speed and ("%.2fs"):format(speed) or "–")
            stat(9,"Power",number(base+pos+neg));stat(10,"Hit",pct(optional(GetCombatRatingBonus,CR_HIT_MELEE or 6)))
            stat(11,"Crit",pct(optional(GetCritChance)));stat(12,"Expertise",number(optional(GetExpertise)))
            stat(13,"Haste",pct(optional(GetCombatRatingBonus,CR_HASTE_MELEE or 18)))
        elseif c.stats==2 then
            for i,k in ipairs({"Holy","Fire","Nature","Frost","Shadow","Arcane"}) do stat(i+6,k,number(optional(GetSpellBonusDamage,i+1))) end
            stat(13,"Healing",number(optional(GetSpellBonusHealing)))
        elseif c.stats==3 then
            stat(7,"Dodge",pct(optional(GetDodgeChance)));stat(8,"Parry",pct(optional(GetParryChance)))
            stat(9,"Block",pct(optional(GetBlockChance)))
            for i,k in ipairs({"Fire","Nature","Frost","Shadow"}) do stat(i+9,k.." res",number(select(2,UnitResistance("player",i+1)))) end
        else
            local speed,lo,hi
            if UnitRangedDamage then speed,lo,hi=UnitRangedDamage("player") end
            local base,pos,neg
            if UnitRangedAttackPower then base,pos,neg=UnitRangedAttackPower("player") end
            stat(7,"Damage",range(lo,hi));stat(8,"Speed",speed and ("%.2fs"):format(speed) or "–")
            stat(9,"Power",number(base and base+(pos or 0)+(neg or 0)))
            stat(10,"Crit",pct(optional(GetRangedCritChance)));stat(11,"Hit",pct(optional(GetCombatRatingBonus,CR_HIT_RANGED or 7)))
            stat(12,"Haste",pct(optional(GetCombatRatingBonus,CR_HASTE_RANGED or 19)))
            stat(13,"Agility",number(select(2,UnitStat("player",2))))
        end
        if gearChanged and UI.paperMenu and UI.paperMenu:IsShown() then UI.paperMenu:paint() end
    end
    function UI.togglePaper(_,mouse)
        if not shared.db.customWindows then native();return end
        if mouse=="RightButton" or not GetInventoryItemLink or not GetInventoryItemTexture then native();return end
        if sheet and sheet:IsShown() then sheet:Hide();return end
        if CharacterFrame and CharacterFrame:IsShown() then
            if HideUIPanel then HideUIPanel(CharacterFrame) else CharacterFrame:Hide() end
            return
        end
        UI.switchSheet()
        if not sheet then build() end
        sheet:Show();UI.paintPaper(true)
    end
    function UI.bindPaper(enabled)
        if not GetBindingKey or not SetOverrideBindingClick or not ClearOverrideBindings or not GetInventoryItemLink then return end
        if not binding then
            binding=CreateFrame("Button","EchoLedgerPaperKey",UIParent)
            binding:RegisterForClicks("LeftButtonUp");binding:SetScript("OnClick",UI.togglePaper)
        end
        local keys={GetBindingKey("TOGGLECHARACTER0")}
        local stamp=tostring(enabled)..table.concat(keys,",")
        if binding.stamp==stamp then return end
        binding.stamp=stamp
        if binding.bound then ClearOverrideBindings(binding);binding.bound=nil end
        if enabled then
            for _,key in ipairs(keys) do
                if not GetBindingAction or GetBindingAction(key,true)=="TOGGLECHARACTER0" then
                    SetOverrideBindingClick(binding,false,key,"EchoLedgerPaperKey","LeftButton")
                    binding.bound=true
                end
            end
        elseif sheet then sheet:Hide() end
    end
end
UI.initPaper()

end)
