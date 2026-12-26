EchoLedgerModule("Inventory", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local place=shared.place
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local frame=shared.frame
local panelFont=shared.panelFont
local screenRect=shared.screenRect
local report=shared.report
local tiles=shared.tiles
local capacity=shared.capacity
local menu=shared.menu

local bags,bagKeys
-- Keep integer groups exact when space permits. Compact labels never use scientific notation.
function UI.amount(n,room)
    local digits=("%.0f"):format(n)
    local full=digits:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
    if n<1000000 and #full<=room then return full,full end
    local groups={}
    local left=n
    for i,unit in ipairs({"t","b","m","k",""}) do
        local base=1000^(5-i)
        local part=math.floor(left/base)
        if part>0 then groups[#groups+1]=("%.0f"):format(part)..unit end
        left=left%base
    end
    local exact=table.concat(groups," ")
    if n>=1000000 and #exact<=room then return exact,full end
    if n<1000 then return digits,full end
    local places=room>=6 and 2 or room>=5 and 1 or 0
    local index=1
    while index<4 and n>=1000^index*(1000-.5/10^places) do index=index+1 end
    local short=(("%."..places.."f"):format(n/1000^index)):gsub("(%..-)0+$","%1"):gsub("%.$","")
    return short..("kmbt"):sub(index,index),full
end
function UI.cash(copper,room)
    local g,full=UI.amount(math.floor(copper/10000),math.max(3,room-9))
    if g:find("[kmbt]$") then g=g.." " end
    local s,c=math.floor(copper/100)%100,copper%100
    local label=("|cffffce7d%sg|r |cffd1deeb%02ds|r |cfff19a62%02dc|r"):format(g,s,c)
    return label,#g+9,("%sg %02ds %02dc"):format(full,s,c)
end
local function bagButton(parent,x,y,w,label,fn,right)
    local b=button(parent,x,y,w,fn,right)
    b.bg=UI.chromeFill(b,"control")
    caption(b,label,label)
    return b
end
-- Measure adjacent controls only when scaling or starting an edge drag.
-- All measurements use UIParent units, including individually scaled menu tiles.
local function bagBounds(f)
    local l,r,b,t=screenRect(f)
    if not l then return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local tolerance=math.max(8,shared.db.hud.edgeSnap+shared.db.hud.barGap)
    local box={left=l,right=r,bottom=b,top=t,sw=sw,sh=sh,minX=0,maxX=sw}
    local function avoid(control)
        local left,right,bottom,top=screenRect(control)
        if not left or math.min(t,top)-math.max(b,bottom)<1 then return end
        if left>=r-2 and left-r<=tolerance then
            box.maxX=math.min(box.maxX,r,left)
            box.pinRight=true
        elseif right<=l+2 and l-right<=tolerance then
            box.minX=math.max(box.minX,l,right)
            box.pinLeft=true
        end
    end
    for i=1,6 do avoid(UI.widgets["bar"..i]) end
    for _,tile in pairs(tiles) do avoid(tile) end
    if b<=tolerance then box.pinBottom=true end
    return box
end
local function bagZoom(delta)
    UI.remember()
    local c=shared.db.hud.inventory
    c.scale=delta==0 and 100 or clamp(c.scale+delta,55,150)
    UI.refreshBags();UI.sync(true)
end
local function turnPage(d)
    if bags and bags.pages and bags.pages>1 then
        bags.page=((bags.page or 1)-1+d)%bags.pages+1
        UI.refreshBags()
    end
end
-- Ebonhold uses the random property field of the individual item link.
-- The same item ID can occur in multiple slots with different affixes.
do
    local ranks,source
    local states={
        new={"!","Unknown affix",1,.53,.17,"unknown new"},
        upgrade={"+","Higher affix rank",.43,1,.54,"upgrade higher"},
        known={"A","Learned affix",.44,.78,1,"learned known"}
    }
    function UI.affixChanged()
        source=nil
        if bags and bags:IsShown() then UI.bagDirty=true end
    end
    function UI.bagAffix(link)
        if not link or not ExtractionService then return end
        local map=ExtractionService.affixByEnchant
        if not map then return end
        local key=link:match("item:%d+:%-?%d*:%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%d+)")
        local id=tonumber(key)
        local a=id and id>0 and map[id]
        if not a or not a.familyId then return end
        if source~=map then
            ranks={};source=map
            for _,entry in pairs(map) do
                local family=entry.familyId
                if family and (entry.learned or (entry.id and IsSpellKnown and IsSpellKnown(entry.id))) then
                    ranks[family]=math.max(ranks[family] or 0,entry.rank or 1)
                end
            end
        end
        local known=ranks[a.familyId] or 0
        local state=known==0 and "new" or known<(a.rank or 1) and "upgrade" or "known"
        return a,state
    end
    function UI.markAffix(b,link,enabled)
        local a,state=UI.bagAffix(link)
        b.affix=a;b.affixState=state
        local tag=b.affixTag
        if a then
            local spec=states[state]
            b.search=b.search.." affix "..spec[6].." "..(a.name or ""):lower()
            if enabled then
                if not tag then
                    tag=CreateFrame("Frame",nil,b);b.affixTag=tag
                    -- Keep the outline above the inventory's separate quality tiles.
                    tag:EnableMouse(false);tag:SetFrameLevel(b:GetFrameLevel()+8)
                    tag:SetAllPoints(b)
                    tag.tint=fill(tag,1,1,1,.1)
                    tag.edge={};UI.auraEdges(tag,tag)
                    local badge=tag:CreateTexture(nil,"ARTWORK")
                    badge:SetSize(13,13);badge:SetPoint("TOPRIGHT",-2,-2)
                    badge:SetTexture(.006,.014,.026,.98)
                    tag.label=text(tag,0,0,13,"CENTER","GameFontNormal")
                    tag.label:ClearAllPoints();tag.label:SetPoint("TOPRIGHT",-2,-2)
                    tag.label:SetHeight(13);UI.fonts[tag.label]=nil
                    panelFont(tag.label,{typeface=1},12,false)
                end
                if tag.state~=state then
                    tag.state=state
                    for _,edge in ipairs(tag.edge) do edge:SetTexture(spec[3],spec[4],spec[5],1) end
                    tag.tint:SetTexture(spec[3],spec[4],spec[5],state=="known" and .07 or .14)
                    tag.label:SetText(spec[1])
                    if tag.label.SetTextColor then tag.label:SetTextColor(spec[3],spec[4],spec[5]) end
                end
                tag:Show();return
            end
        end
        if tag then tag:Hide() end
    end
    function UI.affixHint(b)
        local spec=states[b.affixState]
        if not spec then return end
        -- The client already explains unlearned ranks in the item tooltip.
        if b.affixState=="known" or not AffixToast then
            GameTooltip:AddLine(spec[1].."  "..spec[2].."  /  "..(b.affix.name or ""),spec[3],spec[4],spec[5],true)
        end
    end
end
-- Binding belongs to a physical copy, even when two item links match.
do
    local scanner,revision=nil,{}
    function UI.invalidateBinding(bag)
        if type(bag)=="number" and bag>=0 and bag<=4 then
            revision[bag]=(revision[bag] or 0)+1
        else
            for i=0,4 do revision[i]=(revision[i] or 0)+1 end
        end
    end
    local function scan(b)
        if not scanner then scanner=CreateFrame("GameTooltip","EchoLedgerBindingScan",UIParent,"GameTooltipTemplate") end
        if not scanner.SetBagItem or not scanner.NumLines then return "pending" end
        scanner:SetOwner(UIParent,"ANCHOR_NONE")
        scanner:ClearLines()
        scanner:SetBagItem(b.bag,b.slot)
        local state="free"
        local lines=scanner:NumLines()
        if not lines or lines<2 or not _G.EchoLedgerBindingScanTextLeft2 then return "pending" end
        for i=2,math.min(lines,16) do
            local region=_G["EchoLedgerBindingScanTextLeft"..i]
            local line=region and region:GetText()
            if line and line~="" then
                line=line:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):match("^%s*(.-)%s*$")
                if line==ITEM_SOULBOUND or line=="Soulbound" then return "soul" end
                if line==ITEM_BIND_TO_ACCOUNT or line==ITEM_BIND_ON_ACCOUNT or line==ITEM_ACCOUNTBOUND or line==ITEM_BNETACCOUNTBOUND
                    or line==ITEM_BIND_TO_BNETACCOUNT or line=="Account Bound" or line=="Binds to account"
                    or line=="Binds to Blizzard account" or line=="Binds to Battle.net account"
                    or line=="Battle.net Account Bound" or line==ITEM_CONJURED or line=="Conjured Item"
                    or line==ITEM_QUEST_ITEM or line=="Quest Item" then return "restricted" end
                if line==ITEM_BIND_ON_PICKUP or line=="Binds when picked up" then state="bop"
                elseif state=="free" and (line==ITEM_BIND_ON_EQUIP or line=="Binds when equipped") then state="boe" end
            end
        end
        return state
    end
    local labels={boe={"BoE","E"," boe binds when equipped"},bop={"BoP","P"," bop binds when picked up"},
        soul={"SB","S"," sb soulbound"}}
    local points={"TOPLEFT","TOP","CENTER","BOTTOM"}
    function UI.itemBinding(b,c,group,q,loading)
        local state
        if b.link and not loading and b.bag>=0 and (group==2 or c.boe or c.bop or c.soul or c.protectBoe) then
            local rev=revision[b.bag] or 0
            if b.bindingLink~=b.link or b.bindingRev~=rev or b.binding=="pending" or not b.binding then
                local ok,result=pcall(scan,b)
                if scanner then scanner:Hide() end
                state=ok and result or "pending"
                if group~=2 and state=="pending" then state="unknown" end
                b.bindingLink=b.link;b.bindingRev=rev
                if state=="pending" and (UI.bagAttempts or 0)<5 then
                    UI.pendingItems=UI.pendingItems or {};UI.pendingItems[b.itemID]=true
                    UI.bagRetry=UI.bagRetry or (.5*2^(UI.bagAttempts or 0))
                end
            else state=b.binding end
        else b.bindingLink=nil end
        b.binding=state
        b.auction=group==2 and (state=="boe" or state=="free" and c.ahMode==1) and q>=c.ahQuality-1
        local spec=labels[state]
        if spec then b.search=b.search..spec[3] end
        local tag=b.bindingTag
        if not spec or not c[state] then
            if tag then tag:Hide() end
            return
        end
        if not tag then
            tag=CreateFrame("Frame",nil,b);b.bindingTag=tag
            tag:EnableMouse(false);tag:SetFrameLevel(b:GetFrameLevel()+9)
            tag.bg=fill(tag,.008,.017,.03,.94)
            tag.label=text(tag,0,0,26,"CENTER","GameFontNormal")
            tag.label:ClearAllPoints();tag.label:SetPoint("CENTER");UI.fonts[tag.label]=nil
        end
        local tint=palette[c[state.."Tint"]-1] or palette[shared.db.hud.accent] or palette[1]
        local anchor=c.bindAnchor
        if b.favorite and anchor==1 then anchor=2 end
        if b.affix and c.affixMarks and anchor<=2 and (c.bindSize>10 or b.favorite) then anchor=3 end
        local size=c.bindSize
        local dots=c.bindStyle==3
        local title=spec[c.bindStyle] or ""
        local w=dots and size or math.min(35,math.ceil(#title*size*.65)+4)
        tag:SetSize(w,dots and size or size+2)
        tag:ClearAllPoints();tag:SetPoint(points[anchor],anchor==1 and 1 or 0,anchor<=2 and -1 or anchor==4 and 2 or 0)
        if dots then tag.bg:SetTexture(tint[3],tint[4],tint[5],1);tag.label:Hide()
        else
            tag.bg:SetTexture(.008,.017,.03,.94)
            if tag.fontSize~=size then panelFont(tag.label,{typeface=1},size,false);tag.fontSize=size end
            tag.label:SetWidth(w);tag.label:SetHeight(size+2);tag.label:SetText(tint[2]..title);tag.label:Show()
        end
        tag:Show()
    end
end
local function itemHover(b)
    if not UI.tips("inventory") then return end
    if not b.link then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    GameTooltip:SetBagItem(b.bag,b.slot)
    if GameTooltip.AddLine then
        if b.affix then UI.affixHint(b) end
        if b.protectedAffix then GameTooltip:AddLine("Affix protected   /   Review in Astral",1,.77,.39) end
        if b.protectedBoe then GameTooltip:AddLine(b.binding=="pending" and "Checking item binding" or "BoE vendor protection",.38,1,.65) end
        if b.context then GameTooltip:AddLine("Middle-click for item actions",.55,.88,1) end
        if b.favorite then GameTooltip:AddLine("Pinned  /  "..b.pinSource,.98,.79,.32) end
        if bags.pinning then
            GameTooltip:AddLine("Left-click to "..(b.favorite and "unpin" or "pin").." this item, all stacks",.54,.9,1)
            if b.favorite then GameTooltip:AddLine("Shift-click to unpin this item",.68,.74,.84) end
        end
    end
    GameTooltip:Show()
    if IsModifiedClick and IsModifiedClick("COMPAREITEMS") and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem() end
end
-- Only the overlay handles pinning. Ordinary slot clicks stay on the native template.
local function itemKey(link)
    return link and tonumber(tostring(link):match("item:(%d+)"))
end
-- Count by item ID across the entire carried inventory, even when closed.
-- Slot moves, stack merges, and splitting have no effect on acquisition rank.
local totals
local function deferLoot(delay)
    UI.lootAttempts=(UI.lootAttempts or 0)+1
    if UI.lootAttempts<=5 then UI.lootDelay=delay*UI.lootAttempts end
end
function UI.trackLoot()
    if not GetContainerNumSlots or not GetContainerItemInfo then return end
    if CursorHasItem and CursorHasItem() then deferLoot(.3);return end
    local current={}
    for bag=0,4 do
        for slot=1,GetContainerNumSlots(bag) or 0 do
            local texture,n,busy,_,_,_,link=GetContainerItemInfo(bag,slot)
            if busy then deferLoot(.3);return end
            if texture then
                local id=itemKey(link) or (GetContainerItemID and GetContainerItemID(bag,slot))
                    or (GetContainerItemLink and itemKey(GetContainerItemLink(bag,slot)))
                if not id then deferLoot(1);return end
                current[id]=(current[id] or 0)+(n or 1)
            end
        end
    end
    local history=(UI.saved or shared.db).bagHistory
    local changed=false
    if totals then
        for id,n in pairs(current) do
            if n>(totals[id] or 0) then
                if not changed then history.seq=history.seq+1;changed=true end
                history.rank[id]=history.seq
            end
        end
    end
    for id in pairs(history.rank) do if not current[id] then history.rank[id]=nil end end
    totals=current
    if changed and bags and bags:IsShown() and shared.db.hud.inventory.order==5 then
        bags.page=1;UI.bagDirty=true
    end
end
local function pinClick(self,mouse,quick)
    local slot=self.slotButton
    if not quick and not bags.pinning and slot.protectedAffix then
        say("Affix protected. Review /ledger anvil before selling.");return
    end
    if not quick and not bags.pinning and slot.protectedBoe then
        say(slot.binding=="pending" and "Waiting for binding data." or "BoE protected. Change Protect BoE in Inventory settings to sell.")
        return
    end
    if mouse=="RightButton" then return end
    if not quick and not bags.pinning then say("Favorite protected. Use /ledger pins to unmark it first.");return end
    local id=slot.itemID
    if not id then say("Waiting for item data.");return end
    local liveID=GetContainerItemID and GetContainerItemID(slot.bag,slot.slot)
        or (GetContainerItemLink and itemKey(GetContainerItemLink(slot.bag,slot.slot)))
    if (GetContainerItemID or GetContainerItemLink) and liveID~=id then UI.refreshBags();return end
    local profile=UI.saved or shared.db
    local remove=slot.favorite or (not quick and IsShiftKeyDown and IsShiftKeyDown())
    profile.favoriteItems[id]=not remove or nil
    bags.signature=nil
    UI.refreshBags()
end
-- Only selection and display live here. Ordinary item use stays on the client template.
do
    local function available()
        return not locked() and not UI.merchant and not bags.pinning
            and not (MerchantFrame and MerchantFrame:IsShown())
            and not (TradeFrame and TradeFrame:IsShown())
            and not (BankFrame and BankFrame:IsShown())
            and not (MailFrame and MailFrame:IsShown())
            and not (AuctionFrame and AuctionFrame:IsShown())
    end
    local function valid(p)
        local b=p.slot
        if not b or not bags:IsShown() or not b:IsShown() or not available() then return false end
        if GetCursorInfo and GetCursorInfo() or CursorHasItem and CursorHasItem() then return false end
        local icon,count,busy,_,_,_,link=GetContainerItemInfo(b.bag,b.slot)
        link=link or (GetContainerItemLink and GetContainerItemLink(b.bag,b.slot))
        return icon and not busy and link==p.link and b.itemID==p.itemID and count==p.count
    end
    local function build()
        local p=CreateFrame("Frame","EchoLedgerItemMenu",bags)
        bags.itemMenu=p;p:SetSize(228,147);p:EnableMouse(true);p:SetClampedToScreen(true)
        p:SetFrameStrata("DIALOG");p:SetFrameLevel(bags:GetFrameLevel()+48)
        UI.chromeFill(p,"panel");UI.chromeBand(p,0,"accent")
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerItemMenu") end
        p.name=text(p,10,7,179);p.note=text(p,10,29,208)
        if p.name.SetWordWrap then p.name:SetWordWrap(false) end
        p.close=bagButton(p,7,5,24,"X",function() p:Hide() end,true)
        p.favorite=bagButton(p,8,51,212,"Favorite",function()
            local ok=valid(p);p:Hide()
            if ok then pinClick(p,"LeftButton",true) else UI.refreshBags() end
        end)
        -- A native bag button preserves right-click item handling for loot containers.
        local host=CreateFrame("Frame",nil,p);p.host=host
        host:SetSize(212,24);host:SetPoint("TOPLEFT",8,-79)
        fill(host,.055,.13,.18,1)
        local use=CreateFrame("Button","EchoLedgerContextUse",host,"ContainerFrameItemButtonTemplate")
        p.use=use;use:SetSize(22,22);use:SetPoint("LEFT",2,0)
        use:RegisterForClicks("RightButtonUp")
        if use.SetHitRectInsets then use:SetHitRectInsets(0,-188,0,0) end
        text(host,29,3,179,"CENTER"):SetText(shared.mint.."Right-click to use")
        if use.HookScript then use:HookScript("PostClick",function() p:Hide() end) end
        p.delete=bagButton(p,8,110,212,"Delete",function()
            if not valid(p) or p.slot.favorite or p.slot.protectedAffix or not shared.db.hud.inventory.allowDelete then p:Hide();return end
            if not p.confirm then
                p.confirm=true;p.host:Hide();p.favorite:Hide()
                p.note:SetText(gold.."Delete this stack? x"..p.count)
                p.delete:ClearAllPoints();p.delete:SetPoint("TOPLEFT",8,-63)
                caption(p.delete,"|cffff7766Confirm delete","Delete this stack")
                p.cancel:Show();return
            end
            local b=p.slot
            p:Hide()
            if not (PickupContainerItem and GetCursorInfo and ClearCursor) then return end
            PickupContainerItem(b.bag,b.slot)
            local kind,id,link=GetCursorInfo()
            if kind~="item" or id~=p.itemID or link and link~=p.link then
                if kind=="item" then ClearCursor() end
                return
            end
            if DeleteCursorItem then DeleteCursorItem()
            else say("Drop the item outside the bag to finish deleting it.") end
        end)
        p.quote=bagButton(p,8,141,212,"Anvil preview",function()
            local slot=p.slot
            if valid(p) then p:Hide();UI.openAstral("anvil",slot.bag,slot.slot) end
        end)
        p.cancel=bagButton(p,8,110,212,"Cancel",function() p:Hide() end)
        return p
    end
    function UI.showItemMenu(b)
        if not b.context or not b.itemID or not available() then return end
        if UI.bagDirty then UI.refreshBags();return end
        local p=bags.itemMenu or build()
        p.slot=b;p.slotButton=b;p.link=b.link;p.itemID=b.itemID;p.count=b.count
        if not valid(p) then p:Hide();return end
        if GameTooltip.Hide then GameTooltip:Hide() end
        p.confirm=false;p.cancel:Hide();p.favorite:Show();p.host:Show()
        p.host:SetID(b.bag);p.use:SetID(b.slot)
        local icon=_G.EchoLedgerContextUseIconTexture
        if icon then icon:SetTexture(b.bagArt) end
        p.name:SetText(shared.mint..b.itemName)
        local count=0
        for _,other in pairs(bags.itemFrame.items) do
            if other.itemID==b.itemID then count=count+other.count end
        end
        p.note:SetText(muted.."In view  x"..count.."   #"..b.itemID)
        caption(p.favorite,b.favorite and gold.."Unfavorite all copies" or shared.mint.."Favorite all copies","Same item ID, including future pickups")
        local canDelete=shared.db.hud.inventory.allowDelete and not b.favorite and not b.protectedAffix
        show(p.delete,canDelete);p:SetHeight(canDelete and 141 or 111)
        local quote=EbonAPI and UI.openAstral and UI.field.options(true).shortcut~=false and (b.affix or b.protectedAffix or (GetItemInfo and select(3,GetItemInfo(b.link))==5))
        show(p.quote,quote)
        if quote then
            p.quote:ClearAllPoints();p.quote:SetPoint("TOPLEFT",8,canDelete and -141 or -110)
            p:SetHeight(canDelete and 172 or 141)
        end
        p.delete:ClearAllPoints();p.delete:SetPoint("TOPLEFT",8,-110)
        caption(p.delete,"|cffff8778Delete stack  x"..b.count,"Delete this stack")
        p:ClearAllPoints();p:SetPoint("TOPLEFT",b,"TOPRIGHT",5,0);p:Show()
    end
    function UI.itemClicks(b,c)
        b.context=c.itemMenu and b.itemID and available() and true or false
    end
end
local function makeItem(parent,bag,index)
    -- One permanent identity per container slot, independent of sorting and pages.
    -- Leave OnClick, drag, split and auto-loot handling in Blizzard's XML.
    -- Calling the same handlers from addon Lua loses the trusted item-use path.
    local id="EchoLedgerBagSlot"..(bag<0 and "Keys" or bag).."_"..index
    local b=CreateFrame("Button",id,parent,"ContainerFrameItemButtonTemplate")
    -- Keep native use, equip, loot and vendor actions on the template.
    -- Middle mouse is handled by OnMouseUp only, never by its item OnClick.
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b.bag=bag;b.slot=index;b:SetID(index);b:SetSize(37,37)
    local rim=_G[id.."NormalTexture"]
    if rim then rim:Hide() end
    -- The parent stores the bag ID used by WoW’s item click handlers.
    b.base=fill(b,.05,.08,.115,1)
    b.icon=rect(b,1,1,35,35,1,1,1);b.icon:SetDrawLayer("ARTWORK");UI.skinIcon(b,b.icon)
    if b.icon.SetTexCoord then b.icon:SetTexCoord(.055,.945,.055,.945) end
    b.stack=text(b,0,0,35,"RIGHT","GameFontNormal")
    b.stack:ClearAllPoints();b.stack:SetPoint("BOTTOMRIGHT",-1,1)
    if b.stack.SetShadowOffset then b.stack:SetShadowOffset(1,-1) end
    UI.highlight(b)
    function b:GetBag() return self.bag end
    function b:GetItem() return self.link end
    function b:IsQuestItem()
        return GetContainerItemQuestInfo and GetContainerItemQuestInfo(self.bag,self.slot)
    end
    function b:MatchesSearch()
        return bags.query=="" or (self.search and self.search:find(bags.query,1,true))
    end
    b.star=text(b,1,0,20,"LEFT","GameFontNormal");b.star:SetText(gold.."*")
    local guard=CreateFrame("Button",nil,b)
    b.guard=guard;guard.slotButton=b;guard:SetAllPoints(b);guard:Hide()
    guard:RegisterForClicks("LeftButtonUp","RightButtonUp")
    guard:SetScript("OnClick",pinClick)
    guard:SetScript("OnEnter",function() UI.hover(b,true);itemHover(b) end)
    guard:SetScript("OnLeave",function() UI.hover(b,false);if GameTooltip:IsOwned(b) then GameTooltip:Hide() end end)
    guard:EnableMouseWheel(true);guard:SetScript("OnMouseWheel",function(_,d) turnPage(-d) end)
    b:SetScript("OnEnter",function(self) UI.hover(self,true);itemHover(self) end);b.UpdateTooltip=itemHover
    local function menuClick(self,mouse)
        if mouse=="MiddleButton" then UI.showItemMenu(self) end
    end
    if not b.HookScript then b:SetScript("OnMouseUp",menuClick) end
    if b.HookScript then
        b:HookScript("OnLeave",function(self) UI.hover(self,false) end)
        b:HookScript("OnMouseUp",menuClick)
        b:HookScript("OnHide",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d) turnPage(-d) end)
    return b
end
-- Use the client sorter so stack merges, specialty bags and locked slots
-- follow DragonUI's own rules. Never sort in response to BAG_UPDATE.
function UI.sortBags(auto)
    local sort=DragonUI and DragonUI.SortPlayerBags or SlashCmdList.DRAGONUI_SORT
    local why
    if type(sort)~="function" then why="Enable DragonUI bag sorting first."
    elseif locked() or UI.saved or UI.unlocked then why="Sort outside combat with the layout locked."
    elseif UI.merchant or (MerchantFrame and MerchantFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown())
        or (MailFrame and MailFrame:IsShown()) or (BankFrame and BankFrame:IsShown())
        or (AuctionFrame and AuctionFrame:IsShown()) or (GuildBankFrame and GuildBankFrame:IsShown())
        or (LootFrame and LootFrame:IsShown()) then why="Close the transaction or loot window first."
    elseif (GetCursorInfo and GetCursorInfo()) or (CursorHasItem and CursorHasItem()) then why="Clear the cursor first."
    elseif bags and (bags.pinning or bags.moving) then why="Finish pinning or moving first." end
    if why then if not auto then say(why) end;return end
    for bag=0,4 do
        for i=1,GetContainerNumSlots(bag) or 0 do
            local _,_,busy=GetContainerItemInfo(bag,i)
            if busy then if not auto then say("Wait for items to unlock.") end;return end
        end
    end
    local ok,err=pcall(sort)
    if not ok then report("Bag sort",err) end
end
-- Filters 1-4 double as the real equipped bag slots. Always resolve the
-- inventory ID at the time of the hardware event, never from a sorted tile.
do
local function bagID(n)
    local slot=ContainerIDToInventoryID and ContainerIDToInventoryID(n)
    if slot and slot>0 then return slot end
    local native=_G["CharacterBag"..(n-1).."Slot"]
    slot=native and native.GetID and native:GetID()
    if slot and slot>0 then return slot end
    if GetInventorySlotInfo then return GetInventorySlotInfo("Bag"..(n-1).."Slot") end
end
local function carrying()
    local kind=GetCursorInfo and GetCursorInfo()
    return kind=="item" or kind=="bag" or (CursorHasItem and CursorHasItem())
end
local function transfer(b,pickup)
    if not pickup and not carrying() then return end
    if locked() then say("Swap bags after combat.");return end
    local slot=bagID(b.bagIndex)
    local action=PutItemInBag
    if pickup then action=PickupBagFromSlot end
    if not slot or slot<=0 or not action then
        say("Bag slot unavailable.");return
    end
    if pickup and (carrying() or not b.equipped) then return end
    action(slot)
end
local function hoverBag(b)
    UI.hover(b,true)
    if not UI.tips("inventory") then return end
    local n=b.bagIndex
    local slot=bagID(n)
    GameTooltip:SetOwner(b,"ANCHOR_TOP")
    if slot and b.equipped and GameTooltip.SetInventoryItem then
        GameTooltip:SetInventoryItem("player",slot)
    else GameTooltip:SetText("Bag "..n) end
    local free=GetContainerNumFreeSlots and GetContainerNumFreeSlots(n)
    local capacity=GetContainerNumSlots(n) or 0
    GameTooltip:AddLine(capacity>0 and ("Bag "..n.."   "..(free and free.." / " or "")..capacity..(free and " free" or " slots")) or "Empty bag slot",.45,.87,1)
    GameTooltip:AddLine("Drop a new bag here to equip it. Click to view contents.",.86,.89,.95,true)
    if capacity>0 then GameTooltip:AddLine("If the swap fails, move the new bag into your backpack and empty this bag.",.7,.76,.83,true) end
    GameTooltip:Show()
end
function UI.bindBagSlot(b,n)
    b.bagIndex=n
    b.art=rect(b,2,2,18,18,1,1,1);b.art:SetDrawLayer("ARTWORK")
    b.empty=text(b,2,2,18,"CENTER","GameFontNormal");b.empty:SetText(shared.mint.."+")
    b.label:ClearAllPoints();b.label:SetPoint("TOPLEFT",b,"TOPLEFT",20,-2)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnEnter",hoverBag)
    b:SetScript("OnReceiveDrag",function(self) transfer(self,false) end)
    b:SetScript("OnDragStart",function(self) transfer(self,true) end)
end
function UI.paintBagSlots(f,width)
    local wide=width>=500
    local step=wide and 60 or 36
    for n=1,4 do
        local b=f.filters[n+2]
        local slot=bagID(n)
        local texture=slot and GetInventoryItemTexture and GetInventoryItemTexture("player",slot)
        local count=GetContainerNumSlots(n) or 0
        b.equipped=count>0 or texture
        b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",68+(n-1)*step,6)
        b:SetWidth(step-2);b.label:SetWidth(step-22)
        if texture then b.art:SetTexture(texture) end
        show(b.art,texture);show(b.empty,not texture and count==0)
        caption(b,wide and count>0 and (n..muted.." "..count.."|r") or tostring(n))
    end
    local key=f.filters[7]
    key:ClearAllPoints();key:SetPoint("BOTTOMLEFT",68+4*step,6)
    f.money:SetWidth(math.min(170,width-135-4*step))
end
function UI.bagDropClick(b)
    if not b or not b.bagIndex or not carrying() then return false end
    transfer(b,false)
    return true
end
end
local function inventoryFrame()
    local f=frame("EchoLedgerInventory")
    f:SetFrameStrata("HIGH");f:EnableMouse(true);f:SetResizable(true);f:SetMinResize(396,280)
    f:SetSize(520,510);f:Hide()
    f.tiles={};f.containers={};f.query="";f.filter=1;f.page=1
    f.bg=fill(f,.02,.034,.054,.99);f.band=rect(f,0,0,520,36,.05,.09,.13,1)
    f.rule=rect(f,0,0,520,2,.25,.8,.67);f.rule:SetDrawLayer("ARTWORK")
    local head=CreateFrame("Frame",nil,f)
    head:SetPoint("TOPLEFT");head:SetPoint("TOPRIGHT");head:SetHeight(36)
    f.header=head
    f.label=text(head,13,9,220,nil,"GameFontNormal")
    f.organize=bagButton(head,161,7,60,"Sort",function(_,mouse)
        if mouse=="RightButton" then
            UI.remember();local c=shared.db.hud.inventory;c.autoSort=not c.autoSort;UI.refreshBags();UI.sync()
        else UI.sortBags(false) end
    end,true)
    f.organize:RegisterForClicks("LeftButtonUp","RightButtonUp")
    f.settings=UI.iconButton(head,224,7,24,"cog",function() UI.quickPanel("inventory") end,
        "Bag settings","Adjust this inventory without entering layout mode.")
    f.help=UI.helpButton(f,head,250,7,1)
    f.zoomOut=UI.iconButton(head,134,7,23,"minus",function() bagZoom(-5) end,"Scale down","Reduce bag size by 5%")
    f.reset=bagButton(head,79,7,52,"100%",function() bagZoom(0) end,true)
    UI.permanentScale(f.reset,"inventory","Bags",function() bagZoom(0) end)
    f.zoomIn=UI.iconButton(head,53,7,23,"plus",function() bagZoom(5) end,"Scale up","Increase bag size by 5%")
    f.close=UI.iconButton(head,10,7,26,"close",function() f:Hide() end,"Close inventory")
    head:EnableMouse(true);head:RegisterForDrag("LeftButton");UI.bindSelect(head,"bags")
    head:EnableMouseWheel(true);head:SetScript("OnMouseWheel",function(_,d) bagZoom(d>0 and 5 or -5) end)
    local function start(dir)
        UI.remember();UI.dragged=true;f.moving=true
        if dir then
            f.sizing=dir
            local box=bagBounds(f)
            if box and f.SetMaxResize then
                local limit=box.sw
                if dir:find("RIGHT") then limit=box.maxX-box.left
                elseif dir:find("LEFT") then limit=box.right-box.minX end
                f:SetMaxResize(math.max(396,limit/f:GetScale()),math.max(280,box.sh/f:GetScale()))
            end
            f:StartSizing(dir)
        else f:StartMoving() end
    end
    local function stop()
        if not f.moving then return end
        local resizing=f.sizing
        f.sizing=nil;f:StopMovingOrSizing();f.moving=nil
        if resizing and f.SetMaxResize then f:SetMaxResize(10000,10000) end
        local c=shared.db.hud.inventory
        c.width=math.floor(f:GetWidth()+.5);c.height=math.floor(f:GetHeight()+.5)
        local x,y=f:GetCenter()
        if x then
            c.x=x*f:GetScale()/UIParent:GetWidth()
            c.y=1-(y+c.height/2)*f:GetScale()/UIParent:GetHeight()
            if not resizing and not locked() then
                local p={x=c.x,y=c.y,scale=f:GetScale()}
                UI.dockDrop(f,p);c.x=p.x;c.y=p.y
            end
        end
        UI.refreshBags();UI.sync(resizing~=nil)
    end
    head:SetScript("OnDragStart",function() start(false) end)
    head:SetScript("OnDragStop",stop)
    UI.resizeEdges(f,start,stop)
    f:SetScript("OnHide",function()
        if f.itemMenu then f.itemMenu:Hide() end
        UI.bagRetry=nil;UI.pendingItems=nil
        if UI.inventoryMenu then UI.inventoryMenu:Hide() end
        f.pinning=false
        if f.pins then f.pins.search:ClearFocus();f.pins:Hide();f.pins.cover:Hide() end
        stop();f.search:ClearFocus()
    end)
    f:SetScript("OnSizeChanged",function() if f.moving then UI.bagDirty=true end end)
    f.searchBG=rect(f,12,44,260,26,.075,.116,.16,.99)
    f.prompt=text(f,20,48,150);f.prompt:SetText(muted.."Search items")
    local search=CreateFrame("EditBox",nil,f)
    f.search=search;search:SetAutoFocus(false);search:SetFontObject(GameFontHighlight)
    search:SetMaxLetters(80);search:SetPoint("TOPLEFT",20,-44);search:SetHeight(26)
    search:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:SetScript("OnTextChanged",function(self)
        f.query=(self:GetText() or ""):lower();f.page=1;f.signature=nil;UI.bagDirty=true
        show(f.prompt,f.query=="")
    end)
    f.clear=UI.iconButton(f,199,46,22,"close",function() search:SetText("");search:ClearFocus() end,"Clear search")
    f.sort=bagButton(f,86,46,105,"Category",function(_,mouse)
        UI.remember();local c=shared.db.hud.inventory;c.order=mouse=="RightButton" and 5 or c.order%5+1;f.page=1;UI.refreshBags();UI.sync()
    end,true)
    f.sort:RegisterForClicks("LeftButtonUp","RightButtonUp")
    f.view=bagButton(f,12,46,70,"Icons",function()
        UI.remember();local c=shared.db.hud.inventory;c.view=c.view%#UI.itemViews+1;f.page=1;UI.refreshBags();UI.sync()
    end,true)
    local grid=CreateFrame("Frame",nil,f)
    f.itemFrame=grid;grid:SetPoint("TOPLEFT",12,-79);grid.items={}
    f.money=text(f,0,0,170,"RIGHT");f.money:ClearAllPoints();f.money:SetPoint("BOTTOMRIGHT",-37,7)
    local moneyTip=CreateFrame("Frame",nil,f)
    moneyTip:SetAllPoints(f.money);moneyTip:EnableMouse(true)
    moneyTip:SetScript("OnEnter",function(self)
        if not UI.tips("inventory") then return end
        GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(f.money.full or "Money");GameTooltip:Show()
    end)
    moneyTip:SetScript("OnLeave",function() GameTooltip:Hide() end)
    f.filters={}
    for i,tag in ipairs({"All","0","1","2","3","4","Key"}) do
        local b=bagButton(f,0,0,26,tag,function(self)
            if UI.bagDropClick(self) then return end
            f.bag=i==7 and (KEYRING_CONTAINER or -2) or i-2
            f.page=1;f.filter=1;f.signature=nil;UI.refreshBags()
        end)
        b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",12+(i-1)*28,6)
        b.tip=i==1 and "All bags" or i==2 and "Backpack" or i==7 and "Keyring" or "Bag "..(i-2)
        if i>=3 and i<=6 then UI.bindBagSlot(b,i-2) end
        f.filters[i]=b
    end
    f.bag=-1
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) turnPage(-d) end)
    if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerInventory") end
    return f
