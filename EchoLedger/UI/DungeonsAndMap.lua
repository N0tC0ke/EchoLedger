EchoLedgerModule("DungeonsAndMap", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local number=shared.number
local rect=shared.rect
local fill=shared.fill
local fontRoot=shared.fontRoot
local text=shared.text
local caption=shared.caption
local button=shared.button
local pos=shared.pos
local place=shared.place
local palette=shared.palette
local paint=shared.paint
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local frame=shared.frame
local base=shared.base
local panelFont=shared.panelFont
local drawWidget=shared.drawWidget
local report=shared.report
local parked=shared.parked

-- Preserve the actual minimap, its tracking pins, mouse handlers and zoom.
do
    local corners={"BOTTOMLEFT","BOTTOMRIGHT","TOPLEFT","TOPRIGHT"}
    local saved
    function UI.finderEye(reset)
        if locked() then return end
        local eye=MiniMapLFGFrame
        local anchor=not reset and UI.mapState and corners[shared.db.hud.dungeons.eye]
        if saved and (not anchor or eye~=saved.frame) then
            local o=saved.frame
            o:ClearAllPoints();o:SetParent(saved.parent);o:SetFrameStrata(saved.strata);o:SetFrameLevel(saved.level)
            for _,p in ipairs(saved.points) do o:SetPoint(unpack(p)) end
            saved=nil
        end
        if not anchor or not eye or not eye.GetNumPoints or not eye:GetParent() then return end
        local m=UI.widgets.map
        local x,y=anchor:find("LEFT") and 4 or -4,anchor:find("TOP") and -4 or 4
        if not saved then
            saved={frame=eye,parent=parked[eye] or eye:GetParent(),points={},strata=eye:GetFrameStrata(),level=eye:GetFrameLevel()}
            for i=1,eye:GetNumPoints() do saved.points[i]={eye:GetPoint(i)} end
        else
            local a,r,b,dx,dy=eye:GetPoint(1)
            if a==anchor and r==Minimap and b==a and dx==x and dy==y and eye:GetParent()==m then return end
        end
        eye:ClearAllPoints();eye:SetParent(m);eye:SetFrameStrata(m:GetFrameStrata());eye:SetFrameLevel(m:GetFrameLevel()+5)
        eye:SetPoint(anchor,Minimap,anchor,x,y)
    end
end
-- Instance objectives arrive as snapshots, including an explicit hidden snapshot.
do
    local panel,data,subscribed,request,parked,holder
    -- Same action as the Finder eye. Exiting must never disband a group
    -- or abandon a queue. Solo runs can have no party members.
    function UI.canExitDungeon()
        if not (MiniMapLFGFrame_TeleportOut or LFGTeleport) then return false end
        local inside,kind
        if IsInInstance then inside,kind=IsInInstance() end
        if inside==false or kind and kind~="party" then return false end
        if IsInLFGDungeon then return not not IsInLFGDungeon() end
        local mode=GetLFGMode and GetLFGMode()
        return inside and kind=="party" and (mode=="lfgparty" or mode=="abandonedInDungeon" or IsPartyLFG and IsPartyLFG()) or false
    end
    function UI.exitDungeon()
        if UI.saved or UI.unlocked then say("Lock the HUD before leaving the dungeon.");return end
        if locked() then say("Leave the dungeon after combat.");return end
        if not UI.canExitDungeon() then say("Dungeon Finder teleport is unavailable here.");return end
        if MiniMapLFGFrame_TeleportOut then MiniMapLFGFrame_TeleportOut() else LFGTeleport(true) end
    end
    -- Same currency textures as ProjectEbonhold.InstanceTracker.
    local art={"Interface\\Icons\\inv_10_jewelcrafting3_soulcage_frost","Interface\\Icons\\inv_112_arcane_orb"}
    local names={"Soul Shards","Orbs of Lost Memories"}
    local function leaveReward(b)
        if b.tip and b.tip.owner==b then b.tip.owner=nil;b.tip:Hide() end
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
    local function rewardHover(b)
        if not UI.tips("dungeons") then return end
        if b.itemID and GameTooltip.SetHyperlink then
            GameTooltip:SetOwner(b,"ANCHOR_LEFT")
            local ok=pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..b.itemID)
            if ok and (not GameTooltip.NumLines or GameTooltip:NumLines()>0) then
                GameTooltip:Show();return
            end
            GameTooltip:Hide()
        end
        local tip=b.tip
        tip.owner=b;tip.title:SetText(b.title);tip.detail:SetText(b.detail)
        tip:ClearAllPoints();tip:SetPoint("BOTTOM",b,"TOP",0,5);tip:Show()
    end
    local function rewardCell(f)
        local b=CreateFrame("Frame",nil,f)
        b:EnableMouse(true);b.tip=f.rewardTip
        b.icon=rect(b,0,1,20,20,1,1,1);b.icon:SetDrawLayer("ARTWORK")
        b.label=text(b,25,2,70,"LEFT","GameFontNormal")
        b:SetScript("OnEnter",rewardHover);b:SetScript("OnLeave",leaveReward)
        b:SetScript("OnHide",leaveReward)
        return b
    end
    local function cell(b,x,y,w,icon,label,title,detail,id)
        b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",x,y);b:SetSize(w,22)
        b.icon:SetTexture(icon);b.label:SetWidth(w-25);b.label:SetText(label)
        b.title=title;b.detail=detail;b.itemID=id;b:Show()
        if b.tip.owner==b or GameTooltip:IsOwned(b) then rewardHover(b) end
    end
    local function cacheReward(f)
        local b=f.cache
        local id=b.itemID
        local info=GetItemInfo and {GetItemInfo(id)} or {}
        local texture=info[10] or (GetItemIcon and GetItemIcon(id))
        local level=b.ilvl>0 and "  i"..b.ilvl or ""
        local title=info[1] or "Dungeon cache"
        cell(b,8,29,f:GetWidth()-16,texture or "Interface\\Icons\\INV_Crate_03",
            gold..title..level,gold..title,"Item #"..id..level,id)
        if info[1] and texture then b.retries=0 end
    end
    local sample={name="Gnomeregan",soulShards=8,orbs=3,bosses={
        {name="Grubbis",dead=true,looted=true},{name="Viscous Fallout",dead=true},
        {name="Electrocutioner 6000"},{name="Crowd Pummeler 9-60"},{name="Mekgineer Thermaplugg"}}}
    local function release()
        if parked and not locked() then
            if parked.f:GetParent()==holder then parked.f:SetParent(parked.parent) end
            parked=nil
        end
    end
    -- The built-in tracker can be collapsed or localized. Identify its
    -- frame through the module rather than inspecting every HUD child.
    local function findNative()
        local tracker=ProjectEbonhold and ProjectEbonhold.InstanceTracker
        local f=tracker and tracker.GetFrame and tracker.GetFrame() or ProjectEbonholdInstanceTracker
        if f and f~=UIParent and f~=WorldFrame and f~=panel and f.GetParent and f:GetParent() and f.SetParent then return f end
    end
    function UI.syncInstanceTracker()
        if locked() then return end
        if not UI.betaHidden and not (data and panel and panel:IsShown()) then release();return end
        local ok,f=pcall(findNative)
        if not ok then return end
        if parked and parked.f~=f then release() end
        if not f or holder and f:GetParent()==holder then return end
        if not holder then holder=CreateFrame("Frame",nil,UIParent);holder:Hide() end
        local parent=f:GetParent()
        if pcall(f.SetParent,f,holder) then parked={f=f,parent=parent} end
    end
    local function build()
        local f=frame("EchoLedgerDungeonProgress")
        f.rows={};f:EnableMouse(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function()
            if not f.linked and not locked() then UI.remember();f.dragging=true;f:StartMoving() end
        end)
        f:SetScript("OnDragStop",function()
            if not f.dragging then return end
            f:StopMovingOrSizing();f.dragging=nil;pos(f);place(f)
        end)
        f:SetScript("OnMouseUp",function(_,key)
            if key=="RightButton" and not locked() then UI.openPage("Dungeons") end
        end)
        fill(f,.026,.043,.066,.96);f.header=rect(f,0,0,260,24,.065,.105,.15)
        f.title=text(f,8,3,179,"LEFT","GameFontNormal")
        f.count=text(f,187,3,44,"RIGHT","GameFontNormal")
        f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-29,-3)
        f.mini=button(f,2,1,24,function()
            UI.remember();f.cfg.collapsed=not f.cfg.collapsed;UI.drawRun()
        end,true)
        f.leaveDungeon=button(f,6,0,120,UI.exitDungeon)
        fill(f.leaveDungeon,.23,.09,.10,.95)
        caption(f.leaveDungeon,"|cffffb5a4Leave Dungeon|r","Teleport out and stay in the group")
        f.track=rect(f,0,24,260,3,.12,.20,.27)
        f.progress=rect(f,0,24,1,3,.27,.87,.72)
        local tip=CreateFrame("Frame",nil,f)
        tip:Hide();tip:SetFrameStrata("TOOLTIP");tip:SetSize(224,49);tip:SetClampedToScreen(true)
        tip:EnableMouse(false);fill(tip,.025,.048,.075,.99);rect(tip,0,0,224,2,.34,.81,.93)
        tip.title=text(tip,9,6,206,"LEFT","GameFontNormal")
        tip.detail=text(tip,9,25,206)
        f.rewardTip=tip
        f.loot=text(f,0,0,246,"LEFT")
        f.loot:ClearAllPoints();f.loot:SetPoint("BOTTOMLEFT",8,5)
        f.shards=rewardCell(f);f.orbs=rewardCell(f);f.cache=rewardCell(f)
        return f
    end
    -- Reuse one non-interactive preview. Mouse wheel stays on the boss row.
    local drops
    local perPage=10
    local quality={[0]="|cffaaaaaa","|cfff5f8ff","|cff67ee68","|cff6ab1ff","|cffc68bff","|cffffa04b","|cffffdc80","|cffffdc80"}
    local function lootKey(name)
        return (name:lower():gsub("[^a-z0-9]",""))
    end
    -- The installed Adventure Journal may vary drops by Torment and
    -- realm release. Read its data without opening it or changing filters.
    local function patchAllows(condition,release)
        if not condition or not release then return true end
        local neg,op,n=condition:match("^(!?)(%d+):(%d+)$")
        if not op then return true end
        local current,threshold=release-1,tonumber(n)
        local match=({["0"]=current==threshold,["1"]=current>threshold,["2"]=current<threshold,
                      ["3"]=current>=threshold,["4"]=current<=threshold})[op]
        return match==nil or match~=(neg=="!")
    end
    local function journalDrops(b)
        local journal=ProjectEbonhold and ProjectEbonhold.JournalData
        if not journal or not journal.items then return end
        local zone,name=lootKey(b.instance),lootKey(b.boss)
        local list=b.raid and journal.raids or journal.dungeons
        local boss
        for _,instance in ipairs(list or {}) do
            if lootKey(instance.name)==zone then
                for _,entry in ipairs(instance.bosses) do
                    if lootKey(entry.name)==name then boss=entry;break end
                end
                if boss then break end
            end
        end
        if not boss or not boss.loot or #boss.loot==0 then return end
        local finder=ProjectEbonhold.RaidFinder
        local release=finder and finder.GetRelease and finder.GetRelease()
        local level=clamp(b.torment or 0,0,10)
        local seen,items={},{}
        for _,row in ipairs(boss.loot) do
            local id,drop=row[1],row[2]
            if type(drop)=="table" then drop=drop[level+1] end
            local item=journal.items[id]
            if item and drop and not seen[id] and patchAllows(row[3],release) then
                seen[id]=true
                items[#items+1]={name=item[1],quality=item[2],itemID=id,
                    chance=type(drop)=="number" and drop.."%" or tostring(drop)}
            end
        end
        return items
    end
    local function createDrops()
        local t=CreateFrame("Frame",nil,UIParent)
        t:Hide();t:SetFrameStrata("TOOLTIP");t:SetClampedToScreen(true);t:EnableMouse(false)
        fill(t,.021,.036,.056,.99);rect(t,0,0,392,27,.055,.103,.154)
        rect(t,0,26,392,1,.29,.80,.89)
        t.title=text(t,9,4,311,"LEFT","GameFontNormal")
        text(t,320,4,62,"RIGHT"):SetText(muted.."Chance")
        t.footer=text(t,0,0,374,"LEFT")
        t.footer:ClearAllPoints();t.footer:SetPoint("BOTTOMLEFT",9,4)
        t.rows={}
        for i=1,perPage do
            local y=30+(i-1)*23
            local stripe=i%2==0 and rect(t,0,y,392,23,.042,.071,.104)
            local icon=rect(t,9,y+2,19,19,1,1,1);icon:SetDrawLayer("ARTWORK")
            local label=text(t,35,y+2,288)
            UI.fonts[label]=nil
            t.rows[i]={stripe=stripe,icon=icon,label=label,chance=text(t,324,y+2,58,"RIGHT")}
        end
        return t
    end
    local function drawDrops(t)
        local n=#t.items
        local first=(t.page-1)*perPage
        t:SetSize(392,56+math.min(perPage,n-first)*23)
        for i,row in ipairs(t.rows) do
            local item=t.items[first+i]
            if row.stripe then show(row.stripe,item) end
            show(row.icon,item);show(row.label,item);show(row.chance,item)
            if item then
                if item.itemID and not item.texture and GetItemIcon then
                    local ok,icon=pcall(GetItemIcon,item.itemID)
                    if ok then item.texture=icon end
                end
                row.icon:SetTexture(item.texture or "Interface\\Icons\\"..(item.icon or "INV_Misc_Bag_08"))
                row.label:SetFont(fontRoot.."consola.ttf",clamp(math.floor(470/#item.name),10,13),"")
                row.label:SetText((quality[item.quality] or muted)..item.name)
                row.chance:SetText(gold..item.chance)
            end
        end
        local note=n==0 and "No drops listed for this encounter" or
            n.." possible drops"..(t.pages>1 and "    Scroll   "..t.page.."/"..t.pages or "")
        t.footer:SetText(muted..note.."    "..t.source)
    end
    local function hideDrops(b)
        if drops and drops.owner==b then
            drops:Hide();drops.owner=nil;drops.items=nil
        end
        b.wash:Hide()
    end
    local function bossHover(b)
        if not UI.tips("dungeons") then return end
        if not b.boss then return end
        drops=drops or createDrops()
        local t=drops
        if t.owner then hideDrops(t.owner) end
        panel.dropPreview=t;t.owner=b;t.page=1
        t.shift=not not UI.lootShift()
        local ok,items
        if not t.shift then ok,items=pcall(journalDrops,b) end
        if ok and items then
            t.items=items;t.source="Journal  "..((b.torment or 0)>0 and "T"..b.torment or "Normal")
        else
            t.items={};t.source="Ebonhold DB"
            local k=lootKey(b.boss)
            local dbLoot=EchoLedgerBossDrops or {}
            local packed=dbLoot[k] or dbLoot[k..":"..lootKey(b.instance)] or ""
            for q,icon,name,chance in packed:gmatch("(%d)~([^~]+)~([^~]+)~([^;]+)") do
                t.items[#t.items+1]={quality=tonumber(q),icon=icon,name=name,chance=chance.."%"}
            end
        end
        t.pages=math.max(1,math.ceil(#t.items/perPage))
        t.title:SetText(shared.mint..b.boss);drawDrops(t)
        t:ClearAllPoints()
        local left=b.GetLeft and b:GetLeft()
        if left and left*b:GetEffectiveScale()/UIParent:GetEffectiveScale()<405 then
            t:SetPoint("TOPLEFT",b,"TOPRIGHT",10,5)
        else t:SetPoint("TOPRIGHT",b,"TOPLEFT",-10,5) end
        b.wash:Show();t:Show()
    end
    function UI.dropModifier()
        if drops and drops.owner and drops.shift~=(not not UI.lootShift()) then
            bossHover(drops.owner)
        end
    end
    local function bossHit(f,y)
        local b=CreateFrame("Frame",nil,f)
        b:SetPoint("TOPLEFT",4,-y);b:SetHeight(19)
        b:EnableMouse(true);b:EnableMouseWheel(true)
        b.wash=fill(b,.29,.76,.98,.14);b.wash:Hide()
        b:SetScript("OnEnter",bossHover)
        b:SetScript("OnLeave",hideDrops);b:SetScript("OnHide",hideDrops)
        b:SetScript("OnMouseWheel",function(self,d)
            if drops and drops.owner==self and drops.pages>1 then
                local p=clamp(drops.page+(d<0 and 1 or -1),1,drops.pages)
                if p~=drops.page then drops.page=p;drawDrops(drops) end
            end
        end)
        return b
    end
    local function useQuestSlot(q,active)
        if not q or not q.cfg or (not not q.runSlot)==active then return end
        q.runSlot=active
        if active then q:Hide()
        elseif not q.cfg.hidden then
            q.due=0
            drawWidget("quests",q,GetTime())
        end
    end
    function UI.drawRun()
        local c=shared.db.hud.dungeons.tracker
        local demo=UI.saved and UI.runPreview and not data
        local v=data or demo and sample
        local q=UI.widgets.quests
        if not c.enabled or not v or not (shared.db.hud.replace or UI.betaHidden or demo) then
            if drops and drops.owner then hideDrops(drops.owner) end
            if panel then panel:Hide() end
            useQuestSlot(q,false)
            UI.syncInstanceTracker();return
        end
        panel=panel or build()
        local f=panel
        f.cfg=c
        local linked=c.questSlot and q and q.cfg and not q.cfg.hidden and not q.cfg.ghost or false
        f.linked=linked
        local width=linked and math.max(210,q.cfg.width) or 260
        f.header:SetWidth(width);f.track:SetWidth(width);f.title:SetWidth(width-81)
        f.loot:SetWidth(width-14)
        local n,done=#v.bosses,0
        local rows=not c.collapsed
        for i,b in ipairs(v.bosses) do
            if b.dead then done=done+1 end
            if rows then
                local row=f.rows[i]
                if not row then
                    local y=30+(i-1)*19
                    row={name=text(f,8,y,195),state=text(f,205,y,48,"RIGHT"),hit=bossHit(f,y)}
                    row.state:ClearAllPoints();row.state:SetPoint("TOPRIGHT",-7,-y)
                    f.rows[i]=row
                end
                local hit=row.hit
                if hit.boss~=b.name or hit.instance~=v.name or hit.raid~=v.raid or hit.torment~=v.torment then
                    hit.boss=b.name;hit.instance=v.name;hit.raid=v.raid;hit.torment=v.torment
                    if drops and drops.owner==hit then bossHover(hit) end
                end
                hit:SetWidth(width-62)
                row.name:SetWidth(width-65)
                row.name:SetText((b.dead and muted or "|cffe6f4ff")..b.name)
                row.state:SetText(b.looted and muted.."Looted" or b.dead and shared.mint.."Down" or gold.."Alive")
            end
        end
        for i,row in ipairs(f.rows) do
            local visible=rows and i<=n
            if not visible then hideDrops(row.hit) end
            show(row.name,visible);show(row.state,visible);show(row.hit,visible)
        end
        f.title:SetText(shared.mint..(v.name~="" and v.name or "Bosses"))
        f.count:SetText((done==n and shared.mint or gold)..done.."/"..n)
        f.progress:SetWidth(math.max(1,width*done/n));show(f.progress,done>0)
        caption(f.mini,rows and "-" or "+","Toggle boss list",linked and "Follows Quests. Right-click the header for settings." or "Drag the header to move. Right-click for settings.")
        local rewards=c.rewards
        local cache=rewards and (v.cacheItem or 0)>0
        local currencies=rewards and not v.alreadyPaid
        local y=rows and 34+19*n or 27
        f.exitReady=not demo and UI.canExitDungeon()
        show(f.leaveDungeon,f.exitReady)
        if f.exitReady then
            f.leaveDungeon:ClearAllPoints();f.leaveDungeon:SetPoint("TOPLEFT",6,-y-2)
            f.leaveDungeon:SetWidth(width-12);f.leaveDungeon.label:SetWidth(width-12)
            y=y+26
        end
        f:SetSize(width,y+(rewards and 28 or 0)+(cache and 25 or 0))
        show(f.loot,rewards and (v.alreadyPaid or width>=268))
        if not currencies then f.shards:Hide();f.orbs:Hide() end
        if rewards then
            f.loot:SetText(v.alreadyPaid and muted.."Rewards claimed" or gold.."Rewards")
            if currencies then
                local x=width>=268 and 72 or 8
                local w=(width-x-6)/2
                local function currency(b,i,left,tint,short,amount)
                    local label=(w>=98 and amount<1000 and short.." " or "")..number(amount)
                    cell(b,left,3,w,art[i],tint..label,tint..names[i],(demo and "Preview" or "Dungeon reward").."   x"..amount)
                end
                currency(f.shards,1,x,"|cff81d8ff","Shards",v.soulShards or 0)
                currency(f.orbs,2,x+w,"|cffd1a2ff","Orbs",v.orbs or 0)
            end
        end
        if cache then
            f.cache.itemID=v.cacheItem;f.cache.ilvl=v.cacheItemLevel or 0;f.cache.retries=6
            cacheReward(f)
        else f.cache.retries=0;f.cache:Hide() end
        if linked then
            f:SetScale(q:GetScale()*c.scale)
            f:ClearAllPoints();f:SetPoint("TOPRIGHT",q,"TOPRIGHT",0,0)
        elseif not f.dragging then place(f) end
        useQuestSlot(q,linked)
        UI.previewTag(f,demo);f:Show()
        UI.syncInstanceTracker()
    end
    local function receive(v)
        if v and not v.hidden and IsInInstance and IsInInstance()==false then return end
        request=nil
        data=nil;UI.bossNames=nil
        if v and not v.hidden and v.bosses and #v.bosses>0 then
            data=v;UI.bossNames={}
            for _,b in ipairs(v.bosses) do
                local name=b.name:match("^%s*(.-)%s*$")
                if name~="" then UI.bossNames[name]=true end
            end
        end
        UI.drawRun()
    end
    function UI.watchRun(reset)
        if reset then receive(nil);request={due=0,tries=0} end
        local d=EbonAPI and EbonAPI.Decoders
        if not subscribed and d and d.subscribe then
            local ok,result=pcall(d.subscribe,1293,receive)
            subscribed=ok and result
            if subscribed and not data then request={due=0,tries=0} end
        end
    end
    function UI.runTick()
        if not subscribed and EbonAPI and EbonAPI.Decoders then UI.watchRun() end
        if request and subscribed and GetTime()>=request.due then
            local action=EbonAPI and EbonAPI.Actions and EbonAPI.Actions.RequestInstanceTracker
            if not IsInInstance or not IsInInstance() then
                request=nil
            elseif action then
                -- Schedule first because the decoder can respond synchronously.
                request.tries=request.tries+1
                request.due=GetTime()+5*request.tries
                if request.tries>=3 then request=nil end
                pcall(action)
            end
        end
        if data and panel and panel:IsShown() and (panel.cache.retries or 0)>0 then
            panel.cache.retries=panel.cache.retries-1;cacheReward(panel)
        end
        if locked() then return end
        UI.finderEye()
        if data and panel and panel:IsShown() and panel.exitReady~=UI.canExitDungeon() then UI.drawRun() end
        UI.syncInstanceTracker()
    end
end
function UI.releaseMap()
    UI.finderEye(true)
    local s=UI.mapState
    if not s then return end
    local m=s.frame
    m:ClearAllPoints();m:SetParent(s.parent);m:SetScale(s.scale);m:SetSize(s.w,s.h)
    m:SetFrameStrata(s.strata);m:SetFrameLevel(s.level)
    for _,p in ipairs(s.points) do m:SetPoint(unpack(p)) end
    if s.mask and m.SetMaskTexture then m:SetMaskTexture(s.mask) end
    UI.mapState=nil
end
function UI.mountMap(f)
    local m,c=Minimap,f.cfg
    if not m or not m.GetNumPoints or not m.GetParent or not m:GetParent() then return end
    if not UI.mapState then
        local mod=DragonUI and DragonUI.MinimapModule
        local s={frame=m,parent=parked[m] or m:GetParent(),points={},scale=m:GetScale(),w=m:GetWidth(),h=m:GetHeight(),
            strata=m:GetFrameStrata(),level=m:GetFrameLevel(),mask=m.GetMaskTexture and m:GetMaskTexture()
                or mod and mod.activeMask or "Textures\\MinimapMask"}
        for i=1,m:GetNumPoints() do s.points[i]={m:GetPoint(i)} end
        UI.mapState=s
    end
    if c.hideIcons and m.GetChildren then
        local icons=UI.mapState.icons or {}
        local ok,children=pcall(function() return {m:GetChildren()} end)
        for _,child in ipairs(ok and children or {}) do
            local name=child.GetName and child:GetName()
            if name and name:match("^LibDBIcon10_") and child.SetParent and child.GetParent then icons[child]=name end
        end
        UI.mapState.icons=icons
    end
    m:ClearAllPoints();m:SetParent(f);m:SetScale(1);m:SetSize(c.size,c.size)
    m:SetFrameStrata(f:GetFrameStrata());m:SetFrameLevel(f:GetFrameLevel()+1)
    m:SetPoint("TOPLEFT",f,"TOPLEFT",3,-f.inset)
    UI.finderEye()
    if m.SetMaskTexture then m:SetMaskTexture(c.shape==1 and "Interface\\Buttons\\WHITE8X8" or "Textures\\MinimapMask") end
end
do
local function tile(parent,w,label,fn)
    local b=button(parent,0,0,w,fn)
    b:ClearAllPoints();b:SetHeight(20)
    b.bg=fill(b,.045,.086,.13,.98)
    b.keepColor=true;caption(b,label)
    b.label:ClearAllPoints();b.label:SetPoint("CENTER")
    return b
end
local function clickNative(b)
    if b and b.Click then b:Click("LeftButton") else say("This map control is unavailable.") end
end
function UI.buildMapButtons(f)
    local panel=CreateFrame("Frame",nil,f)
    f.mapMenu=panel;panel:SetSize(98,70);panel:EnableMouse(true)
    panel:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-4,24)
    panel:SetFrameLevel(f:GetFrameLevel()+6);fill(panel,.012,.026,.043,.99);panel:Hide()
    local function selectAction(fn)
        return function() panel:Hide();fn() end
    end
    panel.world=tile(panel,90,"World map",selectAction(function()
        if ToggleWorldMap then ToggleWorldMap() else clickNative(MiniMapWorldMapButton) end
    end))
    panel.world:SetPoint("TOPLEFT",4,-3)
    panel.track=tile(panel,90,"Tracking",selectAction(function()
        if ToggleDropDownMenu and MiniMapTrackingDropDown then
            ToggleDropDownMenu(1,nil,MiniMapTrackingDropDown,f.mapTools,-90,26)
        else clickNative(MiniMapTrackingButton) end
    end))
    panel.track:SetPoint("TOPLEFT",4,-25)
    for i,delta in ipairs({-1,1}) do
        local b=tile(panel,44,i==1 and "-" or "+",function()
            if Minimap and Minimap.SetZoom and Minimap.GetZoom and Minimap.GetZoomLevels then
                Minimap:SetZoom(clamp(Minimap:GetZoom()+delta,0,Minimap:GetZoomLevels()-1))
            else clickNative(delta==1 and MinimapZoomIn or MinimapZoomOut) end
        end)
        b:SetPoint("TOPLEFT",4+(i-1)*46,-47)
    end
    f.mapTools=tile(f,24,"...",function() show(panel,not panel:IsShown()) end)
    f.mapTools:SetPoint("BOTTOMRIGHT",-3,1)
    f.day=tile(f,24,"",selectAction(function()
        if ToggleCalendar then ToggleCalendar() else clickNative(GameTimeFrame) end
    end))
    f.day:SetPoint("BOTTOMLEFT",3,1)
    f.day.rule=rect(f.day,2,0,20,2,.4,.8,1);f.day.rule:SetDrawLayer("ARTWORK")
    local mail=CreateFrame("Frame",nil,f)
    f.mail=mail;mail:SetSize(20,20);mail:EnableMouse(true);mail:Hide()
    -- Draw a small folded envelope without loading the round mailbox artwork.
    rect(mail,2,5,16,11,1,.76,.26)
    for i=0,3 do
        for _,x in ipairs({2+2*i,16-2*i}) do
            local fold=rect(mail,x,6+i,2,2,.20,.12,.04)
            fold:SetDrawLayer("ARTWORK")
        end
    end
    mail:SetScript("OnEnter",function(self)
        if not UI.tips("map") then return end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText("New mail")
        if GetLatestThreeSenders and not UI.sample then
            for _,sender in ipairs({GetLatestThreeSenders()}) do
                if sender and sender~="" then GameTooltip:AddLine(sender,.72,.86,1) end
            end
        end
        GameTooltip:Show()
    end)
    mail:SetScript("OnLeave",UI.clearHelp)
    mail:SetScript("OnHide",UI.clearHelp)
    f:SetScript("OnHide",function() panel:Hide();UI.clearHelp(mail) end)
end
function UI.layoutMapButtons(f,c,width)
    local tools=c.cleanButtons and c.tools
    local day=c.cleanButtons and c.calendar
    local mail=c.cleanButtons and c.mail
    f.mapMenu:Hide();f.mail:Hide();f.mapCheck=nil
    local tone=palette[c.accent]
    f.day.rule:SetTexture(tone[3],tone[4],tone[5],.95)
    show(f.day,day);show(f.mapTools,tools)
    f.mail:ClearAllPoints();f.mail:SetPoint("BOTTOMLEFT",day and 28 or 3,1)
    local left,right=3+(day and 25 or 0)+(mail and 20 or 0),tools and 28 or 3
    local room=width-left-right
    local stack=c.coords and (day or tools or mail) and room<82
    f.detail:ClearAllPoints()
    f.detail:SetPoint("BOTTOMLEFT",stack and 3 or left,stack and 23 or 2)
    f.detail:SetWidth(stack and width-6 or room)
    panelFont(f.detail,c,math.min(c.fontSize,math.floor((stack and width-6 or room)/8)),false)
    if stack then return 44 end
    return (c.coords or day or tools or mail) and 22 or 3
end
function UI.mapStatus(f,c,now)
    if not c.cleanButtons or (f.mapCheck and now<f.mapCheck) then return end
    f.mapCheck=now+2
    if c.calendar then
        local day=CalendarGetDate and select(3,CalendarGetDate())
        local invites=CalendarGetNumPendingInvites and CalendarGetNumPendingInvites()
        caption(f.day,((invites or 0)>0 and gold or palette[c.accent][2])..tostring(day or "Cal"))
    end
    if c.mail then
        local pending=HasNewMail and HasNewMail()
        if not HasNewMail and MiniMapMailFrame then pending=MiniMapMailFrame:IsShown() end
        show(f.mail,UI.sample or c.ghost or pending)
    end
end
end
function UI.worldBuild(key)
    local f=base(key)
    f:SetFrameStrata("MEDIUM")
    f.band=rect(f,0,0,200,23,.06,.12,.17,.98)
    f.title=text(f,7,2,170,"LEFT","GameFontNormal")
    f.detail=text(f,0,0,180,"CENTER")
    f.detail:ClearAllPoints();f.detail:SetPoint("BOTTOM",0,2)
    if key=="map" then
        UI.buildMapButtons(f)
        f.time=text(f,0,0,48,"RIGHT");f.time:ClearAllPoints();f.time:SetPoint("TOPRIGHT",-6,-2)
        f.cover=CreateFrame("Frame",nil,f);f.cover:SetAllPoints(f);f.cover:EnableMouse(true)
        f.cover:SetFrameLevel(f:GetFrameLevel()+8);f.cover:RegisterForDrag("LeftButton")
        UI.bindSelect(f.cover,key)
        f.cover:SetScript("OnDragStart",function() UI.startMove(f) end)
        f.cover:SetScript("OnDragStop",function() UI.finishMove(f) end)
        f.cover:EnableMouseWheel(true)
        f.cover:SetScript("OnMouseWheel",function(_,d)
            if locked() then return end
            UI.remember();f.cfg.size=clamp(f.cfg.size+8*d,100,360)
            UI.worldLayout(f);UI.surface(f,"map");UI.layoutRun();UI.sync()
        end)
    else
        f.funds={}
        for i,art in ipairs({"inv_soulash","inv_10_jewelcrafting3_soulcage_frost"}) do
            local cell=CreateFrame("Frame",nil,f)
            f.funds[i]=cell;cell:EnableMouse(false)
            cell.bg=fill(cell,.048,.083,.12,.92)
            cell.icon=rect(cell,0,0,24,24,1,1,1)
            cell.icon:SetDrawLayer("ARTWORK");cell.icon:SetTexture("Interface\\Icons\\"..art)
            if cell.icon.SetTexCoord then cell.icon:SetTexCoord(.07,.93,.07,.93) end
            cell.caption=text(cell,0,0,80)
            cell.value=text(cell,0,0,80,"LEFT","GameFontNormal")
        end
        f.bonusText=text(f,0,0,100,"RIGHT")
        f.coins=text(f,0,0,200,"CENTER","GameFontNormal")
        f:SetScript("OnEnter",function()
            if UI.saved or UI.unlocked then return end
            if not UI.tips("run") then return end
            GameTooltip:SetOwner(f,"ANCHOR_TOP")
            GameTooltip:SetText(f.title:GetText() or "Torment")
            if f.cfg.ash then GameTooltip:AddLine("Soul Ash   "..(f.funds[1].full or "—")) end
            if f.cfg.shards then GameTooltip:AddLine("Soul Shards   "..(f.funds[2].full or "—")) end
            if f.cfg.coins and f.coins.full then GameTooltip:AddLine("Money   "..f.coins.full) end
            if f.cfg.rez then GameTooltip:AddLine(f.count:GetText() or "") end
            if f.cfg.bonus then
                GameTooltip:AddLine(f.detail:GetText() or "")
                if (f.bonusText:GetText() or "")~="" then GameTooltip:AddLine(f.bonusText:GetText()) end
            end
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave",function() if GameTooltip:IsOwned(f) then GameTooltip:Hide() end end)
        f.accent=rect(f,0,0,3,23,.4,.9,.8);f.accent:SetDrawLayer("BORDER")
        f.count=text(f,0,0,66,"RIGHT");f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-7,-2)
        f.track=rect(f,6,50,180,5,.11,.17,.24,1)
        f.fill=rect(f,6,50,1,5,.25,.8,.67,1);f.fill:SetDrawLayer("BORDER")
        f.percent=text(f,0,0,100,"CENTER","GameFontNormal")
        local function action(label,x,fn)
            local b=button(f,x,0,68,function()
                if not (UI.saved or UI.unlocked or locked()) then fn() end
            end)
            b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",x,4)
            fill(b,.055,.098,.15,.96);caption(b,"|cffbad8ed"..label,label)
            return b
        end
        f.tier=action("Torment",5,function()
            if ProjectEbonhold and ProjectEbonhold.ToggleHardmodeFrame then ProjectEbonhold.ToggleHardmodeFrame()
            elseif ProjectEbonholdPlayerRunFrame and ProjectEbonholdPlayerRunFrame.hardmodeButton then ProjectEbonholdPlayerRunFrame.hardmodeButton:Click() end
        end)
        f.echoes=action("Echoes",79,function()
            local p=ProjectEbonhold and ProjectEbonhold.PlayerRunUI
            if p and p.ToggleEmpowerment then p.ToggleEmpowerment() end
        end)
        f.eye=action("Reaper",153,function()
            local r=ProjectEbonhold and ProjectEbonhold.Reaper
            if r and r.AskSummon then r.AskSummon() end
        end)
    end
end
function UI.layoutRun(deferDraw)
    local f,map=UI.widgets.run,UI.widgets.map
    local c=f.cfg
    local width=c.width
    if c.dock and not map.cfg.hidden and UI.mapState then
        -- Both panels are children of UIParent. Fit in screen units, keeping
        -- enough local space for the five balances even on a small map.
        local span=map:GetWidth()*map:GetScale()
        local scale=math.min(c.scale or 1,span/226)
        width=span/scale
        f:SetScale(scale)
        f:ClearAllPoints();f:SetPoint("TOP",map,"BOTTOM",0,0)
    else
        place(f)
    end
    UI.worldLayout(f,width)
    UI.surface(f,"run")
    if not deferDraw and not c.hidden then UI.drawWorld(f,GetTime()) end
end
function UI.worldLayout(f,fitWidth)
    local c=f.cfg
    local map=f.key=="map"
    local a=palette[c.accent]
    local width=map and c.size+6 or fitWidth or c.width
    local mini=UI.minimal(c)
    local bar=not mini and (not map or c.zone or c.clock)
    f.band:SetWidth(width);show(f.band,bar)
    show(f.title,not map or (bar and c.zone))
    f.title:SetWidth(width-(map and (c.clock and 60 or 14) or c.rez and 78 or 14))
    f.detail:SetWidth(width-12)
    panelFont(f.title,c,c.fontSize,true);panelFont(f.detail,c,c.fontSize,false)
    if map then
        f.inset=bar and 23 or 3
        f:SetSize(width,c.size+f.inset+UI.layoutMapButtons(f,c,width))
        show(f.time,bar and c.clock);show(f.detail,c.coords)
        show(f.cover,UI.saved or UI.unlocked)
        if not locked() then
            if c.hidden then UI.releaseMap()
            else
                local ok,err=pcall(UI.mountMap,f)
                if not ok then UI.releaseMap();report("Minimap",err) end
            end
        else UI.pending=true end
    else
        local strip=c.compact and (c.ash or c.shards or c.coins)
        local controls=c.buttons and not mini and not strip
        local top=not strip and c.gauge and c.barHeight+2 or 0
        local barHeight=strip and math.max(13,c.barHeight) or c.barHeight
        f.strip=strip
        show(f.percent,strip and c.gauge)
        if strip and c.gauge then
            f.percent:ClearAllPoints();f.percent:SetPoint("TOPLEFT",2,-24);f.percent:SetSize(width-4,barHeight)
            panelFont(f.percent,c,math.min(13,barHeight-2),true)
        end
        local head=23
        local y=strip and top+1 or top+head+4
        show(f.title,not strip);show(f.band,not mini and not strip)
        f:EnableMouse(strip or UI.saved~=nil or UI.unlocked)
        for _,t in ipairs({f.track,f.fill}) do
            t:ClearAllPoints();t:SetPoint("TOPLEFT",2,strip and -24 or -1);t:SetSize(width-4,barHeight)
        end
        show(f.track,c.gauge);f.fill:Hide()
        f.band:ClearAllPoints();f.band:SetPoint("TOPLEFT",0,-top);f.band:SetHeight(head)
        f.accent:ClearAllPoints();f.accent:SetPoint("TOPLEFT",0,-top);f.accent:SetHeight(head)
        f.title:ClearAllPoints();f.title:SetPoint("TOPLEFT",7,-top);f.title:SetHeight(head)
        f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-7,-top);f.count:SetHeight(head)
        show(f.count,c.rez and not strip);show(f.accent,not mini and not strip)
        f.accent:SetTexture(a[3],a[4],a[5],1)
        panelFont(f.count,c,math.min(14,c.fontSize),false)
        local both=c.ash and c.shards
        local coins=strip and c.coins and (c.ash or c.shards) and math.floor(width*.46) or 0
        local span=width-coins
        local first=math.floor((span-16)*(strip and .59 or .56))
        local labels=c.labels and not mini and not strip
        local tall=labels and not c.compact
        local h=tall and math.max(41,c.fontSize+30) or (c.compact and 22 or 27)
        for i,cell in ipairs(f.funds) do
            local on=(i==1 and c.ash) or (i==2 and c.shards)
            show(cell,on)
            if on then
                local w=both and (i==1 and first or span-16-first) or span-12
                cell:ClearAllPoints();cell:SetPoint("TOPLEFT",both and i==2 and first+10 or 6,-y)
                cell:SetSize(w,h)
                local icon=strip and 14 or tall and 25 or 17
                cell.icon:ClearAllPoints();cell.icon:SetPoint("LEFT",strip and 1 or 5,0);cell.icon:SetSize(icon,icon)
                show(cell.bg,not mini and not strip)
                local x=icon+(strip and 3 or 10)
                show(cell.caption,labels)
                cell.caption:ClearAllPoints();cell.caption:SetPoint("TOPLEFT",x,tall and -2 or 0);cell.caption:SetHeight(tall and 15 or h)
                cell.caption:SetWidth(w-x-3)
                cell.caption:SetText((i==1 and a[2] or "|cff8bcaff")..(tall and (i==1 and "SOUL ASH" or "SHARDS") or (i==1 and "Ash" or "Sh")))
                panelFont(cell.caption,c,math.min(13,math.max(10,c.fontSize-2)),false)
                if labels and not tall then x=x+(i==1 and 25 or 18) end
                cell.room=w-x-(strip and 0 or 3);cell.lastRoom=nil
                cell.value:ClearAllPoints();cell.value:SetPoint("TOPLEFT",x,tall and -17 or 0)
                cell.value:SetSize(cell.room,tall and h-17 or h)
                cell.valueSize=strip and math.min(c.fontSize,math.floor(width/17)) or math.min(tall and 20 or 16,c.fontSize+(tall and 4 or 1))
            end
        end
        if not strip and (c.ash or c.shards) then y=y+h+5 end
        show(f.coins,c.coins)
        if c.coins then
            local line=strip and h or 22
            f.coins:ClearAllPoints();f.coins:SetPoint("TOPRIGHT",-6,-y)
            f.coins:SetSize(coins>0 and coins or width-12,line)
            f.coins.lastCash=nil

            if not strip then y=y+line end
        end
        f.detail:ClearAllPoints();f.detail:SetPoint("TOPLEFT",6,-y)
        f.detail:SetJustifyH("LEFT")
        f.bonusText:ClearAllPoints();f.bonusText:SetPoint("TOPRIGHT",-6,-y)
        panelFont(f.detail,c,math.min(13,c.fontSize),false)
        panelFont(f.bonusText,c,math.min(13,c.fontSize),false)
        show(f.detail,c.bonus and not strip);show(f.bonusText,c.bonus and not strip)
        if strip then y=y+h-2+(c.gauge and barHeight+2 or 0) elseif c.bonus then y=y+21 end
        local w=(width-16)/3
        for i,b in ipairs({f.tier,f.echoes,f.eye}) do
            b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",5+(i-1)*(w+3),4)
            b:SetWidth(w);b.label:SetWidth(w);show(b,controls)
            b:EnableMouse(not (UI.saved or UI.unlocked))
        end
        f:SetSize(width,y+(controls and 29 or 4))
    end
    for _,edge in ipairs(f.trim) do
        edge:SetTexture(a[3],a[4],a[5],.85);show(edge,c.border and not mini)
    end
    f.due=0
end
function UI.drawWorld(f,now)
    if f.due and now<f.due then return end
    f.due=now+.25
    local c=f.cfg
    local tint=palette[c.accent]
    if f.key=="map" then
        show(f,UI.mapState or UI.saved)
        UI.previewTag(f,c.ghost or not UI.mapState)
        UI.mapStatus(f,c,now)
        f.title:SetText(tint[2]..(GetMinimapZoneText and GetMinimapZoneText() or "Minimap"))
        f.time:SetText(GetGameTime and ("%02d:%02d"):format(GetGameTime()) or "")
        local x,y
        if GetPlayerMapPosition then x,y=GetPlayerMapPosition("player") end
        f.detail:SetText(x and y and (x>0 or y>0) and ("%.1f   /   %.1f"):format(x*100,y*100) or "—")
        return
    end
    local src=ProjectEbonholdPlayerRunFrame
    local mock=UI.sample or c.ghost or (UI.saved and not (src and src.hardmodeTierText))
    show(f,UI.runReady or mock)
    UI.previewTag(f,mock)
    if not mock and (not src or not UI.runReady) then return end
    local function read(t) return t and t.GetText and t:GetText() or "" end
    local function balance(cell,v)
        if cell.last==v and cell.lastRoom==cell.room and cell.lastSize==cell.valueSize and cell.lastCompact==c.compact then return end
        cell.last,cell.lastRoom,cell.lastSize,cell.lastCompact=v,cell.room,cell.valueSize,c.compact
        local size=cell.valueSize
        local label,full="—","—"
        local amount=tonumber(v) or tonumber((tostring(v):gsub("[, ]","")))
        if amount then
            local room=math.floor(cell.room/(.57*size))
            if amount>=1000000 then room=math.max(room,math.floor(cell.room/(.62*9))) end
            label,full=UI.amount(amount,room)
        end
        cell.full=full
        size=math.max(9,math.min(size,math.floor(cell.room/(.62*#label))))
        panelFont(cell.value,c,size,true)
        cell.value:SetText(label)
    end
    local data=src and src.currentData or {}
    local ash=mock and 12822 or src.currentSoulPoints or data.soulPoints
    local shards=mock and 16 or src.currentSoulShards or data.soulShards
    if c.ash then balance(f.funds[1],ash) end
    if c.shards then balance(f.funds[2],shards) end
    if c.coins then
        local cash=mock and 864709 or (GetMoney and GetMoney() or 0)
        if f.coins.lastCash~=cash then
            f.coins.lastCash=cash
            local label,length,full=UI.cash(cash,math.floor(f.coins:GetWidth()/(9*.64)))
            f.coins.full=full
            local size=math.floor(f.coins:GetWidth()/(length*.64))
            panelFont(f.coins,c,math.max(9,math.min(size,c.fontSize,15)),true)
            f.coins:SetText(label)
        end
    end
    local tier=mock and "Torment IV" or read(src.hardmodeTierText)
    f.title:SetText(tier~="" and tier or "Torment")
    f.count:SetText(muted.."Rez |r"..(mock and "0" or read(src.freeRezText)))
    local pct=mock and .64 or clamp(tonumber(src.gaugeTarget) or 0,0,1)
    if f.strip and c.gauge then
        local value=not mock and src.gaugeTarget==nil and "—" or ("%d%%"):format(math.floor(pct*100+.5))
        if f.percent.last~=value then f.percent:SetText(value);f.percent.last=value end
    end
    show(f.fill,c.gauge and pct>0)
    if c.gauge and pct>0 then
        f.fill:SetWidth(math.max(1,(f:GetWidth()-4)*pct));paint(f.fill,tint[3],tint[4],tint[5],.95)
    end
    local status=mock and "+12%" or read(src.bracketSuggestedText):gsub("|T.-|t%s*","")
    local extra=mock and "+25%" or read(src.multiplierText)
    local catchup=mock and "" or read(src.catchupText)
    local function useful(s)
        local raw=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
        return raw~="" and raw~="+0%" and raw~="0%"
    end
    local bonus=useful(extra) and muted.."Ash |r"..extra or ""
    if useful(catchup) then bonus=bonus..muted.."  Catch-up |r"..catchup end
    local chars=#bonus:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    local right=math.min(f:GetWidth()-80,math.ceil(chars*math.min(13,c.fontSize)*.58)+3)
    panelFont(f.bonusText,c,math.max(9,math.min(13,c.fontSize,math.floor(right/(.58*math.max(1,chars))))),false)
    f.bonusText:SetWidth(right);f.bonusText:SetText(bonus)
    f.detail:SetWidth(f:GetWidth()-right-14)
    if status=="" or status:match("^%+[%d%.]+%%$") then
        local gain=useful(status) and ("  "..tint[2]..status.."|r") or ""
        status=muted.."Gauge |r"..math.floor(pct*100+.5).."%"..gain
    end
    f.detail:SetText(status)
end

end)
