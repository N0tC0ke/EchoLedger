EchoLedgerModule("Collections", function(UI,shared)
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

-- One skin for Ebonhold's seven embedded pages. The original widgets still
-- own purchases, equipment, loadouts, summoning and the 3D preview scenes.
function UI.initCollections()
    local names={"Echoes","Skill Tree","Transmog","Mounts","Companions","Prestige","Journal"}
    local icons={"Spell_Arcane_Arcane01","Ability_Marksmanship","INV_Chest_Cloth_17","Ability_Mount_RidingHorse","INV_Box_PetCarrier_01","Achievement_Level_80","INV_Misc_Book_09"}
    local masks={WARRIOR=1,PALADIN=2,HUNTER=4,ROGUE=8,PRIEST=16,DEATHKNIGHT=32,SHAMAN=64,MAGE=128,WARLOCK=256,DRUID=1024}
    local filters={"My class","All classes","Discovered","Undiscovered","Tomes","Favorites"}
    local shades={1,2,4,3,6,7,5}
    local quality={"|cffb7c1ce","|cffeff5ff","|cff7be998","|cff70b9ff","|cffce97ff","|cffffb456","|cffffda71"}
    local rarity={17,18,6,2,4,8,9}
    local hub,root,paint,refresh,apply,showSettings
    local function pos(o,parent,x,y,w,h)
        o:ClearAllPoints();o:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);o:SetSize(w,h)
    end
    local function cfg() return shared.db.hud.collections end
    local function selected()
        local tab=(PanelTemplates_GetSelectedTab and PanelTemplates_GetSelectedTab(root)) or root.selectedTab or 1
        if hub and hub.light and tab==1 then return 3 end
        return tab
    end
    local function tone() return palette[cfg().accent] or palette[shades[hub.tab] or 1] end
    local function shade(o,color,k)
        o:SetTexture(color[3]*k,color[4]*k,color[5]*k,1)
    end
    local function control(parent,title,width,fn)
        local b=button(parent,0,0,width,fn);b.keepColor=true;b.bg=fill(b,.06,.12,.17)
        caption(b,title);return b
    end
    local function placeButton(b,x,y,w,h)
        pos(b,b.owner or b:GetParent(),x,y,w,h)
        pos(b.label,b,1,(h-18)/2,w-2,18)
    end
    local function close()
        if HideUIPanel then HideUIPanel(root) else root:Hide() end
    end
    local function go(i)
        if i==selected() then return end
        hub.options:Hide()
        hub.light=i==3
        if hub.light then i=1 end
        if CollectionsJournal_SetTab then CollectionsJournal_SetTab(root,i)
        elseif SetCollectionsJournalShown then SetCollectionsJournalShown(true,i) end
        if hub.tab~=selected() or not hub.header:IsShown() then apply() end
    end
    local function peek(self)
        local a=self.item
        if not a or not cfg().tips then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(a.color..a.name)
        if utils and utils.GetSpellDescription then
            local ok,s=pcall(utils.GetSpellDescription,a.id,4000,math.max(1,a.stack))
            if ok and s and s~="" then GameTooltip:AddLine(s,.89,.94,1,true) end
        else UI.spellTip(a.id,a.name) end
        GameTooltip:AddLine("Right-click to toggle favorite.",.55,.88,.84)
        GameTooltip:Show()
    end
    local function fit(percent)
        if locked() then return end
        local c=cfg()
        local limit=math.min(160,math.floor(100*(UIParent:GetWidth()-30)/root:GetWidth()),
            math.floor(100*(UIParent:GetHeight()-30)/(root:GetHeight()+40)))
        if percent then c.scale=clamp(math.floor(percent+.5),math.min(45,limit),limit) end
        local scale=math.min(c.scale,limit)/100
        root:SetScale(scale)
        hub.header.scaleText:SetText(muted..math.floor(scale*100+.5).."%")
        if root.GetLeft and root:GetLeft() and root:GetTop() then
            local x,y=root:GetLeft()*scale,root:GetTop()*scale
            local left=clamp(x,8,UIParent:GetWidth()-root:GetWidth()*scale-8)
            local top=clamp(y,(root:GetHeight()+38)*scale+8,UIParent:GetHeight()-8)
            if math.abs(x-left)>.5 or math.abs(y-top)>.5 then
                root:ClearAllPoints();root:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left/scale,top/scale)
            end
        end
    end
    local function zoom(_,d) fit(root:GetScale()*100+5*d) end
    local function service() return ProjectEbonhold.PerkService or {} end
    local function confirm(message,fn)
        local d=hub.confirm
        d.message:SetText(message);d.accept=fn;d:Show()
    end
    local function changeSlot(a)
        if not a or a.stack<=0 then return say("Select an Echo from My Run first.") end
        local svc=service()
        local fn=a.locked and svc.UnlockPerk or svc.LockPerk
        if not fn then return say("Permanent slots unavailable.") end
        if not a.locked and hub.kept>=hub.capacity then return say("No free permanent slots.") end
        confirm(a.locked and ("Remove "..a.name.." from its permanent slot?") or ("Keep "..a.name.." between runs?"),function()
            if locked() or hub.byId[a.id]~=a then return say("Check your selection and retry outside combat.") end
            fn(a.id)
            if svc.RequestGrantedPerks then svc.RequestGrantedPerks() end
        end)
    end
    local function builds()
        local box=hub.builds
        local svc=service()
        local slots=svc.GetServerBuildSlots and svc.GetServerBuildSlots()
        local max=svc.GetServerMaxSlots and svc.GetServerMaxSlots() or 0
        local unlocked=svc.GetServerUnlockedSlots and svc.GetServerUnlockedSlots() or max
        local current=svc.GetServerActiveSlot and svc.GetServerActiveSlot() or 1
        local wish=svc.GetServerActiveDesign and svc.GetServerActiveDesign() or 0
        local ids={}
        if slots then
            for i=1,max do ids[i]=i end
            for id in pairs(slots) do if type(id)=="number" and id>max then ids[#ids+1]=id end end
            table.sort(ids)
        end
        box.offset=clamp(box.offset or 0,0,math.max(0,#ids-8))
        box.title:SetText(shared.mint.."LOADOUTS   "..muted..(#ids>0 and "Wheel to scroll" or "Waiting for server"))
        for i,b in ipairs(box.rows) do
            local id=ids[i+box.offset];show(b,id)
            if id then
                local item=slots[id]
                local design=id>max
                local on=id==(design and wish or current)
                local name=item and item.name and item.name~="" and item.name or (design and "Wishlist " or "Loadout ")..id
                local cost=not design and id>unlocked and svc.GetServerSlotCostGold and svc.GetServerSlotCostGold(id)
                local unavailable=not design and id>unlocked
                local state=on and (design and "Following" or "Active") or design and "Follow" or
                    unavailable and (cost and cost>0 and cost.."g" or "Locked") or item and "Switch" or "Start"
                caption(b,(on and shared.mint or unavailable and muted or gold)..state.."   "..name)
                b.choose=function()
                    if not design and on then return end
                    local message
                    if unavailable then
                        if id~=unlocked+1 or not cost or cost<=0 or not svc.UnlockServerBuildSlot then return say("Unlock the next available slot first.") end
                        message="Spend "..cost.." gold to unlock loadout "..id.." on this account?"
                    elseif design then
                        message=on and "Stop following this wishlist?" or "Follow "..name.."? Matching draws may be auto-picked if enabled."
                    else
                        message="Switch to "..name.."? Your Echoes, locks, rerolls and banishes stay with the current loadout."
                    end
                    box:Hide()
                    confirm(message,function()
                        if locked() or svc.GetServerBuildSlots()~=slots or slots[id]~=item then return say("Recheck loadouts outside combat.") end
                        if unavailable then
                            if svc.GetServerUnlockedSlots()+1==id and svc.GetServerSlotCostGold(id)==cost then svc.UnlockServerBuildSlot() end
                        elseif svc.ActivateServerBuildSlot then
                            if svc.ActivateServerBuildSlot(on and 0 or id)==false then say("Loadout service busy. Try again.") end
                        end
                    end)
                end
            end
        end
    end
    local function toggleBuilds()
        local box=hub.builds
        if box:IsShown() then box:Hide();return end
        hub.options:Hide();box:Show();builds()
        local svc=service()
        if svc.RequestServerBuildSlots then svc.RequestServerBuildSlots() end
    end
    local function makeTools(pane)
        hub.slots={};hub.byId={}
        hub.lock=control(pane,"Keep",104,function() changeSlot(hub.chosen) end)
        hub.orbs=control(pane,"Orbs",115,function()
            local orb=ProjectEbonhold.OrbService
            local a=hub.chosen
            if not a or a.locked or a.stack<=0 then return say("Select a non-permanent Echo from My Run.") end
            if not (orb and orb.GetCharges and orb.GetCharges()>0 and orb.Arm and orb.SpendOn) then return say("No orbs available.") end
            orb.Arm();orb.SpendOn(a.id)
        end)
        hub.tome=control(pane,"Tome",92,function()
            local a=hub.chosen;local svc=service()
            if a and a.tome and a.known and svc.ToggleTomeEcho then
                confirm("Toggle "..a.name.." in your Echo pool?",function()
                    if hub.byId[a.id]==a then svc.ToggleTomeEcho(a.id) end
                end)
            end
        end)
        hub.load=control(pane,"Loadouts",180,toggleBuilds)
        local box=CreateFrame("Frame",nil,pane);hub.builds=box;hub.header.builds=box
        box:SetSize(328,281);box:SetPoint("TOPRIGHT",pane,"TOPRIGHT",0,-44)
        box:SetFrameLevel(pane:GetFrameLevel()+8);box:EnableMouse(true);fill(box,.026,.057,.091,1)
        box.title=text(box,9,7,288)
        placeButton(control(box,"X",24,function() box:Hide() end),298,4,24,21)
        box.rows={}
        for i=1,8 do
            local b=control(box,"",312,function(self) self.choose() end)
            box.rows[i]=b;placeButton(b,8,31+(i-1)*31,312,27)
        end
        box:EnableMouseWheel(true);box:SetScript("OnMouseWheel",function(self,d) self.offset=(self.offset or 0)-d;builds() end)
        box:Hide()
        local d=CreateFrame("Frame",nil,pane);hub.confirm=d;hub.header.confirm=d
        d:SetFrameLevel(pane:GetFrameLevel()+15);d:SetAllPoints(pane);d:EnableMouse(true);fill(d,.01,.02,.04,.90)
        d.message=text(d,0,0,410,"CENTER");d.message:ClearAllPoints();d.message:SetPoint("CENTER",0,22);d.message:SetHeight(76)
        if d.message.SetWordWrap then d.message:SetWordWrap(true) end
        d.ok=control(d,shared.mint.."Confirm",108,function()
            local fn=d.accept;d:Hide();d.accept=nil;if fn then fn() end
        end)
        d.cancel=control(d,"Cancel",108,function() d.accept=nil;d:Hide() end)
        d.ok:ClearAllPoints();d.ok:SetPoint("CENTER",-60,-35)
        d.cancel:ClearAllPoints();d.cancel:SetPoint("CENTER",60,-35);d:Hide()
    end
    local function tools(w)
        local api=ProjectEbonhold
        local svc=service()
        local a=hub.chosen
        local total=math.max(hub.capacity,1+#(api.SoulAshesMilestones or {}))
        local size=math.min(38,math.floor((w-367)/total)-4)
        for i=1,total do
            local b=hub.slots[i]
            if not b then
                b=control(hub.pane,"",38,function(self,mouse)
                    if self.item then
                        if mouse=="RightButton" then changeSlot(self.item) else hub.chosen=self.item;paint() end
                    elseif i<=hub.capacity then changeSlot(hub.chosen)
                    else say("Unlock more slots through Soul Ash milestones.") end
                end)
                hub.slots[i]=b;b:RegisterForClicks("LeftButtonUp","RightButtonUp")
                b.icon=rect(b,2,2,34,34,1,1,1);b.icon:SetDrawLayer("ARTWORK")
                b:SetScript("OnEnter",function(self)
                    if self.item then peek(self) elseif cfg().tips then
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                        GameTooltip:SetText(i<=hub.capacity and "Keep the selected Echo between runs" or "Locked  /  Soul Ash milestone")
                        GameTooltip:Show()
                    end
                end)
            end
            b.item=hub.byId[hub.permanent[i]]
            placeButton(b,(i-1)*(size+4),23-size/2,size,size);b:Show()
            b.icon:SetSize(size-4,size-4);show(b.icon,b.item or i>hub.capacity)
            b.icon:SetTexture(b.item and b.item.icon or "Interface\\Buttons\\LockButton-Locked-Up")
            b.icon:SetAlpha(b.item and 1 or .55)
            shade(b.bg,palette[i<=hub.capacity and 3 or 17],b.item and .85 or .16)
            caption(b,not b.item and i<=hub.capacity and gold.."+" or "")
        end
        for i=total+1,#hub.slots do hub.slots[i]:Hide() end
        local x=total*(size+4)+4
        placeButton(hub.lock,x,6,96,34)
        caption(hub.lock,(a and a.locked and gold.."Release" or shared.mint.."Keep").." "..hub.kept.."/"..hub.capacity)
        local orb=api.OrbService
        placeButton(hub.orbs,x+101,6,102,34)
        caption(hub.orbs,gold.."Orbs  "..(orb and orb.GetCharges and orb.GetCharges() or "-"))
        local tome=a and a.tome and a.known and svc.ToggleTomeEcho
        show(hub.tome,tome)
        if tome then
            placeButton(hub.tome,x+208,6,98,34)
            caption(hub.tome,svc.IsTomeEchoDisabled and svc.IsTomeEchoDisabled(a.id) and "Enable" or "Disable")
        end
        local width=math.min(292,w-x-(tome and 311 or 208))
        placeButton(hub.load,w-width,6,width,34)
        local live=svc.GetServerActiveSlot and svc.GetServerActiveSlot() or 1
        local slots=svc.GetServerBuildSlots and svc.GetServerBuildSlots() or {}
        local wish=svc.GetServerActiveDesign and svc.GetServerActiveDesign()
        local name=slots[live] and slots[live].name
        caption(hub.load,shared.mint..(name and name~="" and name or "Loadout "..live)..(slots[wish] and gold.." / "..(slots[wish].name or "Wishlist") or "").."  v")
        hub.live=live;hub.wish=wish;hub.slotData=slots;hub.charges=orb and orb.GetCharges and orb.GetCharges()
        if hub.builds:IsShown() then builds() end
    end
    local function page(v,delta)
        v.page=(v.page-1+delta)%v.pages+1;paint()
    end
    local function entry(v)
        local b=button(v,0,0,160,function(self,mouse)
            if not self.item then return end
            if mouse=="RightButton" then
                local stars=cfg().stars;local id=self.item.id
                stars[id]=not stars[id] or nil;refresh()
            else
                hub.chosen=self.item;paint()
            end
        end)
        b.label:Hide();b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b.bg=fill(b,.04,.08,.12)
        b.line=rect(b,0,0,3,20,1,1,1);b.line:SetDrawLayer("BORDER")
        b.rim=rect(b,0,0,1,1,1,1,1);b.rim:SetDrawLayer("BORDER")
        b.rank=rect(b,0,0,1,2,1,1,1);b.rank:SetDrawLayer("ARTWORK")
        b.art=rect(b,5,4,31,31,1,1,1);b.art:SetDrawLayer("ARTWORK");b.art:SetTexCoord(.07,.93,.07,.93)
        b.name=text(b,44,2,126);b.meta=text(b,44,22,126);b.count=text(b,0,0,36,"RIGHT")
        for _,t in ipairs({b.name,b.meta,b.count}) do UI.fonts[t]=nil end
        b:SetScript("OnEnter",function(self) UI.hover(self,true);peek(self) end)
        b:SetScript("OnLeave",UI.leaveButton)
        return b
    end
    local function column(parent,title)
        local v=CreateFrame("Frame",nil,parent)
        v.pool={};v.items={};v.page=1;v.pages=1;v.name=title
        fill(v,.024,.046,.078,.99)
        v.title=text(v,10,7,220);v.num=text(v,0,0,90,"RIGHT")
        v.empty=text(v,0,0,220,"CENTER")
        v.progress=rect(v,6,29,1,2,.34,.9,.76)
        v.prev=control(v,"<",30,function() page(v,-1) end)
        v.next=control(v,">",30,function() page(v,1) end)
        v:EnableMouseWheel(true);v:SetScript("OnMouseWheel",function(_,d) page(v,d>0 and -1 or 1) end)
        return v
    end
    local function drawColumn(v,w,h,cols)
        local c=cfg()
        local gap=4
        local rows=math.max(1,math.floor((h-39)/(c.dense and 39 or 54)))
        local step=math.floor((h-38)/rows)
        local span=(w-12+gap)/cols
        local size=step-gap;local width=span-gap
        local per=rows*cols
        v.pages=math.max(1,math.ceil(#v.items/per));v.page=clamp(v.page,1,v.pages)
        local start=(v.page-1)*per
        local count=math.min(per,#v.items-start)
        local n=v==hub.run and hub.kept or hub.seen
        v.title:SetWidth(w-134)
        v.title:SetText(tone()[2]..v.name.." "..#v.items..(w>352 and muted.."   "..n..(v==hub.run and " permanent" or " discovered") or ""))
        v.progress:SetWidth(math.max(1,(w-12)*n/math.max(1,#v.items)))
        shade(v.progress,v==hub.run and palette[3] or tone(),1);show(v.progress,n>0)
        pos(v.num,v,w-100,7,60,18);v.num:SetText(muted..v.page.."/"..v.pages)
        placeButton(v.prev,w-126,5,26,21);placeButton(v.next,w-33,5,26,21)
        pos(v.empty,v,4,h/2-9,w-8,18);show(v.empty,count==0)
        v.empty:SetText(muted..(v==hub.run and "No active Echoes" or "No matching Echoes"))
        for i=1,count do
            local b=v.pool[i] or entry(v);v.pool[i]=b
            local a=v.items[start+i];b.item=a
            local x=6+((i-1)%cols)*span
            pos(b,v,x,34+math.floor((i-1)/cols)*step,width,size)
            local on=hub.chosen==a
            local tint=palette[rarity[a.q+1] or 3]
            local color=a.locked and palette[3] or tint
            shade(b.bg,on and tone() or color,on and .27 or a.stack>0 and .16 or a.known and .105 or .062)
            b.line:SetHeight(size);shade(b.line,on and tone() or color,on and 1 or a.known and .78 or .17)
            local icon=math.min(38,size-6)
            pos(b.rim,b,5,(size-icon)/2-1,icon+2,icon+2)
            shade(b.rim,color,a.known and .86 or .27)
            pos(b.art,b,6,(size-icon)/2,icon,icon)
            pos(b.rank,b,icon+11,size-2,math.max(1,(width-icon-12)*math.min(1,a.stack/math.max(1,a.max or a.stack))),2)
            shade(b.rank,a.locked and palette[3] or tone(),1);show(b.rank,a.stack>0)
            b.art:SetTexture(a.icon or "Interface\\Icons\\INV_Misc_Book_09")
            if b.art.SetDesaturated then b.art:SetDesaturated(not a.known and c.dim) end
            local left=icon+12
            local badge=a.stack>0 and 40 or 0
            pos(b.name,b,left,2,width-left-badge-4,c.dense and size-4 or size-19)
            if b.name.SetWordWrap then b.name:SetWordWrap(not c.dense) end
            panelFont(b.name,c,c.dense and 11 or 12,false)
            b.name:SetText((c.stars[a.id] and gold.."* " or "")..(not a.known and c.dim and muted or a.color)..a.name)
            pos(b.count,b,width-44,math.floor((size-18)/2),40,18)
            panelFont(b.count,c,12,false)
            b.count:SetText(a.stack>0 and (a.locked and gold or shared.mint)..(a.max and a.max>0 and (a.stack.."/"..a.max) or ("x"..a.stack)) or "")
            pos(b.meta,b,left,size-17,width-left-6,16);panelFont(b.meta,c,10,false)
            b.meta:SetText(a.locked and gold.."Permanent" or a.stack>0 and shared.mint.."Active" or muted..(a.tome and "Tome  " or "")..(a.known and "Discovered" or "Undiscovered"))
            show(b.meta,not c.dense);b:Show()
        end
        for i=count+1,#v.pool do v.pool[i]:Hide();v.pool[i].item=nil end
    end
    paint=function()
        local c=cfg();local w,h=root:GetWidth()-20,root:GetHeight()-48
        local pane=hub.pane
        pos(pane,root,10,37,w,h)
        local left=math.floor(w*.34)
        local wide=w-left-8
        tools(w)
        local body=h-171
        pos(hub.run,pane,0,86,left,body);pos(hub.catalog,pane,left+8,86,wide,body)
        pos(hub.searchBg,pane,0,50,w-408,29);pos(hub.search,pane,8,50,w-446,29)
        show(hub.prompt,hub.query=="")
        placeButton(hub.clear,w-437,52,26,25);placeButton(hub.filter,w-400,50,151,29)
        placeButton(hub.sort,w-243,50,117,29);placeButton(hub.manage,w-120,50,120,29)
        caption(hub.manage,c.filter==6 and shared.mint.."My class" or gold.."Favorites");caption(hub.filter,tone()[2]..filters[c.filter]);caption(hub.sort,({"Name","Rarity","Favorites"})[c.order])
        drawColumn(hub.run,left,body,math.max(1,math.floor(left/243)))
        drawColumn(hub.catalog,wide,body,math.max(1,math.floor(wide/217)))
        local d=hub.info;pos(d,pane,0,h-78,w,78)
        local a=hub.chosen
        d.title:SetWidth(w-82)
        if a then
            d.icon:SetTexture(a.icon or "Interface\\Icons\\INV_Misc_Book_09")
            d.title:SetText(a.color..a.name.."   "..gold..a.stack.."/"..(a.max or "?").."   "..muted..(a.locked and "Permanent" or a.stack>0 and "In this run" or a.known and "Discovered" or "Undiscovered"))
            if not a.desc and utils and utils.GetSpellDescription then
                local ok,s=pcall(utils.GetSpellDescription,a.id,4000,math.max(1,a.stack))
                if ok then a.desc=s end
            end
            pos(d.body,d,66,26,w-80,48)
            UI.references(d,"collections",c,"|cffd2e0ee"..(a.desc or "Hover the Echo for details."))
        else
            d.title:SetText(muted.."Select an Echo to inspect its effects.")
            if d.refs then d.refs:Hide() end
        end
        show(d.icon,a)
    end
    local function filterCatalog()
        local c=cfg()
        local list={}
        for _,a in ipairs(hub.library) do
            local match=c.filter==1 and a.mine or c.filter==2 or c.filter==3 and a.known or
                c.filter==4 and not a.known or c.filter==5 and a.tome or c.filter==6 and c.stars[a.id]
            if match and (hub.query=="" or a.key:find(hub.query,1,true)) then list[#list+1]=a end
        end
        hub.seen=0
        for _,a in ipairs(list) do if a.known then hub.seen=hub.seen+1 end end
        hub.catalog.items=list
        paint()
    end
    refresh=function()
        local api=ProjectEbonhold or {}
        local svc=api.PerkService or {}
        local discovered=svc.GetDiscoveredEchoes and svc.GetDiscoveredEchoes() or {}
        local active,permanent={},{}
        hub.permanent={};hub.byId={}
        local function collect(p,keep)
            local id=tonumber(p.spellId)
            if not id then return end
            active[id]=(active[id] or 0)+(tonumber(p.stack or p.stacks) or 1)
            if keep then permanent[id]=true;hub.permanent[#hub.permanent+1]=id end
        end
        local state=EbonAPI and EbonAPI.State
        local normal=state and state.GetOwned and state.GetOwned()
        local held=state and state.GetLocked and state.GetLocked()
        if normal and normal.perks and (#normal.perks>0 or not svc.GetGrantedPerks) then
            for _,p in ipairs(normal.perks) do collect(p,false) end
        else
            for _,group in pairs(svc.GetGrantedPerks and svc.GetGrantedPerks() or {}) do
                for _,p in ipairs(group) do collect(p,false) end
            end
        end
        local kept=svc.GetLockedPerks and svc.GetLockedPerks()
        if not kept or #kept==0 then kept=held and held.perks or {} end
        for _,p in ipairs(kept) do collect(p,true) end
        hub.capacity=math.max(#hub.permanent,svc.GetMaximumPermanentEchoes and svc.GetMaximumPermanentEchoes() or 0,held and held.maxSlots or 0)
        local mask=masks[UI.class] or 0
        local c=cfg()
        local old=hub.chosen and hub.chosen.id
        hub.chosen=nil;hub.library={};hub.run.items={}
        local function insert(id,data)
            if not active[id] and (data.disabled or not data.classMask or data.classMask==0) then return end
            local meta=hub.names[id]
            if not meta then
                local name,_,icon=GetSpellInfo(id)
                if not name and not active[id] then return end
                meta={name=name or ("Echo "..id),icon=icon}
                meta.key=meta.name:lower().." "..id.." "..table.concat(data.families or {}," "):lower()
                if name then hub.names[id]=meta end
            end
            local q=data.quality or 0
            local a={id=id,name=meta.name,key=meta.key,icon=meta.icon,q=q,color=quality[q+1] or gold,
                stack=active[id] or 0,max=data.maxStack,tome=data.isTome,locked=permanent[id],
                known=active[id]~=nil or discovered[id]~=nil,
                mine=mask==0 or math.floor((data.classMask or 0)/mask)%2==1}
            hub.byId[id]=a
            if old==id then hub.chosen=a end
            if active[id] then table.insert(hub.run.items,a) end
            table.insert(hub.library,a)
        end
        local catalog=api.PerkDatabase or {}
        for id,data in pairs(catalog) do insert(id,data) end
        for id in pairs(active) do if not catalog[id] then insert(id,{}) end end
        local function less(a,b)
            if c.order==3 and (not not c.stars[a.id])~=(not not c.stars[b.id]) then return c.stars[a.id] end
            if c.order==2 and a.q~=b.q then return a.q>b.q end
            if a.name~=b.name then return a.name<b.name end
            if a.q~=b.q then return a.q>b.q end
            return a.id<b.id
        end
        table.sort(hub.library,less)
        table.sort(hub.run.items,function(a,b)
            if a.locked~=b.locked then return not not a.locked end
            return less(a,b)
        end)
        hub.kept=#hub.permanent
        hub.chosen=hub.chosen or hub.run.items[1] or hub.library[1]
        local orb=api.OrbService
        local build=svc.GetActiveEchoLoadout and svc.GetActiveEchoLoadout()
        hub.status:SetText(shared.mint..#hub.run.items.." held    "..gold..(orb and orb.GetCharges and orb.GetCharges() or "-").." orbs   "..muted..(build and build.name or ""))
        filterCatalog()
    end
    -- Read only one slot in bounded slices. The native wardrobe builds the entire
    -- catalog synchronously and starts a grid of player models on first show.
    local function wardrobe()
        local f=CreateFrame("Frame",nil,root)
        f:EnableMouse(true);fill(f,.014,.028,.05,1)
        local slots={{"Head",1},{"Shoulders",3},{"Back",16},{"Chest",5},{"Shirt",4},{"Tabard",19},{"Wrists",9},{"Hands",10},{"Waist",6},{"Legs",7},{"Feet",8},{"Off hand",23},{"Shields",14},{"Weapons",0}}
        local rows,rail={},{}
        local slot,owned,pageNo=1,false,1
        local list,found,per,idx,query,known
        local status=text(f,155,8,425)
        local hint=text(f,154,0,500)
        local mode,prev,nextPage
        local function draw()
            local w,h=f:GetWidth(),f:GetHeight()
            local cols=math.max(1,math.floor((w-156)/205))
            per=cols*math.max(1,math.floor((h-78)/50))
            local pages=math.max(1,math.ceil(#list/per))
            pageNo=clamp(pageNo,1,pages)
            local span=math.floor((w-156)/cols)
            status:SetWidth(w-420)
            status:SetText(shared.mint..slots[slot][1]..muted.."   "..#list.." looks    "..pageNo.." / "..pages)
            caption(mode,owned and shared.mint.."Collected" or "All looks")
            for i,b in ipairs(rail) do
                shade(b.bg,tone(),slot==i and .32 or .09)
                caption(b,(slot==i and tone()[2] or muted)..slots[i][1])
            end
            for i=1,math.min(per,#list-(pageNo-1)*per) do
                local b=rows[i]
                if not b then
                    b=button(f,0,0,190,function(self)
                        if DressUpItemLink then DressUpItemLink(self.link or ("item:"..self.id)) end
                    end)
                    rows[i]=b;b.label:Hide();b.bg=fill(b,.05,.09,.13)
                    b.art=rect(b,5,5,36,36,1,1,1);b.art:SetDrawLayer("ARTWORK")
                    b.name=text(b,49,5,130);b.note=text(b,49,24,130)
                    b:SetScript("OnEnter",function(self)
                        UI.hover(self,true)
                        if cfg().tips then
                            GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetHyperlink("item:"..self.id)
                        end
                    end)
                    b:SetScript("OnLeave",UI.leaveButton)
                end
                local id=list[(pageNo-1)*per+i]
                local name,link,q,_,_,_,_,_,_,icon=GetItemInfo(id)
                b.id=id;b.link=link
                pos(b,f,152+(i-1)%cols*span,38+math.floor((i-1)/cols)*50,span-4,46)
                b.name:SetWidth(span-57);b.note:SetWidth(span-57)
                b.art:SetTexture(icon or (GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
                b.name:SetText((quality[(q or 1)+1] or gold)..(name or ("Item "..id)))
                b.note:SetText((known[id] and shared.mint.."Collected" or muted.."Source").."  #"..id)
                b:Show()
            end
            for i=math.max(1,math.min(per,#list-(pageNo-1)*per)+1),#rows do rows[i]:Hide() end
            hint:SetText(muted.."Click to try on one look. Apply outfits in the original wardrobe.")
        end
        local function start()
            local data=Ebonhold and Ebonhold.AppearanceFlat or {}
            known=ezCollections and ezCollections.Collections and ezCollections.Collections.Appearances or {}
            idx=1;list={};found={};pageNo=1
            query=tonumber(f.search:GetText())
            for _,b in ipairs(rows) do b:Hide() end
            status:SetText(muted.."Reading "..slots[slot][1].."...")
            hint:SetText("")
            local key=slots[slot][2]
            f:SetScript("OnUpdate",function(self)
                local stop=math.min(#data-5,idx+1199*6)
                while idx<=stop do
                    local id,display,class,sub,inv=data[idx],data[idx+1],data[idx+3],data[idx+4],data[idx+5]
                    idx=idx+6
                    if class==2 then inv=0 elseif sub==6 then inv=14 elseif inv==20 then inv=5 end
                    if inv==key and (not query or query==id) and (not owned or known[id]) then
                        local k=class==2 and (sub.."/"..display) or display
                        if not found[k] then
                            list[#list+1]=id;found[k]=#list
                        elseif known[id] then list[found[k]]=id end
                    end
                end
                if idx>#data-5 then
                    self:SetScript("OnUpdate",nil);found=nil;draw()
                    if #data==0 then status:SetText(muted.."Appearance data unavailable") end
                end
            end)
        end
        local function turn(n) if not found then pageNo=pageNo+n;draw() end end
        f.search=CreateFrame("EditBox",nil,f);f.search:SetAutoFocus(false);f.search:SetFontObject(GameFontHighlightSmall)
        pos(f.search,f,10,3,128,26);fill(f.search,.07,.11,.16)
        local prompt=text(f,15,8,120);prompt:SetText(muted.."Item ID")
        f.search:SetScript("OnTextChanged",function(self) show(prompt,(self:GetText() or "")=="");start() end)
        f.search:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
        f.search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        for i,k in ipairs(slots) do
            rail[i]=control(f,k[1],132,function() slot=i;start() end)
        end
        mode=control(f,"All looks",116,function() owned=not owned;start() end)
        prev=control(f,"<",32,function() turn(-1) end)
        nextPage=control(f,">",32,function() turn(1) end)
        f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) turn(d>0 and -1 or 1) end)
        f:SetScript("OnHide",function(self) self:SetScript("OnUpdate",nil);self.search:ClearFocus();found=nil;list=nil end)
        function f:open(w,h)
            pos(self,root,8,36,w-16,h-44)
            local step=math.min(34,math.floor((h-86)/#rail))
            for i,b in ipairs(rail) do placeButton(b,8,38+(i-1)*step,132,step-2) end
            placeButton(mode,w-218,3,116,26);placeButton(prev,w-96,3,32,26);placeButton(nextPage,w-59,3,32,26)
            pos(hint,f,152,h-73,w-180,22)
            self:Show();start()
        end
        return f
    end
    local function makePage()
        local pane=CreateFrame("Frame",nil,root);hub.pane=pane
        pane:SetFrameLevel(root:GetFrameLevel()+55)
        pane:EnableMouse(true);fill(pane,.013,.028,.05,1)
        makeTools(pane)
        hub.run=column(pane,"MY RUN");hub.catalog=column(pane,"CATALOG")
        hub.searchBg=rect(pane,0,0,100,28,.045,.089,.129)
        hub.prompt=text(pane,8,56,205);hub.prompt:SetText(muted.."Find Echo, family or ID")
        local search=CreateFrame("EditBox",nil,pane);hub.search=search
        search:SetAutoFocus(false);search:SetFontObject(GameFontHighlightSmall)
        search:SetScript("OnTextChanged",function(self)
            hub.query=(self:GetText() or ""):lower();hub.catalog.page=1
            if hub.library then filterCatalog() end
        end)
        search:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
        search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        pane:SetScript("OnHide",function()
            search:ClearFocus();hub.builds:Hide();hub.confirm:Hide();hub.confirm.accept=nil
        end)
        hub.clear=control(pane,"X",26,function() search:SetText("");search:ClearFocus() end)
        hub.filter=control(pane,"",132,function(_,mouse)
            local c=cfg();c.filter=(c.filter-1+(mouse=="RightButton" and -1 or 1))%#filters+1
            hub.catalog.page=1;filterCatalog()
        end)
        hub.filter:RegisterForClicks("LeftButtonUp","RightButtonUp")
        hub.sort=control(pane,"",100,function() cfg().order=cfg().order%3+1;hub.catalog.page=1;refresh() end)
        hub.manage=control(pane,gold.."Favorites",116,function()
            local c=cfg();c.filter=c.filter==6 and 1 or 6;hub.catalog.page=1;filterCatalog()
        end)
        local d=CreateFrame("Frame",nil,pane);hub.info=d
        fill(d,.038,.071,.104,1);d.title=text(d,66,5,320,"LEFT","GameFontNormal")
        d.body=text(d,66,26,400);d.icon=rect(d,9,12,48,48,1,1,1);d.icon:SetDrawLayer("ARTWORK")
    end
    local function action()
        local tab=hub.tab
        if tab==1 then fit(160)
        elseif tab==2 then close();UI.toggleTree("passives")
        elseif tab==3 and hub.light then hub.ward.search:SetFocus()
        elseif tab==6 then hub.rewards=not hub.rewards;apply()
        elseif tab==7 then
            local j=ProjectEbonhold.Journal
            if j and j.ShowHome then j.ShowHome() end
        else
            local target=({[3]=WardrobeCollectionFrameSearchBox,[4]=MountJournalSearchBox,[5]=PetJournalSearchBox})[tab]
            if target and target:IsVisible() then target:SetFocus();target:HighlightText() end
        end
    end
    local function restore()
        if not hub then return end
        hub.light=nil
        if hub.skins then for _,skin in pairs(hub.skins) do skin:Hide() end end
        if hub.ward then hub.ward:Hide() end
        hub.header:Hide();hub.nav:Hide();hub.options:Hide();hub.pane:Hide();hub.bg:Hide()
        if hub.saved then
            for o,v in pairs(hub.saved) do
                o:SetAlpha(v.alpha)
                if v.shown then o:Show() end
                if v.mouse~=nil then o:EnableMouse(v.mouse) end
            end
            hub.saved=nil
            root:SetScale(hub.scale)
        end
    end
    local function mute(o,button)
        if not o or hub.saved[o] then return end
        local v={alpha=o:GetAlpha()}
        if button then v.mouse=not not o:IsMouseEnabled();o:EnableMouse(false) end
        hub.saved[o]=v;o:SetAlpha(0)
    end
    local function clearArt(o)
        if not o then return end
        mute(o)
        if o:IsShown() then hub.saved[o].shown=true;o:Hide() end
    end
    -- Keep native input, tooltip, disabled state and hold-to-rotate handlers.
    local function skinButton(b,label)
        if not b then return end
        hub.skins=hub.skins or {}
        local skin=hub.skins[b]
        if not skin then
            skin=CreateFrame("Frame",nil,b);skin:SetAllPoints(b);skin:EnableMouse(false)
            fill(skin,.045,.099,.156,1)
            local rule=rect(skin,0,0,1,2,.34,.81,.78);rule:SetDrawLayer("ARTWORK")
            rule:ClearAllPoints();rule:SetPoint("BOTTOMLEFT");rule:SetPoint("BOTTOMRIGHT")
            skin.text=text(skin,0,0,1,"CENTER");skin.text:ClearAllPoints();skin.text:SetAllPoints(skin)
            hub.skins[b]=skin
        end
        skin.text:SetText(shared.mint..(label or b:GetText() or ""));skin:Show()
    end
    showSettings=function()
        local p=hub.options
        if p:IsShown() then p:Hide();return end
        local c=cfg()
        local labels={"Accent   "..(palette[c.accent] and palette[c.accent][1] or "By tab"),
            "Tab icons   "..(c.icons and "On" or "Off"),"Echo cards   "..(c.dense and "Compact" or "Roomy"),
            "Dim unknown   "..(c.dim and "On" or "Off"),"Echo tips   "..(c.tips and "On" or "Off"),
            "Reset scale and center","Use original window"}
        for i,b in ipairs(p.rows) do caption(b,labels[i]) end
        p:Show()
    end
    local function build()
        hub={query="",names={},tabs={}}
        hub.bg=fill(root,.013,.028,.05,1)
        local head=CreateFrame("Frame","EchoLedgerCollections",root);hub.header=head
        head:SetFrameLevel(root:GetFrameLevel()+65)
        head.tabs=hub.tabs
        head:EnableMouse(true);head:RegisterForDrag("LeftButton")
        head:SetScript("OnDragStart",function()
            if locked() then return end
            hub.movable=root:IsMovable();root:SetMovable(true);root:StartMoving()
        end)
        head:SetScript("OnDragStop",function()
            if hub.movable~=nil then root:StopMovingOrSizing();root:SetMovable(hub.movable);hub.movable=nil end
        end)
        fill(head,.025,.054,.084)
        hub.line=rect(head,0,0,200,2,1,1,1)
        hub.title=text(head,12,9,155,"LEFT","GameFontNormal")
        hub.status=text(head,164,9,230)
        hub.action=control(head,"",116,action)
        head.action=hub.action
        for i,k in ipairs({"Dungeons","Raids"}) do
            local b=control(head,k,90,function()
                local tab=_G["EbonholdJournalFrame"..k.."Tab"]
                if tab and tab.Click then tab:Click() end
            end)
            placeButton(b,140+(i-1)*100,6,94,23);head[k]=b
        end
        head.gate=rect(head,0,33,1,2,1,1,1);head.gate:SetDrawLayer("ARTWORK")
        head.close=control(head,"X",24,close)
        head.cog=UI.iconButton(head,64,6,24,"cog",showSettings,"Collections settings")
        head.minus=control(head,"-",22,function()zoom(nil,-1)end)
        head.plus=control(head,"+",22,function()zoom(nil,1)end)
        head.scaleText=text(head,0,0,48,"CENTER")
        local nav=CreateFrame("Frame",nil,root);hub.nav=nav
        nav:SetFrameLevel(root:GetFrameLevel()+65)
        nav:EnableMouse(true);fill(nav,.012,.026,.045)
        for _,bar in ipairs({head,nav}) do bar:EnableMouseWheel(true);bar:SetScript("OnMouseWheel",zoom) end
        local grip=control(nav,"//",25,function() end);hub.grip=grip
        grip:RegisterForDrag("LeftButton")
        grip:SetScript("OnDragStart",function(self)
            if locked() then return end
            local x,y=GetCursorPosition()
            local start=root:GetScale()
            self:SetScript("OnUpdate",function()
                local px,py=GetCursorPosition()
                fit(100*(start+((px-x)*hub.w+(y-py)*hub.h)/((hub.w^2+hub.h^2)*UIParent:GetEffectiveScale())))
            end)
        end)
        local function stop(self) self:SetScript("OnUpdate",nil) end
        grip:SetScript("OnDragStop",stop);grip:SetScript("OnHide",stop)
        for i,name in ipairs(names) do
            local b=control(nav,name,98,function() go(i) end);hub.tabs[i]=b
            b.art=rect(b,6,5,21,21,1,1,1);b.art:SetDrawLayer("ARTWORK")
            b.art:SetTexture("Interface\\Icons\\"..icons[i]);b.art:SetTexCoord(.07,.93,.07,.93)
            b.rule=rect(b,0,30,98,2,1,1,1);b.rule:SetDrawLayer("ARTWORK")
        end
        makePage()
        head.slots=hub.slots;head.load=hub.load;head.lock=hub.lock;head.orbs=hub.orbs
        head.run=hub.run;head.catalog=hub.catalog;head.search=hub.search;head.pane=hub.pane
        local p=CreateFrame("Frame",nil,root);hub.options=p;head.options=p
        p:SetFrameLevel(root:GetFrameLevel()+70)
        p:SetSize(232,244);p:SetPoint("TOPRIGHT",root,"TOPRIGHT",-8,-36);p:EnableMouse(true)
        fill(p,.024,.044,.073,1);text(p,10,9,220):SetText(shared.mint.."COLLECTIONS")
        p.rows={}
        for i,key in ipairs({"accent","icons","dense","dim","tips","manage","native"}) do
            local b=control(p,"",212,function()
                local c=cfg()
                if key=="native" then
                    c.enabled=false;restore();say("Original collections on. Type /ledger echoes to restore Echo Ledger.");return
                elseif key=="manage" then
                    if not locked() then root:ClearAllPoints();root:SetPoint("CENTER");fit(100) end
                    p:Hide();return
                elseif key=="accent" then c.accent=(c.accent+1)%7
                else c[key]=not c[key] end
                apply();p:Hide();showSettings()
            end)
            p.rows[i]=b;placeButton(b,10,35+(i-1)*29,212,25)
        end
        p:Hide()
        if EbonAPI and EbonAPI.On then
            local function changed()
                if root:IsShown() and hub.pane:IsShown() then hub.dirty=true end
            end
            EbonAPI:On("SERVER_PERKS",changed);EbonAPI:On("SERVER_CATALOG",changed);EbonAPI:On("SERVER_LOADOUT",changed)
        end
        head:SetScript("OnUpdate",function(self,dt)
            hub.elapsed=(hub.elapsed or 0)+dt
            if hub.elapsed<.15 then return end
            hub.elapsed=0
            if hub.tab~=selected() or hub.w~=root:GetWidth() or hub.h~=root:GetHeight() then apply()
            elseif hub.pane:IsShown() then
                if hub.dirty then hub.dirty=nil;refresh()
                else
                    local svc=service()
                    local orb=ProjectEbonhold.OrbService
                    local slots=svc.GetServerBuildSlots and svc.GetServerBuildSlots()
                    if (slots and slots~=hub.slotData) or (svc.GetServerActiveSlot and svc.GetServerActiveSlot()~=hub.live)
                        or (svc.GetServerActiveDesign and svc.GetServerActiveDesign()~=hub.wish)
                        or (orb and orb.GetCharges and orb.GetCharges()~=hub.charges) then
                        tools(hub.pane:GetWidth())
                    end
                end
            end
        end)
    end
    apply=function()
        if not shared.db or not shared.db.hud or not shared.db.hud.collections or not root or not root:IsShown() then return end
        local c=cfg()
        if not shared.db.customWindows or not c.enabled then restore();return end
        if not hub then build() end
        if selected()==3 and not hub.light then
            -- A native NPC or an external addon opened the full wardrobe.
            -- Leave its model, sizing and update handlers entirely alone.
            restore();return
        end
        if not hub.saved then
            hub.saved={};hub.scale=root:GetScale()
            for _,r in ipairs({root:GetRegions()}) do
                if r~=hub.bg and (r:IsObjectType("Texture") or r==CollectionsJournalTitleText) then mute(r) end
            end
        end
        local tab=selected()
        if tab~=3 then hub.light=nil end
        for _,key in ipairs({"portrait","PortraitFrame","TopLeftCorner"}) do
            local art=root[key]
            clearArt(art)
        end
        clearArt(CollectionsJournalPortrait);clearArt(CollectionsJournalPortraitFrame)
        local journal=tab==4 and MountJournal or tab==5 and PetJournal
        if journal then
            local scene=journal.MountDisplay or journal.PetDisplay
            if scene then
                mute(scene.YesMountsTex or scene.YesPetsTex)
                local model=scene.ModelFrame
                if model then
                    skinButton(model.RotateLeftButton,"<");skinButton(model.RotateRightButton,">")
                end
            end
            skinButton(journal.MountButton or journal.SummonButton)
            skinButton(tab==4 and MountJournalFilterButton or PetJournalFilterButton,"Filter  v")
        end
        if not names[tab] then restore();return end
        if tab~=hub.tab then hub.options:Hide() end
        local w,h=root:GetWidth(),root:GetHeight()
        hub.tab=tab;hub.w=w;hub.h=h
        local t=tone()
        local head=hub.header
        local top=root:GetFrameLevel()+65
        for i=1,7 do
            local native=_G["CollectionsJournalTab"..i]
            if native then mute(native,true);top=math.max(top,native:GetFrameLevel()+10) end
        end
        fit()
        local level=math.min(115,top)
        head:SetFrameLevel(level);hub.nav:SetFrameLevel(level);hub.options:SetFrameLevel(level+5)
        hub.pane:SetFrameLevel(level-10)
        hub.bg:Show();head:Show();hub.nav:Show()
        pos(head,root,0,0,w,35);hub.line:SetWidth(w);shade(hub.line,t,1)
        hub.title:SetText(t[2]..names[tab]:upper())
        hub.status:SetWidth(math.max(10,w-492))
        local api=ProjectEbonhold or {}
        local note=({"Loadouts, locks and orbs","Soul Ash  "..number(tonumber(api.totalCommittedSoulAshes) or 0).." banked",
            "Appearance collection","Mount collection","Companion collection","Prestige milestones","Instances and boss loot"})[tab]
        local ps=api.PrestigeService
        if tab==6 and ps and ps.GetRank and ps.GetGateProgress and ps.GetGateThreshold then
            note="Rank "..ps.GetRank().."   "..number(ps.GetGateProgress()).." / "..number(ps.GetGateThreshold()).." ash"
        end
        local compact=(tab==3 and not hub.light) or tab==4 or tab==5
        if tab==3 and hub.light then note="Appearance browser   /   Item ID search" end
        local count=tab==4 and MountJournal and MountJournal.MountCount or tab==5 and PetJournal and PetJournal.PetCount
        if count and count.Count and count.Count:GetText() then note=note.."   "..count.Count:GetText() end
        if compact then
            pos(head,root,0,0,w,25);pos(hub.title,head,12,4,150,18);pos(hub.status,head,164,4,w-492,18)
        else
            pos(hub.title,head,12,9,150,18);pos(hub.status,head,164,9,w-492,18)
        end
        show(head.Dungeons,tab==7);show(head.Raids,tab==7);show(hub.status,tab~=7)
        head.gate:Hide()
        if tab==6 and ps then
            if ps.GetGateThreshold and ps.GetGateProgress and ps.GetGateThreshold()>0 then
                local fraction=clamp(ps.GetGateProgress()/ps.GetGateThreshold(),0,1)
                head.gate:SetWidth(math.max(1,w*fraction));shade(head.gate,t,1);head.gate:Show()
            end
            if hub.rewards and ps.GetPendingEssence then
                local spent,gain=ps.GetPendingEssence()
                note=number(spent).." shards  >  "..number(gain).." essence"
            end
        end
        hub.status:SetText(muted..note)
        placeButton(hub.action,w-314,6,107,23)
        caption(hub.action,t[2]..({"Fit","My tree","Search","Search","Search",hub.rewards and "Progress" or "Rewards","All instances"})[tab])
        placeButton(head.minus,w-200,6,23,23);placeButton(head.plus,w-127,6,23,23)
        pos(head.scaleText,head,w-177,9,50,18);head.scaleText:SetText(muted..math.floor(root:GetScale()*100+.5).."%")
        placeButton(head.close,w-29,6,23,23)
        head.cog:ClearAllPoints();head.cog:SetPoint("TOPRIGHT",-64,compact and -1 or -6)
        if compact then
            placeButton(hub.action,w-314,2,107,21)
            placeButton(head.minus,w-200,2,23,21);placeButton(head.plus,w-127,2,23,21)
            pos(head.scaleText,head,w-177,4,50,18);placeButton(head.close,w-29,2,23,21)
        end
        if tab==2 and skillTreeMaximizeButton then
            if not head.max then head.max=control(head,"<>",24,function()skillTreeMaximizeButton:Click()end) end
            placeButton(head.max,w-59,6,24,23)
        end
        if head.max then show(head.max,tab==2) end
        pos(hub.nav,root,0,h,w,36)
        -- Journal section switches live in our header, above the shared tab strip.
        if tab==7 then
            mute(EbonholdJournalFrameDungeonsTab,true);mute(EbonholdJournalFrameRaidsTab,true)
        end
        placeButton(hub.grip,w-26,3,24,30)
        local step=(w-30)/7
        for i,b in ipairs(hub.tabs) do
            local on=i==tab
            local color=palette[c.accent] or palette[shades[i]]
            local edge=step-3
            placeButton(b,3+(i-1)*step,2,edge,32)
            local art=c.icons and edge>=#names[i]*7+34
            show(b.art,art);b.art:SetAlpha(on and 1 or .69)
            pos(b.label,b,art and 26 or 1,7,edge-(art and 28 or 2),18)
            panelFont(b.label,c,step<115 and 12 or 13,false)
            caption(b,(on and "|cffffffff" or muted)..names[i])
            shade(b.bg,color,on and .31 or .106);b.rule:SetWidth(edge);shade(b.rule,color,on and 1 or .36)
        end
        local browse=tab==1 and w>=610 and h>=370
        show(hub.pane,browse)
        if tab==3 and hub.light then
            hub.ward=hub.ward or wardrobe();head.ward=hub.ward;hub.ward:SetFrameLevel(level-10)
            hub.ward:open(w,h)
        elseif hub.ward then hub.ward:Hide() end
        if browse then
            mute(ProjectEbonholdEchoJournal)
            if ProjectEbonholdEchoJournalSearchBox then ProjectEbonholdEchoJournalSearchBox:ClearFocus() end
            hub.dirty=nil;refresh()
        end
    end
    function UI.hookCollections()
        if not shared.db.customWindows then return end
        if root or not CollectionsJournal or not CollectionsJournal.HookScript then return end
        root=CollectionsJournal
        local function resetWardrobe()
            if shared.db.customWindows and cfg().enabled and selected()==3 and PanelTemplates_SetTab then PanelTemplates_SetTab(root,1) end
        end
        if not root:IsShown() then resetWardrobe() end
        root:HookScript("OnShow",function()
            if shared.db.customWindows and cfg().enabled then UI.switchSheet(true);apply() end
        end)
        root:HookScript("OnHide",function()
            restore();resetWardrobe()
            if hub then hub.tab=nil end
        end)
        if hooksecurefunc and CollectionsJournal_UpdateSelectedTab then
            hooksecurefunc("CollectionsJournal_UpdateSelectedTab",function(self)
                if self==root and root:IsShown() then apply() end
            end)
        end
        if root:IsShown() then apply() end
    end
    function UI.collectionsEnabled(on)
        cfg().enabled=on
        if not on then restore() elseif root and root:IsShown() then apply() end
    end
    function UI.openCollections(arg)
        local tab=({tree=2,transmog=3,mounts=4,companions=5,prestige=6,journal=7})[arg] or 1
        if not shared.db.customWindows then
            if SetCollectionsJournalShown then SetCollectionsJournalShown(true,tab)
            elseif ToggleCollectionsJournal then ToggleCollectionsJournal(tab)
            elseif EchoJournalMicroButton then EchoJournalMicroButton:Click() end
            return
        end
        UI.hookCollections()
        if not root then say("Collections are unavailable.");return end
        local c=cfg()
        if arg=="native" then c.enabled=false;restore();return end
        c.enabled=true
        if root:IsShown() then
            if not hub then build() end
            if selected()==tab and (tab~=3 or (hub and hub.light)) then apply()
            elseif tab==3 and selected()==3 then go(1);go(3) else go(tab) end
        else
            local base=tab==3 and 1 or tab
            if PanelTemplates_SetTab and selected()==3 then PanelTemplates_SetTab(root,base) end
            if SetCollectionsJournalShown then SetCollectionsJournalShown(true,base)
            elseif ToggleCollectionsJournal then ToggleCollectionsJournal(base) end
            if tab==3 and root:IsShown() then go(3) end
        end
    end
end
UI.initCollections()

end)