end
local bagTabs={"Main","Gear","Use","Quest","Other","Slots","Fav","Affix","AH","Tomes"}
UI.bagTabNames=bagTabs
UI.tomeFilters={"All","Read","Unread","Unknown"}
function UI.bagOrder(c)
    local s=c.tabOrder
    if type(s)~="string" or #s~=10 then return "128A345679" end
    for i=1,10 do if not s:find(("%X"):format(i),1,true) then return "128A345679" end end
    return s
end
local function tomeState(id,label)
    local read=UI.field and UI.field.read
    local spell=read and id and read("EchoCatalog","TomeEcho",id)
    if spell then
        local state=read("State","GetEchoDiscovery",spell)
        if state and state.discovered~=nil then return state.discovered and 2 or 3 end
        return 4
    end
    if label and label:lower():match("^tome of ") then return 4 end
end
-- The organizer has no container actions. Its rows refer to real slots only
-- for tooltips and for validating the saved item ID when a rule is changed.
do
local groups={"All","Gear","Use","Quest","Other"}
local states={"All items","Pinned","Unpinned"}
local function buildPins(f)
    local cover=CreateFrame("Frame",nil,f)
    cover:SetAllPoints(f);cover:SetFrameStrata("DIALOG");cover:SetFrameLevel(f:GetFrameLevel()+30)
    cover:EnableMouse(true);fill(cover,.01,.018,.036,.87)
    local p=CreateFrame("Frame",nil,f)
    p.cover=cover
    f.pins=p;p.rows={};p.groups={};p.states={};p.category=1;p.state=1;p.query="";p.page=1
    p:SetFrameStrata("DIALOG");p:SetFrameLevel(f:GetFrameLevel()+32)
    p:SetPoint("CENTER",f,"CENTER");p:SetClampedToScreen(true);p:EnableMouse(true)
    UI.chromeFill(p,"panel")
    p.edge=rect(p,0,0,560,2,.34,.82,.74)
    p.title=text(p,14,10,415,"LEFT","GameFontNormal")
    p.done=bagButton(p,12,8,72,"Done",function()
        f.pinning=false;p.search:ClearFocus();p:Hide();p.cover:Hide();UI.refreshBags()
    end,true)
    local search=CreateFrame("EditBox",nil,p);p.search=search
    search:SetAutoFocus(false);search:SetFontObject(GameFontHighlight)
    search:SetTextInsets(10,6,0,0);search:SetMaxLetters(80)
    search:SetPoint("TOPLEFT",14,-39);search:SetSize(476,27)
    UI.chromeFill(search,"field")
    p.hint=text(search,10,4,375);p.hint:SetText(muted.."Search item name, type or item ID")
    local function filter()
        p.query=(search:GetText() or ""):lower():match("^%s*(.-)%s*$")
        show(p.hint,p.query=="");p.page=1;UI.drawPins(f)
    end
    search:SetScript("OnTextChanged",filter)
    search:SetScript("OnEnterPressed",function() search:ClearFocus() end)
    search:SetScript("OnEscapePressed",function()
        if p.query~="" then search:SetText("");filter() else search:ClearFocus() end
    end)
    bagButton(p,495,41,51,"Clear",function() search:SetText("");filter();search:ClearFocus() end)
    for i,name in ipairs(groups) do
        p.groups[i]=bagButton(p,14+(i-1)*107,74,104,name,function()
            p.category=i;p.page=1;UI.drawPins(f)
        end)
    end
    for i,name in ipairs(states) do
        p.states[i]=bagButton(p,14+(i-1)*179,101,174,name,function()
            p.state=i;p.page=1;UI.drawPins(f)
        end)
    end
    local function turn(d)
        p.page=clamp(p.page+d,1,p.pages or 1);UI.drawPins(f)
    end
    p:EnableMouseWheel(true);p:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
    p.prev=bagButton(p,0,0,60,"< Prev",function() turn(-1) end)
    p.next=bagButton(p,0,0,60,"Next >",function() turn(1) end)
    p.prev:ClearAllPoints();p.prev:SetPoint("BOTTOMLEFT",14,34)
    p.next:ClearAllPoints();p.next:SetPoint("BOTTOMRIGHT",-14,34)
    p.pageText=text(p,0,0,360,"CENTER");p.pageText:ClearAllPoints();p.pageText:SetPoint("BOTTOM",0,36)
    p.note=text(p,0,0,540,"CENTER");p.note:ClearAllPoints();p.note:SetPoint("BOTTOM",0,9)
    p.note:SetText(muted.."Pinning affects only stacks of the same item ID.")
    p.empty=text(p,14,158,532,"CENTER");p.empty:SetText(muted.."No matching items in these bags.")
    return p
end
local function newRow(p,i)
    local row=CreateFrame("Frame",nil,p)
    row:SetSize(532,40);row:SetPoint("TOPLEFT",14,-130-(i-1)*43)
    row.bg=fill(row,.04,.07,.10,1)
    row.mark=rect(row,0,0,3,40,.35,.85,.75)
    row.icon=rect(row,8,4,32,32,1,1,1);row.icon:SetDrawLayer("ARTWORK")
    if row.icon.SetTexCoord then row.icon:SetTexCoord(.06,.94,.06,.94) end
    row.name=text(row,47,2,365);row.detail=text(row,47,20,365)
    if row.name.SetWordWrap then row.name:SetWordWrap(false);row.detail:SetWordWrap(false) end
    local hit=CreateFrame("Button",nil,row)
    hit:SetSize(416,40);hit:SetPoint("TOPLEFT");hit:RegisterForClicks("LeftButtonUp")
    hit:SetScript("OnEnter",function() if row.slotButton then itemHover(row.slotButton) end end)
    hit:SetScript("OnLeave",function()
        if row.slotButton and GameTooltip:IsOwned(row.slotButton) then GameTooltip:Hide() end
    end)
    local function editRule(mouse)
        local b=row.slotButton
        if not b or not bags.pinning or not p:IsShown() then return end
        if row.identity~=b.itemID then UI.refreshBags();return end
        if GameTooltip.Hide then GameTooltip:Hide() end
        pinClick(row,mouse)
    end
    hit:SetScript("OnClick",function(_,mouse) editRule(mouse) end)
    row.item=bagButton(row,421,9,104,"Pin",function() editRule("LeftButton") end)
    row.item.keepColor=true
    return row
end
function UI.drawPins(f)
    if not f.pinning then if f.pins then f.pins:Hide();f.pins.cover:Hide() end;return end
    local p=f.pins or buildPins(f)
    p.cover:Show()
    local accent=palette[shared.db.hud.inventory.accent-1] or palette[shared.db.hud.accent]
    p.edge:SetTexture(accent[3],accent[4],accent[5],1)
    local n=clamp(math.floor((f:GetHeight()-195)/43),4,12)
    local height=195+n*43
    p:SetSize(560,height)
    p:SetScale(math.min(1,(UIParent:GetWidth()-20)/(560*f:GetScale()),(UIParent:GetHeight()-20)/(height*f:GetScale())))
    local entries,list={},{}
    local total,pinned=0,0
    for _,b in pairs(f.itemFrame.items) do
        if b.itemID and b.link then
            local r=entries[b.itemID]
            if not r then
                r={slot=b,count=0};entries[b.itemID]=r;total=total+1
                if b.favorite then pinned=pinned+1 end
                local state=p.state==1 or p.state==2 and b.favorite or p.state==3 and not b.favorite
                if state and (p.category==1 or p.category==b.itemGroup) and
                    (p.query=="" or (b.search.." "..(b.pinLabel or ""):lower().." "..b.itemID):find(p.query,1,true)) then
                    list[#list+1]=r
                end
            end
            r.count=r.count+math.max(1,b.count)
        end
    end
    table.sort(list,function(a,b)
        if a.slot.search==b.slot.search then return a.slot.itemID<b.slot.itemID end
        return a.slot.search<b.slot.search
    end)
    p.title:SetText(accent[2].."FAVORITES  |r"..gold..pinned.." / "..total.." pinned|r  "..muted..(f.bag==-1 and "All bags" or f.bag<0 and "Keys" or "Bag "..f.bag))
    for i,b in ipairs(p.groups) do UI.chrome(b.bg,i==p.category and "selected" or "control") end
    for i,b in ipairs(p.states) do UI.chrome(b.bg,i==p.state and "selected" or "control") end
    p.pages=math.max(1,math.ceil(#list/n));p.page=clamp(p.page,1,p.pages)
    p.pageText:SetText(#list.." items    "..muted.."Page "..p.page.." / "..p.pages)
    show(p.empty,#list==0);show(p.prev,p.page>1);show(p.next,p.page<p.pages)
    for i=1,math.max(#p.rows,n) do
        local r=i<=n and list[(p.page-1)*n+i]
        local row=p.rows[i]
        if r then
            if not row then row=newRow(p,i);p.rows[i]=row end
            local b=r.slot
            row.slotButton=b;row.identity=b.itemID
            row.icon:SetTexture(b.bagArt)
            row.name:SetText((b.favorite and gold or "|cffe6f4ff")..b.itemName.."|r"..(r.count>1 and muted.." x"..r.count or ""))
            row.detail:SetText(muted.."#"..b.itemID.."   "..(b.pinLabel or "Loading"))
            show(row.mark,b.favorite)
            caption(row.item,b.favorite and gold.."Unpin" or shared.mint.."Pin","All copies of "..b.itemName,"Includes future pickups.")
            row:Show()
        elseif row then row.slotButton=nil;row:Hide() end
    end
    p:Show()
end
end
local function bagGrid(f,v,c,color)
    local grid=f.itemFrame
    local inset=30
    local merchant=UI.merchant or (MerchantFrame and MerchantFrame:IsShown())
    local width,height=grid:GetWidth(),grid:GetHeight()-inset
    -- A resize can briefly leave no room for even one row.
    if width<180 or height<42 then
        v.signature=nil
        if v.tabs then v.tabs:Hide();v.pager:Hide() end
        for _,tile in ipairs(v.tiles) do tile:Hide() end
        for _,slot in pairs(grid.items) do slot:Hide() end
        return
    end
    if not v.tabs then
        local tabs=CreateFrame("Frame",nil,f)
        v.tabs=tabs;v.filter=v.filter or c.tabFirst
        tabs:SetPoint("TOPLEFT",grid,"TOPLEFT",0,0);tabs:SetHeight(25)
        tabs:SetFrameLevel(f:GetFrameLevel()+9)
        for i,name in ipairs(bagTabs) do
            local b=button(tabs,0,0,52,function(_,mouse)
                if i==10 and mouse=="RightButton" then
                    local config=shared.db.hud.inventory
                    config.tomeFilter=config.tomeFilter%4+1
                end
                f.pinning=false;v.filter=i
                v.page=1;UI.refreshBags()
            end)
            tabs[i]=b;b.bg=fill(b,.05,.09,.13,1)
            if i==10 then b:RegisterForClicks("LeftButtonUp","RightButtonUp") end
            b.rule=b:CreateTexture(nil,"ARTWORK")
            b.rule:SetPoint("BOTTOMLEFT");b.rule:SetPoint("BOTTOMRIGHT");b.rule:SetHeight(2)
        end
        local pager=CreateFrame("Frame",nil,f)
        v.pager=pager;pager:SetFrameLevel(f:GetFrameLevel()+9);pager:SetHeight(24)
        UI.chromeFill(pager,"header")
        local function turn(d)
            if not v.pages then return end
            v.page=(v.page-1+d)%v.pages+1;UI.refreshBags()
        end
        pager.prev=button(pager,0,0,62,function() turn(-1) end)
        pager.next=button(pager,0,0,62,function() turn(1) end,true)
        caption(pager.prev,shared.mint.."< Prev","Previous page")
        caption(pager.next,shared.mint.."Next >","Next page")
        v.pageText=text(pager,0,0,140,"CENTER");v.pageText:ClearAllPoints();v.pageText:SetPoint("CENTER")
        tabs:EnableMouseWheel(true);tabs:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
        pager:EnableMouseWheel(true);pager:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
        v.none=text(tabs,0,48,180,"CENTER")
        v.none:SetText(muted.."No matching items")
    end
    local tabs=v.tabs;tabs:Show();tabs:SetWidth(width)
    local order=UI.bagOrder(c)
    local positions,count={},0
    for pos=1,#order do
        local i=tonumber(order:sub(pos,pos),16)
        if not c.tabHidden[i] and (c.grid or i==1 or i>=7) and (i~=9 or c.ahTab) then
            count=count+1;positions[i]=count
        end
    end
    if count==0 then count=1;positions[1]=1 end
    if not positions[v.filter] then
        v.filter=positions[1] and 1 or nil
        if not v.filter then for i,n in pairs(positions) do if n==1 then v.filter=i end end end
        v.page=1
    end
    local maxRows=math.max(1,math.floor((height-42)/26)+1)
    local across=math.max(math.ceil(count/maxRows),math.floor(width/c.tabWidth))
    local lines=math.ceil(count/across)
    across=math.ceil(count/lines)
    local size=math.floor(width/across)
    local added=(lines-1)*26
    height=height-added;inset=inset+added;tabs:SetHeight(inset-5)
    v.none:ClearAllPoints();v.none:SetPoint("TOPLEFT",0,-inset-12)
    for i,name in ipairs(bagTabs) do
        local b=tabs[i];local active=not f.pinning and i==v.filter
        local position=(positions[i] or 1)-1
        b:ClearAllPoints();b:SetPoint("TOPLEFT",(position%across)*size,-math.floor(position/across)*26)
        show(b,positions[i]~=nil)
        b:SetWidth(size-c.tabGap);b.label:SetWidth(size-c.tabGap)
        local tint=palette[(c.tabTint[i] or 1)-1] or color
        local shade=active and c.tabStyle==1 and .3 or .1
        b.bg:SetTexture(tint[3]*shade,tint[4]*shade,tint[5]*shade,c.tabStyle==3 and 0 or 1)
        show(b.rule,active and c.tabStyle==2)
        b.rule:SetTexture(tint[3],tint[4],tint[5],1)
        local label=i==10 and c.tomeFilter>1 and UI.tomeFilters[c.tomeFilter] or name
        if c.tabCompact[i] or size-c.tabGap<45 then label=label:sub(1,3) end
        if size-c.tabGap<29 then label=label:sub(1,1) end
        b.ink=(active or c.tabTint[i] and c.tabTint[i]>1) and tint[2] or muted
        b.short=label
        caption(b,b.ink..label,i==7 and "Favorites" or name,
            i==10 and "Right-click to cycle All, Read, Unread and Unknown. Based on Echo discovery."
            or i==9 and "Potential auction gear. Check eligibility at the auction house."
            or i==8 and "Affixed items hidden from Main. Pinned items stay in Fav."
            or i==7 and "Pinned items are protected at merchants."
            or i==6 and "Real bag order, including empty slots" or "Filter the item grid")
    end
    local favorites=0
    -- Only share link metadata for this pass. Quest flags, binding and
    -- merchant protection are properties of the individual physical slot.
    local links,rows={},{}
    local previous=v.gridPass or 0
    v.gridPass=previous+1
    local changed=false
    local signature={width,height,c.gap,v.filter,c.size,c.columns,c.order,c.view,c.itemStyle,c.skin,c.accent,shared.db.hud.accent,
        tostring(c.emptySlots),tostring(c.quality),tostring(c.levels),tostring(c.match),v.page or 1}
    for _,slot in pairs(grid.items) do
        local bag=slot:GetBag()
        if f.bag==-1 or f.bag==bag then
            local link=slot:GetItem()
            local group,q,name,level=6,0,"",0
            local loading=false
            slot.pinLabel=nil;slot.subtype=nil
            if link then
                local info=links[link]
                if not info then
                    info=slot.ledgerInfo or {}
                    slot.ledgerInfo=info
                    local label,_,quality,ilvl,_,kind,subtype,_,equip=GetItemInfo(link)
                    info.label,info.quality,info.ilvl=label,quality,ilvl
                    info.affixGuard=nil
                    info.tome=tomeState(slot.itemID,label)
                    info.kind,info.subtype,info.equip=kind,subtype,equip
                    links[link]=info
                end
                local label,quality,ilvl=info.label,info.quality,info.ilvl
                local kind,subtype,equip=info.kind,info.subtype,info.equip
                loading=not label or not slot.itemID
                if kind and kind~="" and subtype and subtype~="" then
                    slot.subtype=subtype
                    slot.pinLabel=kind.." / "..subtype
                end
                if loading then
                    UI.pendingItems=UI.pendingItems or {}
                    if slot.itemID then UI.pendingItems[slot.itemID]=true end
                    local attempts=UI.bagAttempts or 0
                    if attempts<5 then UI.bagRetry=UI.bagRetry or (.5*2^attempts) end
                end
                name=label or tostring(link):match("%[(.-)%]") or "Loading"
                q=quality or 0;level=ilvl or 0
                if kind=="Quest" or (slot.IsQuestItem and slot:IsQuestItem()) then group=4
                elseif equip and equip~="" then group=2
                elseif kind=="Consumable" or kind=="Recipe" then group=3
                else group=5 end
            end
            slot.search=name:lower();slot.itemName=name;slot.itemGroup=group
            UI.markAffix(slot,link,c.affixMarks~=false)
            local id=bag*1000+slot:GetID()
            local profile=UI.saved or shared.db
            local pinned=profile.favoriteItems[slot.itemID]
            local rank=c.order==5 and profile.bagHistory.rank[slot.itemID] or 0
            slot.pinSource="All copies of this item"
            slot.favorite=pinned==true
            if slot.favorite then favorites=favorites+1 end
            show(slot.star,slot.favorite)
            UI.itemBinding(slot,c,group,q,loading)
            UI.itemClicks(slot,c)
            slot.protectedBoe=merchant and c.protectBoe and (slot.binding=="boe" or slot.binding=="pending")
            local metadata=link and links[link]
            if metadata and metadata.affixGuard==nil then
                metadata.affixGuard=UI.protectAffix and UI.protectAffix(link,slot.affixState) or false
            end
            slot.protectedAffix=metadata and metadata.affixGuard
            show(slot.guard,link and (f.pinning or merchant and (slot.favorite or loading or slot.protectedBoe or slot.protectedAffix)))
            local visible=v.filter==6 or group==v.filter or (v.filter==8 and slot.affix~=nil)
                or (v.filter==1 and not slot.affix and (group~=6 or c.emptySlots))
            slot.tome=metadata and metadata.tome
            if v.filter==10 then
                visible=slot.tome and (c.tomeFilter==1 or c.tomeFilter==slot.tome) and not slot.favorite
            elseif slot.tome and positions[10] and c.separateTomes and v.filter<=5 then visible=false
            elseif v.filter==9 then visible=slot.auction and (not slot.favorite or c.ahPinned)
            elseif v.filter==7 then visible=slot.favorite
            elseif slot.favorite and v.filter~=6 then visible=false end
            if visible and c.match and slot.MatchesSearch and not slot:MatchesSearch() then visible=false end
            slot:SetAlpha((c.match or slot:MatchesSearch()) and 1 or .28)
            if visible then
                local row=slot.ledgerRow
                if not row then row={b=slot,id=id};slot.ledgerRow=row end
                if row.pass~=previous or row.group~=group or row.q~=q or row.rank~=rank
                    or row.name~=name or row.level~=level or row.subtype~=slot.subtype then
                    changed=true
                    row.rank,row.group,row.q,row.name,row.level,row.subtype=rank,group,q,name,level,slot.subtype
                end
                row.pass=v.gridPass
                rows[#rows+1]=row
            elseif slot:IsShown() then slot:Hide() end
        end
    end
    local favLabel=tabs[7].short..(size>=70 and not c.tabCompact[7] and (" "..favorites) or "")
    caption(tabs[7],tabs[7].ink..favLabel,"Favorites",
        favorites.." pinned stacks in these bags. Use /ledger pins to edit.")
    v.none:SetText(muted..(v.filter==7 and f.query=="" and "No favorites here. Use /ledger pins to add items." or "No matching items"))
    local stamp=table.concat(signature,":")
    if not changed and v.signature==stamp and v.gridCount==#rows then return end
    v.signature=stamp;v.gridCount=#rows
    for _,tile in ipairs(v.tiles) do tile:Hide() end
    show(v.none,#rows==0);v.none:SetWidth(width)
    table.sort(rows,function(a,b)
        if v.filter~=6 and c.order~=4 then
            if (a.group==6)~=(b.group==6) then return b.group==6 end
            if c.order==5 and a.rank~=b.rank then return a.rank>b.rank end
            if c.order==1 and a.group~=b.group then return a.group<b.group end
            if c.order==3 and a.name~=b.name then return a.name<b.name end
            if a.q~=b.q then return a.q>b.q end
        end
        return a.id<b.id
    end)
    local detail=c.view==3
    local list=c.view~=1
    local maxCols=math.max(1,math.floor(width/(list and 148 or 22+c.gap)))
    local cols=c.columns==0 and math.floor(width/(list and 198 or c.size+c.gap)) or c.columns
    cols=clamp(cols,1,maxCols)
    local cell=math.floor(width/cols)
    local iconSize=math.min(c.size,cell-c.gap,list and 44 or 70,height-25)
    local rowHeight=detail and math.max(38,iconSize) or iconSize
    local pitch=rowHeight+c.gap
    local lines=math.max(1,math.floor(height/pitch))
    if #rows>lines*cols then lines=math.max(1,math.floor((height-25)/pitch)) end
    local per=lines*cols
    v.pages=math.max(1,math.ceil(#rows/per))
    v.page=clamp(v.page or 1,1,v.pages)
    show(v.pager,v.pages>1)
    v.pager:SetWidth(width);v.pager:ClearAllPoints();v.pager:SetPoint("TOPLEFT",grid,"TOPLEFT",0,-height-inset+25)
    v.pageText:SetText(color[2]..v.page.." / "..v.pages.."|r   "..#rows.." slots")
    local first=(v.page-1)*per
    for i,r in ipairs(rows) do
        local slot=r.b
        local n=i-first-1
        if n<0 or n>=per then slot:Hide()
        else
            local x=(n%cols)*cell+(list and 0 or math.floor((cell-iconSize)/2))
            local y=inset+math.floor(n/cols)*pitch
            local scale=iconSize/math.max(1,slot:GetWidth())
            slot:ClearAllPoints();slot:SetScale(scale)
            slot:SetPoint("TOPLEFT",grid,"TOPLEFT",x/scale,-(y+math.floor((rowHeight-iconSize)/2))/scale)
            slot:Show()
            local tile=v.tiles[n+1]
            if not tile then
                tile=CreateFrame("Frame",nil,grid);v.tiles[n+1]=tile
                tile:EnableMouse(false);tile:SetFrameLevel(f:GetFrameLevel()+7)
                tile.stripe=rect(tile,0,0,20,2,1,1,1)
                tile.stripe:ClearAllPoints();tile.stripe:SetPoint("BOTTOMLEFT")
                tile.bg=rect(tile,0,0,20,20,.06,.105,.15,.93)
                tile.label=text(tile,0,0,80)
                if tile.label.SetWordWrap then tile.label:SetWordWrap(false) end
                tile.ilvl=text(tile,1,0,30,"LEFT")
            end
            tile:ClearAllPoints();tile:SetPoint("TOPLEFT",grid,"TOPLEFT",x,-y-math.floor((rowHeight-iconSize)/2))
            tile:SetSize(iconSize,iconSize)
            local qr,qg,qb=color[3],color[4],color[5]
            if c.quality and GetItemQualityColor and r.group~=6 then qr,qg,qb=GetItemQualityColor(r.q) end
            tile.stripe:SetTexture(qr,qg,qb,1);tile.stripe:SetWidth(iconSize)
            show(tile.stripe,c.itemStyle==1 and c.quality and r.group~=6)
            UI.itemEdge(tile,r.group==6 and 1 or c.itemStyle,iconSize,iconSize,qr,qg,qb)
            show(tile.bg,list);show(tile.label,list)
            if tile.meta then tile.meta:Hide() end
            if list then
                local w=cell-iconSize-c.gap
                local shift=math.floor((rowHeight-iconSize)/2)
                tile.bg:ClearAllPoints();tile.bg:SetPoint("TOPLEFT",iconSize,shift);tile.bg:SetSize(w,rowHeight)
                tile.bg:SetTexture(.06,.105,.15,c.itemStyle==6 and .25 or .93)
                tile.label:ClearAllPoints();tile.label:SetPoint("LEFT",iconSize+6,detail and 8 or 0);tile.label:SetWidth(w-10)
                if detail then
                    if not tile.meta then
                        tile.meta=text(tile,0,0,80)
                        UI.fonts[tile.meta]=nil;panelFont(tile.meta,{typeface=1},11,false)
                    end
                    tile.meta:ClearAllPoints();tile.meta:SetPoint("LEFT",iconSize+6,-8)
                    tile.meta:SetWidth(w-10)
                    local location=(slot.bag<0 and "Key" or slot.bag==0 and "Pack" or "Bag "..slot.bag).." #"..slot.slot
                    local kind=slot.subtype or (r.group==6 and "Empty" or "Item")
                    tile.meta:SetText(muted..location..(w>=140 and "  "..kind or ""))
                    tile.meta:Show()
                end
                if tile.label.SetTextColor then tile.label:SetTextColor(qr,qg,qb) end
                tile.label:SetText(r.group==6 and "Empty" or r.name)
            end
            tile.ilvl:SetText(c.levels and r.group==2 and r.level>0 and gold..r.level or "")
            tile:Show()
        end
    end
end
local function readContents(f,c)
    local grid=f.itemFrame
    local keys=KEYRING_CONTAINER or -2
    for _,bag in ipairs({0,1,2,3,4,keys}) do
        local count=GetContainerNumSlots(bag) or 0
        local parent=f.containers[bag]
        if not parent then
            parent=CreateFrame("Frame",nil,grid);parent:SetAllPoints(grid);parent:SetID(bag)
            f.containers[bag]=parent;parent.slots={}
        end
        local include=f.bag==bag or (f.bag==-1 and bag~=keys)
        for index=1,math.max(#parent.slots,count) do
            local b=parent.slots[index]
            local key=bag*1000+index
            if include and index<=count then
                if not b then b=makeItem(parent,bag,index);parent.slots[index]=b end
                grid.items[key]=b
                local icon,n,busy,_,_,_,link=GetContainerItemInfo(bag,index)
                if icon and not link and GetContainerItemLink then link=GetContainerItemLink(bag,index) end
                b.itemID=icon and (itemKey(link) or (GetContainerItemID and GetContainerItemID(bag,index))) or nil
                b.link=link or (b.itemID and "item:"..b.itemID) or (icon and ("Slot "..index) or nil)
                b.count=n or 0;b.bagArt=icon
                b.base:SetTexture(.095,.145,.20,icon and .98 or math.max(.08,c.empty/100))
                show(b.icon,icon)
                if icon then b.icon:SetTexture(icon) end
                if b.icon.SetDesaturated then b.icon:SetDesaturated(busy and true or false) end
                b.stack:SetText(n and n>1 and tostring(n) or "")
            elseif b then
                b:Hide();grid.items[key]=nil
            end
        end
    end
end
function UI.refreshBagMoney()
    local f=bags
    if not f or not f:IsShown() then return end
    local money=GetMoney and GetMoney() or 0
    local label,_,full=UI.cash(money,math.max(12,math.floor(f.money:GetWidth()/8)))
    f.money:SetText(label);f.money.full=full
end
local function paintInventory()
    local f=bags
    if not f or not f:IsShown() then return end
    local c=shared.db.hud.inventory
    UI.pendingItems=nil
    if not c.enabled then f:Hide();return end
    local width,height=c.width,c.height
    if f.moving then width,height=f:GetWidth(),f:GetHeight()
    else
        local scale=c.scale/100
        if c.fit then scale=math.min(scale,(UIParent:GetWidth()-20)/width,(UIParent:GetHeight()-25)/height) end
        -- Scale away from a neighboring rail instead of expanding over its
        -- buttons. Preserve free placement when there is no adjacent rail.
        if f.cfg and f.cfg.scale~=scale and f.cfg.x==c.x and f.cfg.y==c.y then
            local box=bagBounds(f)
            if box then
                local w,h=width*scale,height*scale
                if box.pinRight then c.x=math.max(w/2,box.maxX-w/2)/box.sw
                elseif box.pinLeft then c.x=math.min(box.sw-w/2,box.minX+w/2)/box.sw end
                if box.pinBottom then c.y=math.max(0,1-(box.bottom+h)/box.sh) end
            end
        end
        f:SetSize(width,height);f.cfg={x=c.x,y=c.y,scale=scale};place(f)
    end
    local color=palette[c.accent-1] or palette[shared.db.hud.accent]
    local bg=({UI.chromeColor("panel"),{.062,.026,.097},{.016,.068,.064},{.035,.035,.038},{.085,.045,.02},{.02,.067,.095},{.095,.019,.036}})[c.skin]
    f.bg:SetTexture(bg[1],bg[2],bg[3],c.opacity/100)
    UI.surface(f,"inventory")
    if not UI.skinTexture(f.band,"header",UI.themePanels,.99) then
        f.band:SetTexture(bg[1]+.035,bg[2]+.045,bg[3]+.055,.99)
    end
    f.band:SetWidth(width);f.rule:SetWidth(width);f.rule:SetTexture(color[3],color[4],color[5],.95)
    local free,total=capacity()
    f.label:SetWidth(width-289)
    caption(f.organize,c.autoSort and shared.mint.."Auto" or "Sort","Sort all carried bags now",
        "Right-click to toggle sorting on open. Moves actual items. Slots shows the result.")
    local title=not c.capacity and "BAGS" or width<475 and "" or width<540 and "BAGS" or "INVENTORY"
    local space=c.capacity and ((title~="" and "  " or "")..(free<5 and "|cffff8870" or muted)..free.."/"..total..(width>=440 and " free" or "")) or ""
    f.label:SetText(color[2]..title.."|r"..space)
    caption(f.reset,color[2]..math.floor(f:GetScale()*100+.5).."%","Scale bags","Right-click for slider. Left-click resets. Scroll to scale.")
    f.searchBG:SetWidth(width-210);f.search:SetWidth(width-247)
    caption(f.sort,color[2]..({"Category","Quality","Name","Bag slot","Newest"})[c.order],"Cycle display order","Right-click for Newest. Slots always shows physical order.")
    caption(f.view,color[2]..UI.itemViews[c.view],"Cycle icons, list and details")
    f.itemFrame:SetSize(width-24,height-117)
    UI.paintBagSlots(f,width)
    UI.refreshBagMoney()
    for i,b in ipairs(f.filters) do
        local active=f.bag==(i==7 and (KEYRING_CONTAINER or -2) or i-2)
        UI.chrome(b.bg,active and "selected" or "control")
    end
    readContents(f,c)
    f.affixMap=ExtractionService and ExtractionService.affixByEnchant
    bagGrid(f,f,c,color)
    if not UI.pendingItems then UI.bagRetry=nil;UI.bagAttempts=0 end
    UI.drawPins(f)
end
function UI.changeBagSetting(key)
    if bags then
        if key=="view" or key=="order" or key=="grid" then bags.page=1 end
        if key=="grid" then bags.filter=1 end
        bags.signature=nil
    end
    UI.refreshBags()
    if UI.saved then UI.sync(true) end
end
function UI.refreshBags()
    if bags and bags.itemMenu then bags.itemMenu:Hide() end
    UI.bagDirty=false
    if UI.inventoryMenu and UI.inventoryMenu:IsShown() then UI.inventoryMenu:paint() end
    local ok,err=pcall(paintInventory)
    if not ok then
        if bags then bags:Hide() end
        report("Inventory",err)
    end
end
function UI.toggleBags(bag,force)
    if not shared.db.hud.inventory.enabled or not GetContainerItemInfo then
        if ToggleBackpack then ToggleBackpack() end
        return
    end
    bag=bag or -1
    if bags and bags:IsShown() and not force and (bag==-1 or bag==bags.bag) then bags:Hide();return end
    UI.bagAttempts=0;UI.bagRetry=nil
    bags=bags or inventoryFrame()
    local sortOnOpen=not bags:IsShown() and bag==-1 and not force and shared.db.hud.inventory.autoSort
    bags.bag=bag;bags.filter=shared.db.hud.inventory.tabFirst;bags.page=1;bags.signature=nil;bags.pinning=false
    bags.search:SetText("");bags:Show()
    if sortOnOpen then UI.sortBags(true) end
    UI.refreshBags()
end
function UI.openPins()
    if not shared.db.hud.inventory.enabled or not GetContainerItemInfo then
        say("Enable Custom inventory to manage pins.");return
    end
    UI.toggleBags(-1,true)
    if bags and bags:IsShown() then bags.pinning=true;UI.refreshBags() end
end
local function bindBags(enabled)
    if not GetBindingKey or not SetOverrideBindingClick or not ClearOverrideBindings or not GetContainerItemInfo then return end
    if not bagKeys then
        bagKeys=CreateFrame("Button","EchoLedgerBagKey",UIParent)
        bagKeys:RegisterForClicks("AnyUp")
        bagKeys:SetScript("OnClick",function(_,mouse)
            local number=tonumber(mouse:match("^Bag(%d)$"))
            UI.toggleBags(number or (mouse=="Keys" and (KEYRING_CONTAINER or -2) or -1))
        end)
    end
    local stamp=tostring(enabled)
    for _,binding in ipairs({"TOGGLEBACKPACK","OPENALLBAGS","TOGGLEBAG1","TOGGLEBAG2","TOGGLEBAG3","TOGGLEBAG4","TOGGLEKEYRING"}) do
        stamp=stamp..":"..table.concat({GetBindingKey(binding)},",")
    end
    if stamp==bagKeys.stamp then return end
    bagKeys.stamp=stamp
    ClearOverrideBindings(bagKeys)
    if enabled then
        for binding,mouse in pairs({TOGGLEBACKPACK="LeftButton",OPENALLBAGS="LeftButton",
            TOGGLEBAG1="Bag1",TOGGLEBAG2="Bag2",TOGGLEBAG3="Bag3",TOGGLEBAG4="Bag4",TOGGLEKEYRING="Keys"}) do
            for _,key in ipairs({GetBindingKey(binding)}) do
                SetOverrideBindingClick(bagKeys,false,key,"EchoLedgerBagKey",mouse)
            end
        end
    end
end
function UI.alignDroppedMenu()
    if shared.db.hud.shortcuts.align and not locked() then menu(true) end
end
-- Hide the competing carried-bag frame in the same render pass. Never intercept a bank.
local watched=setmetatable({},{__mode="k"})
local function redirectBag(other)
    if not shared.db or not shared.db.hud.inventory.enabled or not GetContainerItemInfo
        or other.isBank or not other.itemFrame or not other:IsShown() then return end
    if HideUIPanel then HideUIPanel(other) else other:Hide() end
    if not bags or not bags:IsShown() then UI.toggleBags(-1,true) end
end
function UI.watchVendorBags()
    if not shared.db.hud.inventory.enabled or not GetContainerItemInfo then return end
    for i=1,2 do
        local other=_G["DragonUI_BagsterFrame"..i]
        if other then
            if not watched[other] and other.HookScript then
                other:HookScript("OnShow",redirectBag);watched[other]=true
            end
            redirectBag(other)
        end
    end
end
function UI.updateExtras(force)
    if locked() then UI.pending=true;return end
    local ok,err=pcall(menu,force)
    if not ok then
        UI.menuActive=false;UI.menuTargets={}
        for _,tile in pairs(tiles) do tile:Hide();tile.hit:Hide() end
        report("Menu buttons",err)
    end
    local bag=tiles[12]
    if bag and bag:IsShown() and bag.count:IsShown() and (force or UI.spaceDirty or bag.lastFree==nil) then
        UI.spaceDirty=nil
        local free=capacity()
        if free~=bag.lastFree then bag.count:SetText(gold..free);bag.lastFree=free end
    end
    local enabled=shared.db.hud.inventory.enabled
    if force or UI.rebindBags then
        UI.rebindBags=false
        local custom=shared.db.customWindows==true and UI.menuActive and not UI.saved
        UI.bindZoneMap()
        UI.bindPaper(custom)
        UI.bindRecords(UI.menuActive and not UI.saved)
        UI.bindBook(custom)
        UI.bindTrees(custom)
        local bound,problem=pcall(bindBags,enabled)
        if not bound then report("Bag shortcuts",problem) end
    end
    if enabled then UI.watchVendorBags() end
    if force then UI.refreshBags() end
end

end)
