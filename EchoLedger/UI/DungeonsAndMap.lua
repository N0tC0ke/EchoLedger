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
            if key=="RightButton" then UI.openPage("Dungeons") end
        end)
        UI.chromeFill(f,"panel");f.header=rect(f,0,0,260,24,.065,.105,.15)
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
        tip:EnableMouse(false);UI.chromeFill(tip,"panel");rect(tip,0,0,224,2,.34,.81,.93)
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
        UI.chromeFill(t,"panel");UI.chromeBand(t,0,"header")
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
        t.footer:SetText((t.owner and t.owner.tracker and data and gold.."Click for map  " or "")..muted..note.."    "..t.source)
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
        if panel then panel.dropPreview=t end
        t.owner=b;t.page=1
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
    local function key(s) return (lootKey(s or ""):gsub("^the","")) end
    function UI.mapRun() return data end
    function UI.mapBossRow(f,y) return bossHit(f,y) end
    -- These client maps are absent from some realm journals. Prefer live data.
    local function room(name,level,x,y)
        return {name=name,pin={level,x/300,y/200,estimated=true}}
    end
    local fallback={
        VaultofArchavon={map=624,raid=true,name="Vault of Archavon",bosses={
            room("Archavon the Stone Watcher",1,147,34),room("Emalon the Storm Watcher",1,187,110),
            room("Koralon the Flame Watcher",1,108,110),room("Toravon the Ice Watcher",1,187,73)}},
        TheArgentColiseum={map=649,raid=true,name="Trial of the Crusader",bosses={
            room("Northrend Beasts",1,137,104),room("Lord Jaraxxus",1,153,88),
            room("Faction Champions",1,169,104),room("Twin Val'kyr",1,153,120),
            room("Anub'arak",2,159,71)}},
    }
    -- Keep encounter IDs from the lockout roster without modifying either provider.
    local rosterCache={}
    local function combined(source)
        local roster=ProjectEbonhold and ProjectEbonhold.RaidLockoutData
        if not source or not source.map or type(roster)~="table" then return source end
        local cached=rosterCache[source.map]
        if cached and cached.source==source and cached.roster==roster and cached.count==#roster then
            return cached.view
        end
        for _,raid in ipairs(roster) do
            if raid.map==source.map and type(raid.bosses)=="table" then
                local entries,seen,byName={},{},{}
                for _,b in ipairs(raid.bosses) do
                    if b.id and b.name then byName[key(b.name)]=b.id end
                end
                byName.twinvalkyr=byName.valkyrtwins or byName.twinvalkyr
                for _,b in ipairs(source.bosses or {}) do
                    local id=b.enc or byName[key(b.name)]
                    if id then seen[id]=true end
                    entries[#entries+1]=id and not b.enc and {name=b.name,enc=id,pin=b.pin} or b
                end
                for _,b in ipairs(raid.bosses) do
                    if b.id and b.name and not seen[b.id] then
                        entries[#entries+1]={name=b.name,enc=b.id}
                    end
                end
                local view={name=source.name,raid=true,bosses=entries}
                rosterCache[source.map]={source=source,roster=roster,count=#roster,view=view}
                return view
            end
        end
        return source
    end
    function UI.mapEncounter(v)
        if not v then return end
        local j=ProjectEbonhold and ProjectEbonhold.JournalData
        for _,d in ipairs(j and j[v[7] and "raids" or "dungeons"] or {}) do
            if d.file==v[5] or (not d.file and (key(d.name)==key(v[4]) or key(d.name)==key(v[5]))) then return v[7] and combined(d) or d end
        end
        if v[7] then return combined(fallback[v[5]]) end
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
            local down=b.dead or b.looted or (not demo and UI.bossDown(b.name))
            if down then done=done+1 end
            if rows then
                local row=f.rows[i]
                if not row then
                    local y=30+(i-1)*19
                    row={name=text(f,8,y,195),state=text(f,205,y,48,"RIGHT"),hit=bossHit(f,y)}
                    row.state:ClearAllPoints();row.state:SetPoint("TOPRIGHT",-7,-y)
                    row.hit.tracker=true
                    row.hit:SetScript("OnMouseUp",function(self,mouse)
                        if mouse=="LeftButton" and data then
                            hideDrops(self);UI.focusRunBoss(self.boss)
                        end
                    end)
                    f.rows[i]=row
                end
                local hit=row.hit
                if hit.boss~=b.name or hit.instance~=v.name or hit.raid~=v.raid or hit.torment~=v.torment then
                    hit.boss=b.name;hit.instance=v.name;hit.raid=v.raid;hit.torment=v.torment
                    if drops and drops.owner==hit then bossHover(hit) end
                end
                hit:SetWidth(width-62)
                row.name:SetWidth(width-65)
                row.name:SetText((down and muted or "|cffe6f4ff")..b.name)
                if down then
                    if not row.strike then
                        row.strike=rect(hit,4,9,1,1,.65,.76,.82,.95)
                        row.strike:SetDrawLayer("OVERLAY")
                    end
                    local w=row.name.GetStringWidth and row.name:GetStringWidth() or #b.name*7
                    row.strike:SetWidth(math.max(1,math.min(width-65,w)))
                end
                if row.strike then show(row.strike,down) end
                row.state:SetText(b.looted and muted.."Looted" or down and shared.mint.."Down" or gold.."Alive")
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
        UI.bossSnapshot(data)
        UI.drawRun()
        if UI.refreshEncounter then UI.refreshEncounter() end
    end
    function UI.watchRun(reset)
        if reset then UI.bossSnapshot(nil,true);receive(nil);request={due=0,tries=0} end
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
    UI.miniBossRefresh(true)
    local s=UI.mapState
    if not s then return end
    local m=s.frame
    m:ClearAllPoints();m:SetParent(s.parent);m:SetScale(s.scale);m:SetSize(s.w,s.h)
    m:SetFrameStrata(s.strata);m:SetFrameLevel(s.level)
    for _,p in ipairs(s.points) do m:SetPoint(unpack(p)) end
    if s.mask and m.SetMaskTexture then m:SetMaskTexture(s.mask) end
    if UI.widgets.map.hdMap then UI.widgets.map.hdMap:Hide() end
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
    UI.attachBossGuide(f)
    UI.mountHD(f)
    if m.SetMaskTexture then m:SetMaskTexture(c.shape==1 and "Interface\\Buttons\\WHITE8X8" or "Textures\\MinimapMask") end
end
-- A non-secure map canvas. Never reparent the world map, switch the client's
-- selected area during combat, or poll terrain and exploration every tick.
do
local map,keyButton
local function opts() return shared.db.hud.map end
local function destination()
    local data=UI.field
    if not data then return end
    if data.source then
        local s=data.source
        return s.zone,s.zx,s.zy
    end
    local p=data.point
    if p and p.file then return p.file,p.x,p.y end
    if p and data.target then
        local file=GetCurrentMapAreaID and GetCurrentMapAreaID()==p.area and GetMapInfo and GetMapInfo()
        if not file and data.read then
            local areas=data.read("Ebonhold","Service","CallboardMapAreas")
            file=areas and areas[p.area] and areas[p.area].name
        end
        return file,p.x,p.y
    end
end
local function fileSize(n)
    local f=16
    while f<n do f=f*2 end
    return f
end
-- BEGIN terrain index
local terrain={
[0]={
[20]={35,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[21]={35,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[22]={25,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6edbfc6fbfd39d5994181007657fc436b4"},
[23]={25,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e7fea571db7cf62877d2718d8916dfe717196338b656ce356ef31b4d4a8f525c00ee33876f616d6cf75e407fe2a23027edc8a3b03368d1b6bf85489d0057652c4a3823660ece1557e0c9ac312aded844d091d274852e64854d971718924d7af1b5ebae35dbe84de435c4909bc611adb6edbfc6fbfd39d5994181007657fc436b4"},
[24]={25,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e64a1cb553e55c86b585ad53274ee34661a566458474a6b58fdc595d811d32c7d61bc9044dcf2dd445cd15eda60d9e86f274f1946f5d86c31f1046ae681cfaf5a5ebae35dbe84de435c4909bc611adb6e303098cea1784618f2bc28461f0c6a90e61b0e0c2fcab5dd2b769f59e033c8a481e91b7a47accb481f5c9800843191d8ca69c3976b64eae5ca18e1985d0afb3f52af51fc874508c82afa6ce4c290743a75c0d9d00c5ceb0e6cdbe7fbf432670479e829cdf28c666b723a51415bf10d7a5cdf0329e46078e15c04308c5667a39adcf6fbfb2d1d4b1691e0e6939d76faa1"},
[25]={25,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ec46036b8e1482a2c372b31346be15fe371a0c1416e769dca63cc01ced37ebf5816b1df132b916551f68b13153714b623e86d0afaeb8a0db3592ae10b80893c75b02b0aa050890f953fda37e598f5d8856c0c166ef9c6c0352a290df13d5722af00ea0f87a3d3879d8f975798a9cb9821b0188c3226c02ada5f1e205231032cad4666848e42299fcdd561a0dc87729648039f97191f3688cb5971b2e69cac28f7de891e9ac2a42eb9ad62d09e270912659e5d900159b86efbe88f566878d7513f34f0a2c879a9936d4cbca6ed17db7c636155d4d57f3079a066254b375d6fc4bdbf05025f10b93b10cf3024ad81168fd71d6705f830492431b9f89760c7485a38f199b63e76ea9687c58160cd557588c2"},
[26]={25,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e73d4ae43da99b6af38716b23465aaa1f02b9a0b7ea81c5895ba338c0f672a2d5567f02e0591677fb3cf2139423536af40d57694bbeefbada68ea505d30dc2645014bc72df5ced01290b838aad3b2ca79dd4c86a15fdebc01e0cefac712fef77e830d4162c8e3418d14807462be44bb0dc2100b332359d0de218a8dcedae2d352e03a39bd564239847c5d5dbecf136dfcf57eb870646b76d3c47d3226a4494836742e9bf9a80f33eb5b931df235f7146174a31704f32b0b449ceb7832fc1eba1702dd4ce432e93438e7ea0ca0e41ff6b4a6f2ead6795066b985b65c25b67f94286738cc6bc29644a260c2a4b2ae64d9ce7bca0cfa37e418c0f7bbc140f97b2f2927b9419988d6a534287d2536951605c1b605da27ed95c2f7edfe1afba61dab41"},
[27]={25,"5ebae35dbe84de435c4909bc611adb6ec4c47ec21414b59f78ee940a792a9354141e65a06d197a871a9b2b9ccb9230787d859be19ba56e14f06a58bf483296a57ffbe09bfc4a8d8f9724d9ebd94ed75b38fe657bcc9a556cd9f86a3f09ac8352b0d7c36336fbfcf0b1a2cdf4f7d7a0aaa10db62efda165f908a4cec8e59e67a41fcf17ec3abb6e4019bd1eab0cf32ef8b8ed0a909588980ea03c7569b31052639e10d2b5b43d27e92efcbdebdb6eded27dbe329a2f3e5c27b381cf88fa76c765b68d9fe2d9245e3d930af894f2403ab0dc15edf102b99b588b17b029567a46c7e455c8b91589193dd6a9def9271ae52cdbf758de84a53049433b0a236b760b23ccf9943523b11eaa5a90f4bfb457cb0b3d36c300861b55ad2619aa44319414d07346ed501df248c48f69323eec85e6d096a3f99280d65e630a28c7688ebf8f5a"},
[28]={25,"5ebae35dbe84de435c4909bc611adb6e9d670fdaebcdc898aec8b933a8e35ef0c58195ea0aee9ed0b9708ce68d11f27f5a3ddcefed717582063dc6d50541ded85e8704cf37dc70f67e712f49a2ee6787c0368a07c541be41e60fb993f96deec5f7250ce4c9631899c2a01f53ac20cb20fed44680e15d589ba2578db73c740269028adea323515ad5d39462b01f2c2c8c30e9e24ffa335d0009dd99a88f6f3163c861705235f13df6e6df4e5e20ce08ee4b11f16b928a5f13416eee05df540d472b6bfc2575016549ec73958d136bb73569b8047a138be432f6e527c8709de4b408fe4ea582021b905f37db3a881d661969a74a98675611c3a3dea60f1b58154b940abe127490d6d8bfdcfc4add7ec3be82db41dfb074cf002603837f0aaa5f73fb6e8de7a877033e7c4627948e14c0d896a3f99280d65e630a28c7688ebf8f5a"},
[29]={25,"5ebae35dbe84de435c4909bc611adb6e6976787ea7cc59e1e568fd4b452aa7587623f9a5922e93ffc3a48a639d3ad1672948eb87eb0e3880075dc91dd6a546235c0f87c871688d5ea6d01fb3a2d83854c33519f24ff2f93d3d1fa61aed9f0cdda23c3c734658d0e788db865eec0b0258b0de5150a6b7af42d90d5df3618cfe6d74d40034b3912cab308bd80ad7227e16bca5cd1727e0777bebec722f2c492e09779e530fe4f493097a75ba2b6b71fa16a200ed8d57ef1082bc885eee2e9cdb5c4c04d948cf1d900bc3222fbc7c8b34397f536aa286eee9f51a657d5c66f13ceded615d7676e9c2b44c0c896f8d579339552e2ed77ba1581847a801a01f5272b95e58ec9da4feb0f506e13e2cf2fe7452853253e92111105c7a5318255cbaf229dfe536965d4643e7dfd3a2fdb0e0d04896a3f99280d65e630a28c7688ebf8f5a"},
[30]={25,"5ebae35dbe84de435c4909bc611adb6e904841790074c157a2ffa06ede5bbc2c2e064b1204550f4fab5b1deae3273d8c7f34c01cbef1582ca4daf3716f92f7b9f655e4222d7b31239fe86c158830f4d3135917fdcc4af439a0a4d1291a3d92722d158ac4b0442205bd41208e8b132a314435b3df982a603cf7cca42ab9355879e7e270ae25f043cc7acf364a7ca80a355b917841dd7ef87c715fc09273484b003546130d6de5b3de48b2820a3083e6b88955279d75f2a28ab4a6bd549e7c3eb2ee05008a617169967100f731d7b4eb7e7507b5d1e893c8dab0f5622531431c9fd589672178d960a375d71737742d0c10a9a839030d3505921b18f44b533e0ba02b2a8252b6252c176ff8e8eb603d0407efff6af31f9bb11cc6aa7cf628ba2c1f05738e5cf960289aeb289a7eced85e9fa9b4be84b694ad0c5ba5e26150c92c67"},
[31]={25,"5ebae35dbe84de435c4909bc611adb6e0bc1d304853cfe42de6650578bb1c48312f3273d36393bf608fd95030cb951cab9032181c1239465aacc587f96fce46222d08a2f8174908599f17d47c5d3bcaa79ea11cefbca91915ea13675478a736d794654b8eabedeeb8e7dd2d8328a26f36d25b661ecf570278fd745eee08affa002ecc0d5566d1536b6237a3ebbeab26547c1cbc11fdb91c1d48bf4d2fbd2908fafec290b3a1dd7880eba825e3bbb467a3c4cd711e4e859461ca2c3b60df07dafe7257f09b65984e627502b05d46ad4abcd12566cb0d58a798f3ff6ba13e593de0c6a40f3c12524f72e6b648dce62c35f130efabd8d79a5e6f49acb12934e7fe24a67b6d4cbd6dc1b6df1b67a01732871a042894f7d9619e03242c9c19707cf14dfe35e77355002f7b7cf9f2a61b7ec03"},
[32]={25,"5ebae35dbe84de435c4909bc611adb6e0364283f11cedcc004b591b3a72b9f81639dcff1a151f9b96d4f8e52dd8b1b516c263ae925e80b920db45ca157d0650b3bd0cf0271c63367109c454b59fe316c2dafe89ff75aca9f6ec590456bae78e5c4a33705b368794464d170367af16ec64befa1e37a75c768fc39361a03bd09f1a82c120873e655be10b154cfedbfbd29bff296c5bbf886a8fb54d52e41effff1dda11d9627e4c9a78f02f3606e2d643f32dcabc1db56c50cd6a744764832247cca68a0a8d1c0b46a9c91ac394137a91ce57f0ee44d3213895a422b2a74d164116dd954c0b54158bbb2ad1548880875960b95b7bc30cc0bfdf32bc3e37255fc957095a76a4b26393d95c0512d6bd146db5ebae35dbe84de435c4909bc611adb6eda3aeb4adf62e8c4962f3fc50e1887c5"},
[33]={25,"5ebae35dbe84de435c4909bc611adb6e6618ed05b55f32d4d1ef0becef5da425839abd152b5e02022c0a8ebb7a443c38e973c57e3c7c9e36ac155b98a28268eb2777e2ff701fc98caa63e747c09ea2cc21fe2f1e72d84580fa7907fc2fbbff881c7cfe9946c1a70bcc742672c8a11149ed03061dc8a835884327310d8bec2523b5755f798b82bd9fb2a9b63068ef143d1454dc55320668d3d2c345d0c0ad50a531acdc040adc6a6345de1f28a25b3cbd74319880a10cfa9ae6725f38e677dcc8e1ea61dddc7018aa65a6afee5ff3c947dea1054e3ea045366960bc0bb91243559ffb1e50f6ddafd8e6458fe0ed95f8d33a74b662b68652801f189012364bad7e9a4939ef5748c33d21323889290480845ebae35dbe84de435c4909bc611adb6ed32738da25fd2b9d72fbd8d8d1b61ac9"},
[34]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e89bd4b26d6b885bfe7223730d2e8dc45d526d4bb3215436392ad0d2e2ea12ea0e0c79171d434668eb71fc80c437ebdf23986eb233acdeaefcee7a14f0a00d6ca072bd0623f5a7ab4784de2dfd86adc2549d91afdfdfeb4dc0a4fc055bac6c292abdd562f19da6a0b2f05e571aa17dd11d0acb421f923ac74374b4303e4d190ccaf3e837237cc1e11be33c7e9243ed1f04b394fc6dc08e012437d79143ce531a801c31e7a99eec7659be1d223d76b4ffc821fe6e739db6365b7435e7169b60b0855de4a3de85e09d48eba3432f773d21f0871da497a784732559ae11ef1b9401a5ebae35dbe84de435c4909bc611adb6e861ac78eb3d039e8a63c68754e3023e5cc622f8e8e0db23d0cfba61bf3a4a73f"},
[35]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ebef38a6c25a5d9312a621ed38c0ccd59258625da16a8cba4f8e3ba697ba589185ebae35dbe84de435c4909bc611adb6e0d9531e91bba7f0ec020e038866267177c1525590ae8533b6fce4b82387ee69160962329e16243b4ddb327310cc12b14efd671916d819e844c13d5df48fa08b2df09a40cdb74aa4edc61030c18bdb061a93d978661f4e9e9d32965976b60d40f7218159df00388c27b992bd0b0e9c23e38eaada0cb2f2d7097eb6c5d590cf1695ebae35dbe84de435c4909bc611adb6e1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[36]={25,"1320a927e6eb298d8e5cab8088c3f1baa4708af8c11180792b50a1a4da4b60fb67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e2b4e8d874f5edfc4e5c8a7d89a74505baf3f9c26d70b3f9c5b1e192936bddc3764185dc540cbfd76d9263c21dedea4f0fd39b12c7a0264cadd060cedfeaca5baf9f35229bdae23224c6295647007ced5d73fdc41be1711fc1aae8fd286619672617908c3b2dc19773d6267b3001ae4e983da0f15cb6f528da95156d27ddbbbe8cca85cbbcf371efe71d4e02495a82d9d5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[37]={27,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e07f45c0a80917feb5064fa528f524c2c187f9fea3cc5baeff0ae43cc60618ddc6b738859958f20f4866fd03059c98a8551b6e44674de1ac59f01cdf84878b1ccf0b7a18db2f33c969ae9a5022c3b2f1d8494e3b4181a2b176599786a085b173287ff8b884dff5e77e279dd8d2e3d21b9c17b154f64eb111a6c215269c07d17d6e21222bc43758543af1a39612ebb3a98c304cafd1536ddc4a8c3fa330674735c5ebae35dbe84de435c4909bc611adb6e1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[38]={27,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ef94f889473a268b6f51efe00862a01f916bc4922aca776dad32d3bf029027bf449cc1927d9926257047f2d275d8d1562b8a24324e31b8de3581e6c57c692801e7572bd5235ccd2956c553fb7024c83881333536636f03ec0b12b7752085a6ba4ca3fcd44e85b67bdb8358648d993d9501714866fe4d86698cff2a953c72068a12ae250759827a36ef1c1d454950d317000c0435e2a1df110c198b9e16e74bc625ebae35dbe84de435c4909bc611adb6e1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[39]={27,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ee6f26a0bf43bf02abdc53f5b796215d8bae07a2bcdd1c63c76395d6593e574879d8ef701ef89f6c90391b6a4a403a7354454aeacdbfdbd03e75aa40a67e1675ee8163c478d2c7e31a231ac75ccfa23a159757ffbd09c0abf34cced5f182b34f81804d0f265b0c836bf8bece84e97795b07a612fd8293b156932e250fc116d50c4777d787cbb0937c97e2dd08af7a87c8a77221977c9b1729a26bf69ddd51ecb4911daf8ad89632607b52cadc7190d3cbc10de24bc09e4d562106fa260bed78b51b2dcd51d99d37ef7e2e5d957d7eea7f"},
[40]={27,"67ba43d493e62a8fad5de319e6d4cb052f1130fcc30bd5ad8a697095794f80cc2c9f51dfb27636dc061e25a982811e12343499ad5f469795b6ed432dbc5ac80c3747e8adbb651f08ee73ce7dfab1d696ed320092a253ba5f83b2158212abee3801e427843df56ba1e5f6736e36d1565cc57c6ff210a8d16ac8fd0601a5433769744354105d12a5532546db9e2a591157effe2d33b8f867192504096ea314229e82a438d5fcbad53b518c1be550c64377e6a3709067922488acbdbcb5a6a4579bd2bc0491087529c9ea5a0767333e994aa265d6f9d5eeed19c71388a197e361cfd3d026502297865dc0481414708ebc5f58ccfd35c552a43c9c91ca26fa6ae737"},
[41]={27,"67ba43d493e62a8fad5de319e6d4cb05fa91a7dafaacaa77c36c69c0810780d3cc8d2ed391fa0a2e23f731c37e910e31d9da2a3ae840ed7e9d94728b49b327a51a676ef3c318178bddeabe3ac5bf790699a4a5d83b3c4f05615a8d15942d38f9e9811d8c519cd9747c96a2cb0a3bcb34a2f585e8351ccee7c678ca4e227db891ca5bfe15e554c0deffbb76e4fb839795a50f61ffb7edd309e4c7f1214b257a91c9f3d77dbeb9c5a8dc217a5eb09dba634b8e9b5d8e0041740f0334b17b6ecc0f891c5608234001d77f1f67bf7761c0ab12c1454bfd0b73fb0492abd87eac73738185d7f977fc7adfe035d9ede89a77132df6dd8d986a2326872a9a23d2807281"},
[42]={27,"67ba43d493e62a8fad5de319e6d4cb05af8ffad9809bc997f894c37aee090af7df1f6495e0546147de6098bbdd3b68a0728d542b4aa9c7399826542fe3ba154b9709581047f25a35901a662c1409130c46899cda74fcd03dd1059460c6d090d9f701dce7f9afa5b48beeb4678ee292433a110e5cbeca5754598df728e1ca41e34ffd2734c7beb2a7e348862a0bb1879fd78382b2dff52702003f2970e521382a161f700a46688de9086271869b7d606aeed528decb47d829d5299fe4ad76c5ab4eb9af4347a011bf80a4faa893229b370d4125addb2fcf5d010fa13a48823b322de8f7254aa653d627b4fdc176ebce471b2dcd51d99d37ef7e2e5d957d7eea7f"},
[43]={27,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e24cb10e461fb53f624f37b043bd146c42d0bfbec37e834d4806ce60eac470d601405cf294e4bea13dc1aa5cd275cf50e85d301debd114f480fa9e8a60f36e05c920dead8edcbb2fe9c019165065c9bf506d323e21f819b19882bd5a64d8abbcb1332427de6666e5f1a561716472a12ff6222aa79f83792fc743e8d6eb39951de44e9a7bc98740f40384375eb00866a8df6bcd113d0a38789e8ecdc12d79d86d83fa1469fff23fdb666993f169cab660915a5cec2c0529ab45efb6de2437fb6b7c6476bffb5cf6b26b8f17441788aae6b1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[44]={26,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e9537fe16bfbbbd9fd4674d7e888d2e9f1e01bcf245df61f882068099e1e563c377036ac29f94dda842d54827e54b51a97637869ebc4fc4485a43d2ab2364e6ef3ea25f57ccf4431331a031e33bdf423d66dc9aa4ed2ba5b7b773f60302bd9004543b243138e7704bbb9a806cae755cc1a539f9fe61b4107ea3ed0523a04c345d4358e9b17872c9cea5a96cea89bfb8f873d97bff228bbc33a58d93a0f20d70566fd5d958d77e7f100d3f17d659d1864e2724d326e7c5573e7518a7b5de8be1ffeacd42e8256da464646ad195e46ea4581b2dcd51d99d37ef7e2e5d957d7eea7f"},
[45]={26,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0533e4c2e5aa8cdfee8e698e02063cd3ed24854880ca0683e20185ea34e6c55cc0a37f98410966f18e31026db1ac7e9bc13977622a4e99e06c6e68b6bfb02357bb89782c85d2ef92641b364df53345e9ef3355aa18a8561d3dee6fba0e030ae42f283e6442705bc689308456a47601cdd37f7c78d45bf8995c0f226e5b55d6b6dfe253fa71c0e5f76095bbbdbe464a0bdde4073a922379cd45dd4b4c32b2ea22fcd9687ee2a5fa44a64a5345518b7bf8595afaefff9caa9d31634fdbf613b50d88114cee2581459af17b2cf56e61c57e0e850b8dceff8e49e990af5169b98a67241b2dcd51d99d37ef7e2e5d957d7eea7f"},
[46]={26,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e57a5d9bf20b62c44d6e0038dc4b3aa201e9697f6f03768c4458d99b354b632ba227be700afabf0d01103d054cc23f8cc929437174e2709ce796a9d2afc9b88c55c794b87747fc442f7c3260d4e536943c1a11e28503605c41898feb114dc54789325d43ee026467515f2fbeeab5474d460cb022b728beaaaa63dce19595f8408179cc6daed897469a781ef46d5b71b5f34d9ab880e7730a26ce3a07f07f59d9b99738b65501dc20be36f6ddb1df9b6b9130cc063527e137b174ef4c7a89669bcb0a1bf04ac1574150875bef5de50277734bd6431aa7fdf07e3ebbcd1de13a4c91b2dcd51d99d37ef7e2e5d957d7eea7f"},
[47]={25,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6ede39a119fbe57ff5ed381577c34a7312d064bb8279d1f3a7075b1be7b2cc79f29b3e042703c5a5f3cb1114a32248203e11c69be07794bb62cc3c8ec952ba5dddc4333ec4babe0aeabe2f5f049aad8e5eb6a4d9942348e46570568ed723b496fb46eae7fa0ec8ab7bdbc75cea3ff1e7f1b5ec30c4795f46d286e8feb6d3a6464089335ef91d0b42a5a475a189fcedbfdaa85f820ae901cfa4a93c235446e6bea5c9dd5c67325f23e793d64d17bf6df4edc9c6dac9e56070e7612c1023f31c0d5962f9d344fa624deb7911100643c2bc591c53463bc91a88e8d10dd42c2ae7825767ba43d493e62a8fad5de319e6d4cb05"},
[48]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ec9371a8d5d021aa58e08d39acf9aad5b52ffd925891d628141eef390c2a5ccca4fdc53bd15340825aeb22d5d4ce477ee389413092e45c91ebf2dc384f427982cb53fb722839e0c7a81bae678ea694f5c2ba4119cfe8a5fb15c758d17dd45d5c62d434a049bbb4e64f92980676e6ce64fff79e0fe27a781a4f7a9280c1e1fa7a312a46815606cf41f2114ca2f7a16fe6eab1df739942880678a6fe08fba1fc10574d07c75fdf134b3ff0bb2855fc42805663334b65f7714598a2a7172f977d85782f242c5698d9600880b4f9c5bbc738a31675672101e260254df050a365364c767ba43d493e62a8fad5de319e6d4cb05"},
[49]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e16675a07700cd10bd0eb532f89890bce021cc704b0e3ab41e97cd0aec7521a18e3150ecb569982599c9dba88f742900c0756d543835b641b7122ad5d852071e0e63e31460d03784c923ddf09b8040232e7f0dea73ee6baca78231aaf4b7e772a67b0e188191cab59eb9136c093997ba32746585e496aff714bb596357c84a4d091dd9817afc74484c285dc7e7ad300c6ef1071b6fc460c557b5c5eee71ab990a340fe575930fe14cf5f5fbc4703fb6463499743ca0697e557378eba56c804881d73733d1f9335cdca0e98162372f3c7e36d2beb17dd473f27d7177fc3e6f3b234ce0b7628572357dbaa9d532d9aed99a67ba43d493e62a8fad5de319e6d4cb05"},
[50]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e01c5d0d009c2b72513d77f76840ff43c983d27972adec8b1bb5849e0ae9508f048fe5a01ce847b415b002391961d87d7a3f5cd4b81cbab24fa315d6bba9081a5ad853d19f9f1b1a2159dde32c1180f4a2e8194044da3a460ad19eae2887624bcfb890b0bca3c6b5922915da149bbe2959c1b72ebddb754bc7ce9af001676a104b60b262ac5d392027582f5a917ddd58765bf3cfa2a857554ac21f40601c528fac2a63162644c510b1def9d806cb5a2a412dfda367f7da69bacbca4b98e0501f466109ea77fda917e3b12d43007ed43bd974573c183d8e8e9db39259df1a37ecfa379fa3406c62b9ddd9108b944e281fd67ba43d493e62a8fad5de319e6d4cb05"},
[51]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e18287ade366c6db240fc97d3696f7c7035dd3acabe4af43e414e44a2f3160b9dcb0d68f33ad08ddd6ca623012073b643d6d947a31e824cd54fb3c24c6545bc39dd9159edb7f2d8e7a6e083d1a7e1d76c64f28f9a54025d200fc6ea8858633795b6379f9ac3cdb9e4292e3594b1f8a4bd3c679548af4e05b217c79aa1625a64b682413a3dba665af0a1020360213e155981f295cc32dec418655b0a065ab741e71394c543099b2a81b225d2722347e68855e943d7716722ac46facc77fba46a05505dd4051f531604692dc8dc16f095a66f6bb0613b5225aa5938cc5248e9bfd9bce5e36ebb465c910c6ac44bd7ccbaaa67ba43d493e62a8fad5de319e6d4cb05"},
[52]={25,"67ba43d493e62a8fad5de319e6d4cb053a914d120d63d93d990f65a47b1baa964271f2bf39902041349dcb816a67ffad39a7cb2387ac0aee0185ebdaaeffed545d35dc127a90a1965489bb9d9cbb6992a2c2de4eb5d8bc473a6aa6985a08f9ada2521e20cdba0657fa2ccd8bc96fbf3edf43450a09d1635f431ba31febadfbaedf9720a859637d45d595a47e12686ded451d5530fbaf8fba7da3390e816d45870d0995edeea1c21b8cd9c4124eca3a73a03d509d762ef365135ba78ddddb928fae85110ac99be149e5b636599f97fcf5e71e45efe8e35b7bd4ab8f2233be6ac0eadf2481744745204c464e5fed9b4a61a13533c37d7bd9c924fae096088669fe5b54218737f7f156d670aa157588d6c367ba43d493e62a8fad5de319e6d4cb05"},
[53]={24,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0520c92585de30b474c15fd987e589a1c1d02211c168c93f89d1d72a016f166ff8ea8c0e884cb6d19e606cc746f6d7f7b6e656dbb45ec8a8bf0262a5c37126f8b627d7410c47cad7efa1eebd4985e185dd2d2b253d05f1299d9caa9b1cf81f31a8027f2806bbdf19e848322d53d32a416698357522d821b21ce9bae881761235e2be35fc51b8fba9587b16d90b0e1875ca8ef4f2b9ab91e5a021f7647affefd907d7b066bdce2a2de298a5f3abb2eb1687696ed7a171fcc7cda8571db9bd9c295ee63b19ce2600683b8f60838b4ea6eb66f3325714f7d65946791549c36adaac7dec8a77e198d49f288b618602a4b4083467ba43d493e62a8fad5de319e6d4cb05"},
[54]={24,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05fed0bacbbb73893e5a05a770be7e2ee6ad2c3f9e4d13c3cd3d383e9a2b3d95af48ac233d75c02a4baf59c0ee75327e63952f11ccf086e3d6dc3288c75cc7a9c0cb4e6973b8d32c7f665edbbd67cd3d2c4122e3b381a0830c396bf957fe3f7408fde73bf393671c80ad5458d5bf858f6249de84ec1e6b0e94a217457e7b8bbb900287df9b29773cc926f23c3d456ffc989dd9da6492ed0d62bb34e7d558330ab74c3fe69a83ab03ac541d6977c1318681fe8db0cc43d5da688a252d12ce9989eb5cb9863a1af2720f61164b4e694d8a99d30851464d1dc0877eaaa78e70d4d9f367ba43d493e62a8fad5de319e6d4cb05"},
[55]={24,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ecba85a3d373fb8cc5c03abfed46efc48ad9aad747938d94642818aff1dfe7b73b2ee057a1ec9c715f0713e63d89360220fd599445bd29cae7c6663e5d5ef75c93d1335afd71987a1be66ee6211c149bc642bfcc0b60f8379f5624f4f90c5a7e8a29f097f2f69f3b7d10ad0060e270fccb1b842abbb9cef08428b604bc82f14759171c298c6af2f92a262afe3b344ce51d26c68775a70cff03e44758e0640bfd646785ee4519ea7656d7961451909cde61f21146b6c9805cc82f48941d814ae3a67ba43d493e62a8fad5de319e6d4cb05"},
[56]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6eb06395b185758242de1759d741f0440de33e8c8f540946520980490f39bce63f3151ec3262293c711616870b184332a3bbf0a40c17e95bacdd12b0bec54f57cc9c258829020752b55f7bc059a88d0cf796d2e3b3616a7f9107b7a3e73f3e5c8fcc4e25ca6004916a9f6a8afb4ea1d9ab53a1148e7e54c66f2b0bb7a02e4a95670a522b3a2f9632029c413023cda67038645bc5e1ce553536a2067d7059ee74c067ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05"},
[57]={25,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05b15fa11e91b69877f5acbf332fc118d7087f82f9d53984627c83d9a1c8610328f12e1da61ee6c89675092858bb91609c22d9ed2636ab163a06587aaec8fc5394bc00bcecf6daf375783d81ce55f68d8bd4dd821fbb4d1999db6ff1804f3782984c89eb0a4c16dedee11d0e26d8d59d6e0a01ef529eea43992197d22fa6bbc0d467ba43d493e62a8fad5de319e6d4cb05"},
[58]={25,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05debd90f70e005dd79bf8c33b0dc08be447543f4d3ce4ec5e092da3c99758ce80e8957f308f9c6632ec7110971d7c1650b3b84276ccb6ff4e47dc01cc4871e99748424b4034e8e730d19ef305c80d0dd5e814aa940aa3b0a4aed74078fc7d0a53979e9ce486bc462971a1947f3ec164906f905a8836931fa58aecbe460488cdd7"},
[59]={27,"67ba43d493e62a8fad5de319e6d4cb05e0085dd9a6c5319beb819c5083d2f7e37b40c5304665f5b39b50d62218a26bf52bd2dbe11cd2f8433966e43009fe37e0cff6145753f0bcb9848e42860d92969618a825b9bfc736e914a04735a6d2ca64e0142679bdf46d9135d8dc22e5a1ab2f11edb63759f1654e7541ad6bf94f91ea"},
[60]={27,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e9311f98d64347d69c11432d074384700ba7d534f09f05f97ac0f1cb5b9d72467bd51ef029bb7f16ec0e3e927d636a49d124d1fea3207f605a3858474322730c4e41a703ef850089c19c31953800593590a4b5797ebb9c5e45b87973c79966f10"},
[61]={27,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05"},
},
[530]={
[6]={42,"67ba43d493e62a8fad5de319e6d4cb058112ba6e470ebf068c872554098b01ed8fbb2c7a7748bc6e3063353609bfeef487c35f0d7e1062fa013974e0147c608e12ca9dc7357a15e2ba312213eac35567996cfc07a1e2ad7ad283c0d08db57d86"},
[7]={42,"67ba43d493e62a8fad5de319e6d4cb05147c45736f0893c53be8f1424737b3e3055ebca5e0041b8c4c42e0bd152ea06281c6b423f388eda560d040fe3a458776aa7bebe756643d779617a9e9dd60982c996cfc07a1e2ad7ad283c0d08db57d86"},
[8]={42,"67ba43d493e62a8fad5de319e6d4cb05ae8bbbdbbb850604e9f184c451f30edff7879d5bb185e8afb72031a2b2c6d23f8ba5c372d519d5ff09972caee856fca9e8c69f21bd83ced6eb440ca4d3bfb895996cfc07a1e2ad7ad283c0d08db57d86"},
[9]={42,"67ba43d493e62a8fad5de319e6d4cb0510aa8eda927e1f2a27dba6ef200d7ce10a12a59cf923f7c95505b9a6c4310c329aacbba2fb4caec93fc501993a87d3f68ee53fce00fb36bd36fed2b9f6b1faeb7a1ea2e16e23e2aae99cc6b0b51262ba"},
[10]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05c21b5135c1117b318a057d9a270fb3c1db290e02170d3d45cecb90a8d01d4310d4dedc6b1b064a5dd3e4c9dcc435f672a6d527da0ac5917ca02fdc3c5946c99c67ba43d493e62a8fad5de319e6d4cb051b2dcd51d99d37ef7e2e5d957d7eea7f"},
[11]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0502947c065a0dbfbed7d04a94cca342f1fcfa08b310469db79998770a776b6796fc5852b611c95131e68bc483d025e7b367ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb051b2dcd51d99d37ef7e2e5d957d7eea7f"},
[12]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05c8b4c37553c3f3dd20cd1e27bdbc552eb93a1cb42bf5a4ad77e57eb4f1a02bfa9201ce688dd87b5b5243eb8d9391b783f3cbe8f8e23cf90123bef2c507208d940f0047f1f3347adfa0972ad8e081bf3b67ba43d493e62a8fad5de319e6d4cb051b2dcd51d99d37ef7e2e5d957d7eea7f"},
[13]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0539b0f22c61ad7e7acb1ab49ea5fe373828f8a3d2b8e102d43a7dc742abb2427e7e397d31660fb53f18d7be9d3722628d5977c71394fd2b8cabfae4bc6e25af3353d297354838ae938958e27aea346dda330bb64d5297c0977682eb66071db42a1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[14]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb055340f9c5539692f19f2e22918b6c3ce4c9a917b46af119e8f2b14ec598b00cd4c47d2f9acd6e19420113092ef68bc1db622879d8876585e5177f27df123c9207cdc5c02ffea227d9aefe2eab1e3a3c60995958d4fbb1bfb542660b14a4fdddf60da41e84c42020029e0648acf91c4865"},
[15]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05f2c6c670573ef05955f24285dc8a307d0cec5bc4cfe24f3a809ee8834e53e7e366c0ea81255abafe20aee3d1a63b26dd4aace3b075b477e031d5d95488ac83b90a16a4632079d574bf2a0d4ec71baba3c4c5316fa2f2774aae12e4c9c8cb0b207123be27198c809662f1b89f6d3aaf62"},
[16]={40,"67ba43d493e62a8fad5de319e6d4cb05a64f5b81035c25ffea123306c3d07752e15a5cc991222076d851c8c67298d6e68911cb86c52e3c8be61d57f96222d08ecc7b4ad1fa14137de48fd7079f2fbe95e023fbd829d2e28bff5cf00daa643f07892084eed48572eb580cdafa43de4dc49ec7e9ba446a1f8a2be9fd49be2a24f5cd6076102e0ab0faf8a740a74dd8b169"},
[17]={40,"67ba43d493e62a8fad5de319e6d4cb05963ad57ae792af606831760ea32d83ec8701d8c04f40d7620f1890090baa7dad711d69ee43b173759fe4c458d740f629f1f73e72c9286a211b69f8e5eeec46a3f6cb74edd8956627e65c7e08427ce11e4fde924d41f28dfa8b29cbaa6660a186041508a30b2aaa2eca343f893b1d9f8bcd6076102e0ab0faf8a740a74dd8b169"},
[18]={40,"67ba43d493e62a8fad5de319e6d4cb05a5fb2029ff93d78ff5ae358ebed6866bd7e8eaa081a5d8c0fcbabc40d5e14a82edba340bff159763a580138db2801c72ab8524be4abf7a14404ca139215120f9158b68e6c5ded04c820682563730fdf754e956a41eb5fc02417d8323fc9a342af5603a32b688ea087d9c26045ca45111cd6076102e0ab0faf8a740a74dd8b169"},
[19]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0533c5a74914252203415b4dcd7e20f62ee848e5bf3851ab5ce6116bfc37691cb05d7c730167abae164165cbddaafdf47a852bde19e758080ebd6a3917d479c800b6f2629ed57bc8d0a58984b16071596b9461fa3080e51c9c6c7f358adf563e45cd6076102e0ab0faf8a740a74dd8b169"},
[20]={40,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05ba959329a15e583fa14432a23f9a1a4adbda3eb1d64d8aa495f880e48977e1f5040bcaadb5b407fec44079d611817dbf8ce68878e3281805bf090563350c86654fcc870c37ae7e07b13c56b5c748d35b0ff60d4df04010ebab864431eaf598f5cd6076102e0ab0faf8a740a74dd8b169"},
[21]={15,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065244464b8e7d3364310229aed1ea9a4411400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065a29bc5059bcde611ae914881028309c0                                                                                                                                                                                                                                                                5abc0760ea79d1e65f5b23140a95f7122330b63fa114d72a57568dcee497fd7a94e4a41182124a20ba7ccadbbbdb7b5f72fb4a00f19f5c223748ebba9868257b67ae788a66ed3c8f880986167eb33e170d1f2a6c1b3118bb8b83c7bc5ff9e397e6e2a750821309a68b0446e0814521b90acd5382560775125a970cbb9a9028a0cd6076102e0ab0faf8a740a74dd8b169"},
[22]={15,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080655b6ad5294824465d1a6713731e879b5e01fce9467e0653e298d6f88775a801350cb506318f9a7c8542fe72ba2c35858a4b1d14219798bafafa919a6f858aef3b1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080652421695df8bdf3d7477bf9e1d4659c69                                                                                                                                                                                                                                                                a23b009bea893a64be16292a1af386c42d3433a02b7702ca9bc8e9b7148dad9ee6dac49a4697aa74cef88f2ee78a9d178292e8420a8a75862e0d609f15ec492c176b743029970ff500cde853ca95d4168292e8420a8a75862e0d609f15ec492c176b743029970ff500cde853ca95d4168292e8420a8a75862e0d609f15ec492cd97464c3ce76d1ced10d69ae9310864e"},
[23]={15,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065210219ec34009b45da02f73d1123794c2cc485a1b0bde3f7b430a7e0bf5fbcc80458e0531bd48d57c33b39c86a3efa69dd8a4cad52c87ef3aa74aa6ef226097237e82df9e5e0803f00f32b96fb37ae07f32742caf45c2449dfd140954a888c6cf806b9c9a76fc869b8c060b02290fbd20f784d48b460f1499668bb21358b08a81a44c516eb2a823b09327784f49088991400fcdfe2ca0858409f60596de08065b47341eb21c1e75f919fbd76631e1000"},
[24]={15,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065cdab86a36687bb894fd36b3b6f753195fdde9d49c541225502d01472e26a96281dc1427fa1aa42b5740cf2f8a63e11d27785e341710f3f149733b8038e438ae1939ae627165dcc244976810464af06363d58a4d9c32569aae70a5ed2451f82b0309718ab68f97990bb8ce35cdf21fe5c1a06dfc44f91aad88219501a2a9883d9aaf6ca11465d47ec8e007f41c0450d9955035d8afa7bb05937841a527821f03c1a04cc45e1347f19e2562309e7f6612d389dd32a552012f065c03db467e630201400fcdfe2ca0858409f60596de080657fdc0f5e9dfd98c61bb8ac1765f511be"},
[25]={15,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080653a047f7b1e2f43b1bf8328a1dad4250ee281aa12b9da1678fd3ef3d42c211f41975d7d5b9a0301de691a33300d7120ff6f8f22d2af08c65f57938f10d1874de755ba9b6ac61b0ced6cc68df17acbb12900e980a9c950332a456abd84027e2d3f9b521d8cebd63262535b4d85fc9f4dc2f6206bea250dcc1d27b75297df026640211dc3576846838055dd9856f7b1d18cf8eaf1ae21856ba1596a65734266e597132391dea400e434d66c5f99e2b17c2c4a0d5a5434b605860820857e71bd443775eaa38e3db77271dcc0c4e29742dbde1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065"},
[26]={12,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651c563c87f82cdb32c3655e99328c84a36c0659ef875156a25f721f8c5d2e8cdb1400fcdfe2ca0858409f60596de08065ece2d94afc13358081af29256432e9d1150bb0b9a1292e7d77130171ef125d4c87c18c262e46561d4f11d373b51de09bc0357c970dbec870455b138ee17a0da268a2b6260f20caeb1da24272bb503c02e74d111a5865b5fe74c1e3d26f6a68a8a4d680eb2d3c3d665b4310e8eeeabd298f033d1e7c51cb69fe98f432a4509af28a6c9da44393445b661a6a26f21ac66b5dba784b0fdd91f93e2c74301f0f391c08d0c6fee027d2f9a7b8c7c7fed1ee234f89223ad7ec51a44cfce3b586aafd6a84eb0f8caab94f187825768978796846e243f48745e7a5d29ddb42fcd49016821400fcdfe2ca0858409f60596de08065"},
[27]={12,"1400fcdfe2ca0858409f60596de080658a4940c39125f881f4f1cedcc491f5ad1400fcdfe2ca0858409f60596de08065394a41103434f9de68dc166541df26f8c280d5846d933cd73f55d0fadabeea1af9cff116d2ffb4c2b7e1f981f72a37551459d94a209db2306f75feae4b401a6ee05ef5be56b01c262851cdda3fa36d661bfdbe90fc969c1e415e395e8e4a1ed9cff9ae3097b6291a1f88587f48160151d0632a5a908983a1fbc2f8b313b7eeec4e697e339bb1ea3cee879f5fc91444908912f2cca89b2af93a9f693d8958b45c2ac878c91d5f892bfe83d87317eaf628a9bf868d3b6bca649c1962999b1b00f32ac453cbd238dcac41cfd3b8025d2b28da437673bcd44e95541fa818c5b199241400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065"},
[28]={12,"1400fcdfe2ca0858409f60596de080650c8a46d884aa1213313285e7beb0232a1400fcdfe2ca0858409f60596de08065c8358a2a0dd4e1168fb6e7c16c4fd103081adedf295e06b5600ac2a28299ef67b42be71c9b4aea2358b5958ccb69c49a42158714438a424fddfada54eecd048c3b80d2964a3015912d016ae34bc5287a33198ee94af5c5e3afbe7b50781006caface7fa6ec7c6cfb24e8f9b38a905d996ee0c93a374ddf917528a3b213b38b2c93ce5ca373884c2aa383427ffb4ea7b91400fcdfe2ca0858409f60596de080653a90815d4475525a6f93bad4a3621b108bb72e78254b08be4c4a0c57fc4421ae4cf0f173d7f35f6358de04186542cd8454f5f14b77126fb0ff2e249edc554f801400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065"},
[29]={12,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065cae092a30aac43f9da9290f597d020178d2a14252ea4b73bbc6f5c20839824d5edf89015d280052b8358ddc323a145e2de289ae6a9c9a14bc9120f8f0afb70c437bb62560a700f33627609fb9f62dab2b9edf9d5e09be7631f0a7c4c445377f5082656dd06614dfee266574599422a07b6e6441a33289b9875ba475300cf6b15ef8c09799266c2085534aefcc4961f7fa3ee9808ead3427af5a7524b97954ee11400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080652879ffb08e32894cfb07685fa781e8a66aa269d9f174f3a65f982669afa4d5c644c8c1737f29af1912b7267e07f7c28a1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065"},
[30]={12,"1400fcdfe2ca0858409f60596de080650940df287bef559e29e2eebb94862b28f811ad088b858c940879d2850e8e09ce475694f288283f12bc5ea73f1739b14344239e510efac19d778db3c28ef683aa38737ee5b82c1a2b93dddc16fd7ab1925651a9f277be14fa545d26f40129011cf015df27ae11a2e16b3c7331c6b449853cd43b2dae4eee0d0a7f737b34b26520afe9fe06e2698ddbada47442b494a15ae3e1242eb6dd9b86d1e815d3444c97d46dea2280bdf89ba89791c56199ce0971820da7b54e32183e67e522774f6fff84d3d47817ab5b6ccb2e3b0cae22e8225b0d697314d8604086919351d3f247f84eefc6fc7876c0ff8816ca8ab36c62a5549a2ce6344196818be3f4dbea5d127f1e3d52b6d06ef555f3a6b407dcf4af93081400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065"},
[31]={12,"1400fcdfe2ca0858409f60596de08065d3dd46adb1f335ba532904b5dbe51d93c6264d2e8fb580fec9ca4f4a2d5237d8c9b9d0bc168a1bde7bfd0f1fe99bd41d870cbcaf905f4da64b3d2c20a5d231f50ba80f3eb5e6a0d9672a95f7d6524f69150e37907f09b9cf71f95c4cdb1360e09d8047587ac5633ad7cebbf1ed7ad906c7e2ef95908db43b396dc78426eb944f14a532cd31117a602be9e40d8d3af8e9f2b970b4724e92cc2be36448b278f356e9db30086db4b3cfe8ede91d043bb9ed1205da7ca048f63570891fe06c937bec3450d1f7332a593c6e554659d09f2ccb7b4f5f195975b2df7eb1963a4aa24c2f75559d66362aedd74820345925c1ad5315a6ef67796e85f32b83dd7e78ee390119e55cf97e711a6e38804f8e8b0f790c4c7080616d833c13c538cd7ed55986b81400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                647d2f8273c1f8b660000b14cb48b069647d2f8273c1f8b660000b14cb48b069647d2f8273c1f8b660000b14cb48b069647d2f8273c1f8b660000b14cb48b069647d2f8273c1f8b660000b14cb48b06949d96ea41984c723c31f005c703e2c39647d2f8273c1f8b660000b14cb48b069647d2f8273c1f8b660000b14cb48b069647d2f8273c1f8b660000b14cb48b069647d2f8273c1f8b660000b14cb48b069"},
[32]={12,"1400fcdfe2ca0858409f60596de08065f5ca2c81ffd27d4a48dd2d0b7ccf9f5497b3a695197b16992106881eb859ddee0a683e8f45706756af5486c89dc84900ecf6f87cb51665b845f0e5533cf28dcd55acb09d5c8061ba0233ea1f907655c490a0f12301f4b931fc22de1f8aa0509084ed21696c49899d082f77e3a1f363088d68e7641f23dd7b328e5e6950dc27df697820c1a76e67971ccfc59759deda7d4ed2e298897196521e7b3a0eaff084e22e9c1e02587c7b7d8175ee29ff18ccd8e3eda41e2b5658479f6dc544aecd4c57b4530bee256004d69bd7434c089e77d1f57d07b9c98524dea1576a9fa0fbb72be529b7d7f83871e6ddfd3fe0f47e16082d5049a88048c3fd335037f9730a5c4ef033b0f408bd3e32eaeda30f2fe9895a867435cfd14fcd5e397e77ecd760ee2e1fbeb487b7dd5699aa06df677189e2a41400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca0a02e74a336e3f5630f6e3457f2f1215647d2f8273c1f8b660000b14cb48b069"},
[33]={12,"1400fcdfe2ca0858409f60596de08065eb7a9daf50bfd5c39d38bde4efafaf8a0a7256562c17610e517e7e74deae5c4a37fcdc2edd7dbe9b899f0843d5f119aa0c25d875d6ef8caa245fe5b39175fec700e1cf872b32bc88dd2a0e2f47b72890c9014fbb3c6e31062db7d285054692787eced03cec92df4644b6d0b4451f706ab5fa31ba6675675e457cdbbbdf74c901006ec76bc237952cb958cd008d340522c529a3b8fe322021dc98762e9e63087f721697804ceeb92169025136dd6c45f432034b93f9af61faa77f8f24ceedbabb77336d01234a365a8e9562ff50a0a2791d9b0bbf6d34b125bbcb7f8fbc578485764544e7462e2050910a11e5e82f1645e9cc3ebf43d32b922d5a834eb8e3cccc1fc188a69eb547aa457d775bdcaba420b8443b6405eaafc1dc602a9901bca2301400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05ee4c2aee8bb6cbf09ff80736a0d9be66c4173803c5859a135d2eb2227726ec29a77c1d5140b39dd9312649b506c5d12f6e9f288ebee5f1889a478bde1f5e38c37289007b66e4dbf3ab1e5e20aef4bb439af88b5b463f43caac9abbe3e93d87e067ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05"},
[34]={12,"a4fda59d82bdfc59a76f61a5cedd049d9c5b694262206773fe2a41615f26e555e6d32b0c3616e4116f9112c6ca030a5bb4acde20826d38f7bbcb1176e02133fa2d5ebfb3aa2bac3964bee96dd75d7689ec5301475b1b13f037b1dcdfbcf64791e64d035d2efb49ad5eb5210017538f76b9d9765addfc1748b59a94b423b409c624ecb88bf4c21ba46b79c4f5c9719912dfc95d1c668740e9bf632a3758df312febdff285136a03aa82ae249bac7ff4ba474a2004bba66d33f66a1535d737117d8cb2301bcfd47c7ca8e797d280a8b266ab00cb5149b0873409a9e4e3d257f2671f273e49a2d80686745c0ccc30282e4aa67e31f619a1efac12a79fe7a4eae13829c8339398c67b94527f49e151e54eacb58701a782a93b21e0bfd149ac5634ed0d4cf95ba4bb656f6a68a2f8c546eb4b1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                67ba43d493e62a8fad5de319e6d4cb059d48758b7b7a7e4f504e51b60c830b6b3fd4882f0840714d7a4579f1d5d6b87fca3499ad9be587cf8b3614df5a2d4168dc4111f1b629b3c893d540092449daf1f7d785ea23defe49b1ad3d1737be9088a7d5c138db0d8da3797ec839830fe9f6146e698f20eb45ead1fc3cdeafd605f967ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05"},
[35]={12,"d8374f1759ee9f639e1b44f5e04e093cdb0f5987ad6393221041fe98f14004094a55e3bededf0288a4451e4417b2b9c5b0a9562b7589b5f0b27c40152fdc17356cc18db1d822f10e93495a39eb0d3591eb977338d4c0ce0d8f627a76f24d3b241a70e6a4e034e6b9d869f804d7c168f5d0f13982d284917365b4ab90bf9a58ba747f8032416b19ee89099256d850a1012de80102a9b758dbc3806aafa7ee821d41df4a4ac17bd81c643f0782f4c3928e45b3bd01b08aade8542c6ba45a8b7a91f8f8ad747abbfacd5993cc669ccc0d00c7540b4eadc09508d88d7a237d767d711dbf730934731c9240f8f719d8e7337b825f7a721fd675a0e6bdc117f78dafb3fb3313eebb7652f8f6e0197eed19cd761400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                67ba43d493e62a8fad5de319e6d4cb05d1d6a4cf94fac2cd7458824ba9e6f1996d9554366462ad5a9ccd59b2818f2b319fe796c3bd0dbeeab54f7533ccd73d6bfc06e47ab2c66b5cc644cd3bf6d0302c65bec9e906ebcdcd8db2a0c3a7504522db8655591faed1d48e69956a800548519268899f288963b7b2971bfe7835b74267ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05"},
[36]={12,"23539cb72c4d1ed44cbe4812d76e2baa1400fcdfe2ca0858409f60596de08065206c319ac75ba16644d10ce6c32315d8e82b78932a6ff46cc5ccff9105200a1a8a693d8e28b68f54422f3eb8046e0d29ffb313e89571a2ef8d92cffa092e4afc281e166b46bb1b8cff93d7ff1727ff3374479e282744bb3630286c1bb4f10938261f190db7914d9319ca574f429b0b002d41039ad9a349ef52b41fac24b7c5832c0cd912e2a3d57c974c4e5381c1d36389585b4008ee490d0bc695e9915cf661966547de35bc475454ff6c9513763fd289a7d184a2d4946fab5761f395580e2fe81172f1a43178e798b674a13b50b33e44156f3484e2612021240763a7711bb37811b731e79fb8470c25b9d1e7552aa398b41210e5f3c6d4a5fc8b345bec1c404ebdbf3fa6ab5252f9c19e2d92162c827ee0375d4852cfe8329545ae66453eaf1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                67ba43d493e62a8fad5de319e6d4cb05b53c74c0c528522f129b8641525848f31c7b67d1eb92ba056df1610a4f8ae4ff06f52aa745449d05f6476358ddbf6f4495139a2d719a589da7c1afa7362c6244cb1de7c2e9e2b9eb7025d91ec5ea0453b9b9645d71232db2de61ffe64339547380220d0befeefc395a761263e8e8c7dd67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb051b2dcd51d99d37ef7e2e5d957d7eea7f"},
[37]={12,"224761e21550b8a573ef6bc6c4787a4850e8882b27ce31e5672f0c12c807e3add3a7fd2a983bc2ae4cd008135b305314f5ac1d05f57a8dcbaee6232b06e4fb2534da9257079850163ea86337b0ce1bb15768358e8209bb4a0e730a96339ce538f82a7194ad86c630ecf12c327689beee73368aa5b3709b059e667d049c7ff91cb867152863296805dff4f33111979a3abbd4f9846fb3e4e3a1f8967dbf7900313ab8733eea582f1d038dd232084124c166074fbfae5341012fbfccf4165e581388e2befeb8ce44c3b192bcfdca6cf4e4d3fb6182f0ceebeb479a69c9f6f78cd27040b8749d5a2e473cea4f38ccc49c724bd4ee9451f68c9ccdcd8e99f689d0156fac776a73ac9b03114455ff730b0c88937c496d1b29ace6ad09fd01100f92c43727bbdbc924255f1f7cbe4962e89f5e03d9b7a863f635a683bad1184a157dfbeaf0131fc1d86955d8f6170dc2b6726496b82d8d1e2737f3d976a17d75e3dba91400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05a5d10fefb999de6ef2f9d202930ed6a028b541eb7d6600a9e893b967cb3e8755a1882a5964b2dfd07053035566e755813757780e11badbe4072e91e0eb80083914c7de461a59980a2a49fe5e60685cb948df9909df19426f697a5d5a0a0044369f71965ef9fea7893ea2c7c1e301c2b72dec3d0fedef6a8d5cfbfba8ec8ee5f067ba43d493e62a8fad5de319e6d4cb051b2dcd51d99d37ef7e2e5d957d7eea7f"},
[38]={12,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de0806521b774d98f0a50711a26d9d61156416eb28bb0035a729782e92ad66d4336b3d1554a8b806d43c4afab5e354adc99b53f3064ff76c8ed5b8c2a275f13364884c07e4e59c65498c7279dd60383991e893ed09598db915a1db9850c087662a2da983e362c60065c067c3ad7c178181a49cf55d46027218d38f896799f7cd9cf48d7c02f65632b4a8f696f44fd3bac3d6d8e7d452cd36318b3f0f8db80fa5d6f9ee871eecf3ffdc3d9ead36266a9f166eced3e913f7ec25b6a41245479c9cfae0cde14d1024a4c201d4d196e31b3e28ddc79fed1ba0cc282815101e5b0ac672544dfd9196c8124f6a5194cdd5fa93f2a1168978ca9f4d3f20fbcb3c1eb30ae523c0e0f507cb8b354bedb05c8418f2d79b9e1cf119cabd9fa3724170b4c89d33225d10d9fe3964fa87a943223694155ade7191400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb057959eaeccb31ea9897ee74771f085079d9e26c5d5d672e891076d00fb740b07bf8ca280babdc756e37b7001627c29fd4c6d1fb66657df38c31b7fccbe6a14c0afb69edba5179630e8d900c8438d31014ac0f6f6aa681b289b1f0f0e18091869a4f5713589764caa9188dbc3ceb8e35de5ab57187ec51bc0f44b8c1b8fbb3e68a1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[39]={12,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065bf3c20a6299195e95a90b4fb99a562b2105ef96f66234e56541934a45289f17cadf0a88515d6f26b6870389102efc11550c36b1658b2909e97ea5c1ba861a5fa0a30f8819cbc547f8a12b3b6fc430910da9e444595111c347053ec51acfb3187e0ec7226463964853748fb7e50efe18f8c37b0c24c34fe2972164a35796b900639d30e5ccce22b9457b1232ce234b3295a9b6dd9844cb931ab74d7741f47ec2c75bc077d317e834a23594d2f56a7a85bb799830aa31fe67b4c9ac7f41e8ee52cbea3733017e891b1694266a64f467baa5a4255b08160434b2d69ea110681337b152279f3f0aecf73e73dbe464039c93a1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                e99a5ef7e95f1332ccc375c4a106614667ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0503eb6519158eef183c0c0a33aa244c4619d7e5bd571fc06ec2fa8e8a2c39ddbfa14e66667554ba0372d6fcc60eb153599bfa1377392555022fece49b878020f56c3a45272f541c99175bfcb70d06c1b4c3c69a6c6de8c71f1ff41bd340bdc3a2ebd321fa371f9daf326178ab665068f1d923877ee49c4335c3f9c050bc0b51a91b2dcd51d99d37ef7e2e5d957d7eea7f"},
[40]={12,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065a8c28a238c505918395db32d7973474e54a38e3e14c6519a0ec487b327604a0e84b9f0e15983be8e71383573be58ffa01fedb10273f6b7185943c1586795f5f226f0a12508a6391525e4b26d9a5b760ba2f735aeb0d3434318e1b573f83554c4e84bbb0cfabad885402a565ad400e53c5c6abbf88ae55fbc069576d7c282fc9b62ade5cbff1f4a1d2a3ee91681449832a120de2b8ba896b20195f3dfa386c855475e1732c2af47b7f240746b596b705f2b5c5e8c1b797a347f4a46c7c77cb0f604bb7d06ff9512c09688833ee2dba8ed92b215bc887e1cacb01cf8e72e73539f1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                e7e0f35364ff486f2c8e00bc016c52f167ba43d493e62a8fad5de319e6d4cb0527fe9fa696bb1db9f4aa435b803a8be5e6afedcac2d81df6699c67b8e05a139f289a1760abb41d7c3253642f1000a7fd447a3c9c6f70d7590b0b916756b9ecd46d59158c02dc8f5574102a391653fe95bad1f3a335ddd3aded60d22f9ddd81c7d6b824e82ecc6393c0cff98131acb484473963c81241483457b2dd33fcfa3fc1bd2b183ec2bb862b14cd5a1d5bc77cba1b2dcd51d99d37ef7e2e5d957d7eea7f"},
[41]={12,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065e2e6cd8759a48ed05402ea3481fca6f2e3d6f569c09696fea42459dd44940e32e606135b357023962d5097f3a0a9f4e7af3352efadea644e02cd36d7ad46f01fa43620ae9a0796cc2cb6b3d863f684461400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                caa134da13af2c90389bb8303e5d2d3f67ba43d493e62a8fad5de319e6d4cb0596a070fb7dc2904bb04d207aefe205b6e18fab63c8cc9583fa30b73a47013f3216c3d63117da4386e2fe26316cd7f32a37e2632439e5bac166efd0bacef5b977b22aa9558a661159573584c31b780a22ddefb5b67d7bb47e2e4cda167ab3846ac67f1cf9b9075426d9ef0ff282bd7737360277ff12f8cbbaa2f60537ff6e313767ba43d493e62a8fad5de319e6d4cb051b2dcd51d99d37ef7e2e5d957d7eea7f"},
[42]={17,"1400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065b5ebb421482d34b4bb7100ec8a2e93d070faa6a5f7bd0b97cde9d4361a865ae91636bbd72fa723c2f7079b440bb28e711400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de080651400fcdfe2ca0858409f60596de08065                                                                                                                                                                                                                                                                                                                                210f6915022ef6dddb6b301f5d15de1681f0101bef923b46c2aba8cae581e7ca0f99ce2cf86ad20f78dcd2315d2fc0803355f3a3cb80c2e1e0fcaa71179191f198ef332b9ceeb300642c939abc17b0d381f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca6487bc7a2b63f0eea182c818058369c5"},
[43]={49,"210f6915022ef6dddb6b301f5d15de1681f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca81f0101bef923b46c2aba8cae581e7ca6487bc7a2b63f0eea182c818058369c5"},
[44]={49,"3dbcae49b495355914e47f5544a466248ce6e92e83a1e79c4242a41b713a171d29a818170f29ad6f031adaaf2800b65a8ce6e92e83a1e79c4242a41b713a171d29a818170f29ad6f031adaaf2800b65a8ce6e92e83a1e79c4242a41b713a171d29a818170f29ad6f031adaaf2800b65a8ce6e92e83a1e79c4242a41b713a171d29a818170f29ad6f031adaaf2800b65a8ce6e92e83a1e79c4242a41b713a171d29a818170f29ad6f031adaaf2800b65afa6239223070b53dddf3f135714d62a5"},
},
[1]={
[0]={0,"56c593320dbef597058dc1a8082b754bf0c6e4c917ebb2f027b911d9daa6fd09c9127126b4708f1f265067b2447e8194"},
[1]={0,"e3b9a673a3cab38354a5e900e848fb67b80f21462437000d62e313d1ad42ac532311865c234a9cc2f52e43330d909ca4"},
[2]={0,"0a2b65a92e1cd93460227e062f6f2044273ef8069fe985ade945945ebc6263bfe8894bdd894817d76cdfd6011757002a"},
[9]={25,"5ebae35dbe84de435c4909bc611adb6ea6e241bcddd13400dec6af7c9b211e7be59793194070fab402c59324710990b8ee7146033c520bad1bbecf2d64a3191476624dc124346796995607ce167ac457dd9757f014b440a74d71e2c49cc9291b707039e7d02f4c5c6003a773ba89ae4b1491fb32ba4237533b7ee0a14cccb31467ba43d493e62a8fad5de319e6d4cb05"},
[10]={25,"5ebae35dbe84de435c4909bc611adb6eaace83a58b6dada1d05938f981b5d6d4032755eaa872e1f25aac5a82d417bafaeaab0c0f75709da13ce91facbf0036e147d764ec4ed41cad39128a9c1b88f79f7ef283148acfaeb03395890475e5eed67df5172ce4b4c7ad0543e1e0e59c5e2b42aea9bb9bcfb1becc2e3284d13649f167ba43d493e62a8fad5de319e6d4cb05"},
[11]={25,"085094ac09e9d38a00c32ea22bf9fbccd868aaca8db0c70273d6b18fdea305e19bc19b25edc52f6af3f83896d1198822448ee971beef667f9b5297c1b956f9403a6aa81b3a6ec1f5c7864e35aa43673548c026298471b463a888b0c703b1333f13b6ed04ed5587145001fe9658da961cbd9212462994628ed407593f07c5d10805de5fd2d0b86818cc5a013b776dc13a"},
[12]={19,"b8150f182dd084f895ef455b4c07ec915ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e0a96bdf25f404d7e32da4cf3f93abb6792fbf086d69acf259de784466070e309b4f2e9e0913241b1931105fe615e88101dee18085b63c8478f3ec2803f7aff08598def87ba8fe5b420c4008dad7307c195934607f936cb283838d570ed925cf019bd2ad825a43313ea27f0e7db8e50777e79ee03f614a3816e59fa8c5a127645f7a679cca949ad6b1fbfaa8eeb6884c567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[13]={19,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ee70c01b5ef4134d6c8235a9053ce6c40309a15137f89bd14093172ba080b242c1e2bbe39b6865d1ea8de9d9897635b7c11d2bd493ca96dcc9434c4ee316218eef63fbc31068a93426e4b30b1fe2e936464c12586c39abaf5ff479617e526262b01c72946f072121d74d2ef940e0af2251a375ff494aba4a870045cc38a98ee79a96c35bedbf813bd298073267fd107ab5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[14]={19,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e426d3935a2a0b2e50cf9bf3f0339b56e147e4e8af77749e50f574d0683b1b181243ac0aa69b6d4a723eaa33ee3ddff382147ebae8689a25dede63b900d4df4096114a4b15a3f922d3d8292a959f0fd98e1729bf3687c847b2fb11649bef25073a2a0d5f4606ff09e277cbee582450f8f9fec8f5145c74b65a066ae774b2ebdd83c0721f22b1e5237ac1e3e48dff42d505ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e7edca871f5a8204dd855246d917684b3a30e07c23c34a3cb17711b618862bc705919e1ba2dd220c19da892e526e84efb6e4882e5d8b7fca7005356585cfdce825ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[15]={19,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e613486788a312d8dcf2b9b7e2cb80bf74d49a0e4821822af75227ef96c39ff91d9f97f65d4d48cdbf0e00459b8786bcc53b30c5ddd41e85dc977f15e93d9ebf64a51d875ff16632ba308235c5661b27a609de54c79516b1ec48bd9d93b7f288aead8c9ae5c3f1e7b6a31c3432bde7227bba354ca2dec5ad9aaf3beb0fb8f42c220e5845e88b30accfce8945a81d6013602268241cf98535d687ff9e02b35933635b437e0f833701e5147e2bd577d64178f34cfd0bc4d6237cfca77d4456bd4c85fd86f676927687e627ddb6c4b359b265c4bcf9325fa6ec379cfcd43690443beb02e96593b39d97649f363aeb1ba6b6f6210af2a3726d7b0b61c921bdc6d6615adde538556eb27f5f33beb8cf9bf39105ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6eb09aa77656116f3f41fdbe8d96f83356"},
[16]={19,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6edce75ba13c64b46e4855dd44a7e934d498fca8378975e724a40bee84084e2460458bb584d7a9544c4ef317079c2e0f19183e9a1cfc1e2c2684056c85dc45ac4e0283c69298ec124f5dc87c29809bf5c8640f237ace4e2e8f4dcf09fd2e76ed0446d4c6851cfd64efcf14e0a1d669450f6f70fd2a8624d4a5fc11ae76981576bb282be326229eaa0f632372f1058868acd82cf8274020167fbaa64a0a6413a14a26252457de6df71ee23538f4d1dada41c6cf14ab9cb77f4ec31439d9302d97ae93e024b6159f83bde7f5ec88f4a845067044943423bd14e0d6cf811651cd0da9d30288b476a631f5c4cb9dabf2bc665912c054fc35542d390f1c05724117649f463b08d8035a96fced2281048bb5c8bd2e72f3cfbbd105722d911045d95c2b955ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[17]={22,"5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e386b27113824e2b7b065a742788493cd69b282587dba238e77bb175a0becdf4d894185b710864f52772b34d59e25dd145a7b71dd0dcafb1790e61f9feb858e95539d48f915b233ff331607d11e92c722520b49f5a0e55a2d7230173d833a0a9c01b807bb10dd30da003f5a116933f93446739b692b72998647c2dfd5edef24bd24349b0ac42f6f55b1bbce692016f093c0f808b5d6605a77e2356d9da8f48d7d4a9d8feb8ecf535951a55e3c71749d1e530891ebf3055d35811790082fe72a3209c0396ac12c82fc049465494094b68200566d12ee25ee61acad9e4bba9ea7796e296876517dd22f74845d7d7a5f561d5ebae35dbe84de435c4909bc611adb6e"},
[18]={22,"5ebae35dbe84de435c4909bc611adb6eb16d45167491d01016d927fc370189e55ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ea5c45cafb982940ec421873adba9deeeb97e280fa0cad5a1e95cb524509400b12c339c0b108e1d9b081a245663219d265ec3107ce40d9396c32901478f64eb9ac7991424ee6eee975923ada9adcdf6051d16d3d30098173b6f9e9c67c8e078a4b306c84c3130ad332220e182554f98d1cad0d039dc75f5415bec785cd8ea2d32b5b3c53b3069ebe09c5f8cd2a90b4f3746a94127666e036787638863bb83e601d367b5effc314e764ab89f10e98f152dfb4307c34a8eecc2f652bb7b75969de14b9932a4d905f88b776de1a5a95efa2b738f75516c8f1c426909c375ab8d57b70e12f08d416d8d2df990e01809d35e7f5ebae35dbe84de435c4909bc611adb6e"},
[19]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ef68b9fa65c882b0165d05f172cacec2821154136d60430266c8ca6b998c5c7669202bef051beedbd120f9edaf48c386ce6c241922c6f5ed2ed1a1d5faaa95466375aacb5e0cff862cc0dced81f05ebc96032ad736a1c48935fba161237ee09f2dbe688466e212059ac6c667cbb408fb12c69ec9a6319edafcc4e0abb12edc8d233ce577b35e4ba6ad2facc994aa54629cb33291406e0bfd91497cd33eef074d64c1c03c51ec0d5b632aa200be794394dab4e0c06709e9f158a306a175f6cef230506304e06deeda25f752487ae01a1996dd6f7738df43d0fe63b5f487e1cd6ff6c10753616c8c5cf21f8d6899d83f0d6f2264c26946a4506dda4a732ce402ecc5ebae35dbe84de435c4909bc611adb6e"},
[20]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e19d2d86ca2c044dc82a23a4fda0ee3ea8b4036a935790f687f0bcd502af7425d5fbd7e3c1f333a1fa2ffd758495d8c0a1f8fe1e932f4cc1dcbe74cee4728db19c81b41ee3b7b9cd4c414cc456dd44c2691e26520b136799169f4c5d46eedf8f21d31d4a6eb3c120918a029523bc34767a1778344d72a0b1d5969fdd13cf745d14f45929a74869916c6dfb4fe0bec8c20d093c81bbf96acffa8ea3d76a9f8757a06c0d699f91a5f4a1a06003325af9689e4860e74c8af088d056b01548b8eba7831190c0d63cd9fae982e1854ca0454928bfce36e58d7d0a8fffe5618266c99bd59e00bfc3db40eaef7bfd465932fbc65f5396459fb6f2e6d0eb6d5047dee1b1794d06b3541a929d7d4134c8a07548c7c602c7a0c6f22cb2e859987a0224182d4d365992628f09d92d5fc3c5c23e084ded365992628f09d92d5fc3c5c23e084ded731f3eeb531614ff28ca6275431f7b3"},
[21]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6efba9cee1f4d5127a99db82f60cc8567d265e59cdaa569942ac0d5fbb6341eb7a3fb02405f1e12d1459085b9662d8a8b606e9dbcbc4dc3d3c9fa736000b1f1d331f94009449cdf41fe680bdd01090957d758cea4937fe78452c4183fa4261857548437693891a125ebcdc583c101bbd36711b0978b4640ebbbfde7c3c4817c75f014bf7ccc73b99c7ebe412c21449d987b7e4401759efb66fff09b4611b09eba16d602176f59f830d1262606e6092e25f7e049ff28d2f13e4c583e4a5f0eaa868d8500539755ce2f68c301837035c56f8957fa5e821849b84e8199fc1a248bef965fa8b689020d1cc7ce58343cc15b108d46876d470df7e4843623c5edc9edc51a7ad1cc48a7ff064a63d698e6bd4f63bee1151e57767342eec9fb1455a48a165d6113a597725b858304746d6740c402a0f0e18499603f758b9a43a3b9a0640955ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[22]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6ee4eaa805d9a61487ad8d29afc98a3089dd2924f6f931887218780f942e4dc1fc285983cf99f2a134e8fbb1a2f5503db9fe1c4fdf1280faf7bc21c6e5f04f9d4276b0793a721b8ea3de0096c6b19fcd81d370899a95fcc58cc0cd4444e7d21fdecf0dee5a77d1e946a84b32d0b8e667f282d9fe0505c17a86033eda12507f3735fba2569db20aca23bebe2689b2d8db631d4ce3184f174cb8fe02feed1b7398781c98b6c3e39a2afd0974af941eac291f055865ed8aba3fad49b930b66b3bcfe14091e464355e5c3e8e704ba3b67d9ccb538c67401ff6b0567ddcc1b50b31109c54dcf3d8128faf490be49b37bb4188a37cc2200175a65a1de5596fe0f42b65456f573dcdab9fbdc3f68d201b43959c9737093001ebd457ae9eda314afa5fef8698d2d791279612e1108d1d131ccab754fa62502b400c4f067209f00e0aa97f8dd8d60e5e3819aec44acdd212b75d74015ebae35dbe84de435c4909bc611adb6e"},
[23]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6ebff05691c732887bc46d596220176d861525a79d0207e58d0c82f4ef8ded4482bc10de41480cd308c76b7da7f7372b374a37085cb28f531cfed0689346cbfbd115bd95a59787a255afbb7e67d3d4cdadfca8edd697276f54808f03c606dc18b20e6fc699e0fc37e6af46bcd3be3647297ab9de3b6d9b2e119a0ea711bc3e81605c37353291d2afbd84daca4621b22148d6d1cbd7c7f880a90793520bc72107dd7567b214bd05a93d40c3a1739f8a0727ed0b5a2f02501c131b40fb030d44a7bbea8762774c3baa150be66b97530ddcd0b202a7cabde3886f782d4232d70bfb9c7ae32d1a2712d9168ea79cad5611fdebaa833dedff6de32e653a937bed6969af653e80f0f551f72d6702c332e18e9e40928f7f4640d938059e52084d9b29e4c56baa10f9571f4816ca0f45ece8657c8c9a5b8720f7ce56d3601d3f870ff48fbc4979dc4c5b7a2d0f0379e894a1cc50f6adce62b9e8876714e053c9aba85c33ab"},
[24]={25,"67ba43d493e62a8fad5de319e6d4cb05a6e3be94a21213005c1d142fa12032e471dd169248e2a286a09648e2b627585312faeedea066be9b0020d731b691ac008257c327a3c02349f7d71b370550c74b99aeea9a7c895cb6e295ce63c6cc9ea9bb4c04c7a31d49e9be972637e463907715b438785de6fd991445aa5c25bf2d2074db1e085cc2c2bc5810a4c50367c2f05a3e59c873dbd5db987c15abda479d89e27054d9d1ba7208e1dc79e050e4cf4cf69ae63f9ba07cc5ae51d8f1ec5a2cfc31dadb5876ae7cd7ecefdb107be157d1e60b0b93fa43beebecb66658b86097904fcb8437689427e998f68fd3b4cad2ab0a3c4c4f3eba9b3c77406e4e59a4a4225b74750d66ab4b7b8aa4e3625fdfd3dbb400ba9ef6c996d43d5811097746357c20403d43ced8905446def298e457000abedb68ed6e3f9bf852e071fd41dbf0f9a8a624c413a6afed525050828b8d4b75773864f49f6f035c57b23d33c4330d280422b103d5c9e1e87f557e705316be8f333a5616d82566abbd0799a8812bb3df"},
[25]={25,"67ba43d493e62a8fad5de319e6d4cb05ac5a53ebd2d000e1d92c93f811a3c46138223aff5b5f7c5a991ebaf8cfc0f41c9efcfea0e077ba7fb52882780ee966806ed71585b2b27d9e575642a09183b5946fde3b8c5816fc404246e46bd6b17cf58dbd87f8e709c2e69fd876738b3063ca501a3b6227a5803b4596921e458444417c6e5f8655c7343fc539d43722a4abe59921baadf1b2ea7596c2f608becad0ed6b528a7ceb45f0a7f2c5609caeaa47c5d437880e079a03c80d75316ad7ef8b185a9fb740900e28a4a497dee4728d671b6a74a9e221b3ddf81ad011cf79b9ac377bb8a98a17aa650cc41da741ee1f5131e118cb534d521afff8730a0decbac1592173573e1ae73821b34d740d764751cf68af5625749dd505c764e205b624eee26048bed3c57b7ba99c4394bd39eb49111001ad2deb812532e032fbc5b985f1d552968e2f08363a4eb86b5458003c0b7b11fa1b37a714d1dda9bdef50b977c0298f46bdc9ea822f7f0f77ab92e683f0cd92ef49b96e464aff881e9adafa8f6f7b"},
[26]={25,"67ba43d493e62a8fad5de319e6d4cb05992cd832b427183fe10f3e9babb9b963428f8ac5c6efe0c950b414945f16030ef6996aa92e3a48abe044f2fef4a0cc37b1dd7eb75828bf2e0c1ed5aa9570538f10bae466cc1fc11729f98a81657257467e058d93cc6a9be5be44711998f61a07e1ed914b0ecde660411816b31f6f2dab6cfb18d0398ecfbca38c9878e42eaf907fb5f6014fd9f9f9c915b3c33cb51de70756183239b39317f9e02e2c10d133f195b5bbb088f4e434d50cce80f168a12836f130ebf43099d8dd0eb0f5e5ce2e4b17690c6901d2944178bc839faa720d99f7ae8d0fafbb38080ab3a45e5120d9924711c0cb5776097fc419487be811ce55a1c495cf3c401eb0bbf9974f0b60f32f0f886de08c2b57c070f34fd5ce6c70511e6f3aa9e5552d13c6579774042dbd2beb0c297acc1d469c140d8ddbf8d996f6ae6cabdb3079b0c8399e878fe9bbf87c08405785c3e81e368fb4f07f488ed31f5272e40abdae3f01a93eb33d9c995da1"},
[27]={25,"67ba43d493e62a8fad5de319e6d4cb05d6186661187a9cabc519ae8801f681684447c00d9a02d82e561462ae8b2714989ff3715d5436495f99daf4f63b079021e9e0623cca1650d2a755c26361baf6ae4ae4daff9b2945bdc47a891d6c13ba00450b7c67479a00bd7c3b76ce6d258a9131331fa2715ae43d240849e15e0b2b86ccf76bbebe76f647657f7131365ec139a64998cf424077b15784a52317bc3b0aacab4bfc6149083b5ce3afb956ec00b1387767657f286bd6a19080d57047ff04c5cea9079358d87c625ad74f96ba5daf66088d7f7e14d899a0f194c67e24f3273f24d6842e91fd80acd018da6ca0bf9d374109b9a54fc5d4097ecc6aabef7dfb33995140485811ccbdaad883f8c08bdcaccc3b5f89cc606855c853c460ab5efcdc48b04aede165ef0851f3e14f4ca372c3be0f54066a7a48c94d2d9ec18be7059f9f7cbef5d84d0cdd9157c3e331e2ff311ce4ef9e707d42ecf288f6a9d8ddecd226dbb87ff7fad846fd9eb924e5861c"},
[28]={25,"67ba43d493e62a8fad5de319e6d4cb05d9b889ecead579e2feccdb8bef4937a841df5edf0c3aa3e8358528232f5e3251a03c3a1b8f7c18443b23a9ade95fa2e888eb104dcbaaa29a950b871f14707ddb89c2fb7dcb7970d998c91611f4aa293bceaef7f3bb0995bfb24b9a15dcd48568bd693ecfc34ac9b976e266aa63bc7963fb248afa376fdd75875738dbd88396c7a0996093bb44513251fc12ed6282b88eab8ea0d449cb2953c3c074e257ade3f5b418885cfe5198a94d39dab351b9203313db9f2870e6aff87ceae46aa7aa89b4f883f19bb21631444586f073a53aef3d6ef3b0bb9a5b9b8d5ad8d09d21388116cc707cef4cd6e9d8ada1e7a40e63f72f5c766aa0b4bea65b47911deaa91a6fdcd20fe8d8dbef9000ba62835801f165f531b095408e1bc88bb0fe423af4a4bb33551eb89a34eef00c0186653918f89581b757eb3ce7dd57a86d4cb364c935445ef62221faf1e962d549548879af06c3f84b4173c0abad4bb5d62c232662a0ec8c"},
[29]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6ecb13681ab7fab15323358ab51fd10bcb56e5dbbe88bca4eead5bc356bbfb81afe7f51011e70629ef18c04ab1339aa70bbd86726de1611feb76347e65ad1b3d1053691a946f3e34c7132e1d3746db612fe4b5533ff20ea1c30aa7853e89c0d92eab5c845148a4cfb7bdc1f38233a62470c1839559099e7bae1535ff29b6cce1a918b5789cf7bbc4fb557ab323506918c156bb2ff152e4f5af23e46669617d04b9fcd12b38b984e63be97d1362aab4954cd07d597bb140e71461de2cbcd140b431a11408b6bac0c0e9af7809758d2040f897d3bbc464589877d93aaf159234ba6a05564abc420638ae2bf122d77dff621fee5b7423f7804d1f5098a603efe89c722277c2c724eff5c9b3adeadce1ab887b1910922ceb47356efe5cf21baf41df329f2e2b77ffa64c0b12ae0126d3c5f09ae14a9ad7e1299e8bf1615169dc6b234b5ebae35dbe84de435c4909bc611adb6e"},
[30]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6ef693c69906de373572feacad49919b05083e753102b6646355907d705ef2007d903c1e77bf674541034858d877a6d3e618aff791643cfa5517dcf8526b0fa58fb88234bdcfc69a91f1e3f6748241ba9d3f8551296124dd6e3ca8635ece7010ab4e4bd829c0808468a3a59aeff9cdd74d6a64d092bea8f5ca3d7a86465272dde01ca54b2cbd615b96077c1ef824ba395dfad8d16e2e3dfd3b5125b36616f6a84e22ed7ad439900decf76cc680a6dd617f1fac85a81639b7ddb58793ab826967cc031b944915334f1068adaf364246c237bec7d30e4c827b1ce59a963c5623c0b6339d1cd1702ce625be48522726e4cc2a989c82e3c36d34e2b4c21fd7a2c4b1d2badcbd50542d8999b7761e8aa68ecefd5ce8937342d37baddc9227d7b498206f5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e"},
[31]={25,"67ba43d493e62a8fad5de319e6d4cb057620ad3585ddb74d36b7c521b122a0796171273e96549481e2afed9bc4cbe65960d6eaf8257a5ee20e2b0fe519bed28bd7b4304e4b5b49fe671ca5261f937f100095b8dda5f2bd3a697f1bedddf6810455e6d8d83c88cf72163f5b1e704d9666d04a335d6ea13c4dbeba29ad6bc5c58def665c59fa8cb1299e2ae32d46216a8a30d9ebd22141f9c54394c381f1622e31e6b9e295ce8c563b76bb74f9350c85f008cc75beac73cd10f8eae7017471b97101f37535d62da225513a7959665a546bff79b1129a31870e427440276fc0ca74a01ef3adc118ff249ebb43bbff26124d49efee2a3a6984964c0cd924d941c7ff439126aed3e3fa7065e287995c1370d551a9b5d3b904194d3850754265b7c809382451f0affdb0207f06da728a63a131a4b4dab6d6a90920b66c23a664a1ae0b"},
[32]={25,"67ba43d493e62a8fad5de319e6d4cb05637112a4ab9f15b4d8c4d2b982c4eb158af5de8de9e2d0359bc6e4e40b37c22e225707d166212d82f0ec6c5cd6427aab2bf312eeec9db01d776ac9a676afd4bff5cd0fa42fa49362235ff58d5226d68f7f3acbaa6e43cd52863d8aa19ee5bad9e2d268fd9afccc5ed878fabac3ebc2f223d68072f5a9f0208961c05f352714b3ae7681c91e60f97590f32847a71b87feb54998b6ec7a21333e02f2f1f1cd77f9f85f454c83c21c8511406d6621ec7ca3d7ddde1916795bf4bed477e9dd7c7e93220ea9a78f2cf537e0374bdf0bcf7aebb519ae3bc2d1633fd4c60c5b13dd98a78b9300c95e81b86ab1a4fa93e679181ab1daa2d361468d621f0a56e6ed4d07fb81a09e61f3212393e5b2b2951eb34e9ee7b56ad3bf185b17437d14363830bb39bee00c01e10a55d6f761549c354172d1"},
[33]={24,"67ba43d493e62a8fad5de319e6d4cb05352d7163f5a514fa06965fc6c121e2c99e49111a43ba3cf0836dd2b8ddb4e9431638b9dc38ea438a61da8507d458b8e1cef491829ca9821bd3e39dd7a17e6d4e6d054679041934d6473bbfaef67ca7928a13c1a0d953856e5c90cdca61e4b7f4798987c0ecf45ed4a60d2dde9ce3c159c8330e790b0ad217ec7e4a9c22c38e9f50eee55872e9ac7f00974f61f86a9e6e1d975dd8aff0e34a572432738b9ef4637272c5d1e4e4afe5754b32d5733d46eb60b5b276170b3aa83b099ab314fc9991cb9a775204b1ba124bde3019fe805b10077093a201ce324c4fb0d4e516caaf9b9ff7ed3dbed15dc58bd1f34102d7b1c4c407aee2486b348f13cf4d84c7654f989e47c70d5fa86b5a54426ac29deee461a7264d528a4bf2d2eabc5e0a24f56cea2274eafcf025c333c5d62ceb7b7abf7b84ff08458507c9c53b2d57e1e5dc6381"},
[34]={24,"67ba43d493e62a8fad5de319e6d4cb050289905a4c98d99100259993c7535bb788658baece8cb5ace94bc132c5c434d75fd3545803ef8874bdff87812e35dc5bfeae896cba4b55fef49b416339ec4844464f809780da79090576d92db4c53a67a4b931a4d484a226befa63e434f40dee3c356ba02792f9ce821e452094ba36c8803fe254fe15420d2349068338c5ac25466bf9a7bc04ecdb2cb81f508e24473a8f69e4bd6bf7b00d3795b15ccc33fcd3a0eb76970c827f1e5709759b781eafdd4b8197181b2bf043372ad806f26de58ce3f69c45341e887abd2777d5bcb5303a46e61a21dcf05440bad61305fcd322945dbd3b30c417b1bd707db907420439414731f79e2df293e670573179ebf1c834a78595b5f062ed3f278fe4b7cf1ac3a3f685a86cf3b2742e3d3b150751fd83ed16884240419171ddb90c2868e90f7cbd213717ef90fa9aeb05736977d40a9508"},
[35]={24,"67ba43d493e62a8fad5de319e6d4cb05496c2b66711b2d227a2801d82fb3f0e3ccc626a30c2c5eb54c8575062b695d2160724c016fb4b84a2cf30cf32f441a355d1e413cd741028285067812e0025e5a9fedaf8fa7bf94bf14b2322b606d739e7e72312be0d2097a44230f5988b4a50362d6660cd33bd2625ec22bfdd4cd897a055cacf87d82c635f0bf8e90ba2b3d163e719faade0949ade0dba69882c6c0613f4d70f723927f627a7c613db6046dde44f364818d58e510d28e231682da060f543ddc842bfbfd1709c384512d81ce8413f4726715f52a566cbaad2f59a8cc5582c214b1c95ecdd4fd756b7364c80dbf35d266879f699ff3a29faecf00daffb11ebf195dd0ff140e3d95468e51921f0c59f8407399745a20a18fb485b678bf6a72df7fb2050ee161d5edc58754fbb10cc201d42e18a971f9ab0f8c53190afbfc0da10f68a0f89f3f9bc8334d73bcc9fd"},
[36]={24,"67ba43d493e62a8fad5de319e6d4cb05d0bcbe898e46c9014f578e6caeea2337b85a227344771d4483059438896f68366d04cdafb251d9563da78600f88d40d71665a8a16a50f9ff95c83e4b703f6fb45ba8ee72db297c4fbcf1d949ce7880a53e81aa13aa80ef104059bbd85356691ee9cec317f97691321348d597ce30b9f7be8e7ee06ede831212e332853e0ef5f5aaea1b97aa12bfba32091402ff6b30cc46a5faa142bdb33113d052fc557f6d25d9c6170a19201d1faf5a07cb5ae07b6eff295f3be95325bd8943c978665921f79858549fb22241861e0d6134287632bfe74e436cfdae616d02b29dc8f5333e20dd727a4ec25cc5936d0e793c9dda3bbbbf5b4b0180cf30a7298ef00cb35e879f4d39fd4f838818c910c65861a7ab7340e5d5dbdf55a5e186d08a1c0a87b89b12586c50d9cc85656a0e15fbfc27ede12a650ab7e9012a4a2f0219b094de82cf81"},
[37]={23,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05177a84be025941f425f118c3f81b86de4fb3e7144e28dce79937c42d469db68980a954203c80766d5bfc76314678f4ee6376b8fd8f93ac9d7e24bb2dbde135fae143e4cb8e9d56c809b072e3cabd13ccf714cc5337d9802a1c4d7738abb3b3372da7e5f453b41bfd39b9e7b967711fff66a9707c4cb15b4c88cd88632a1fc8e0cb76de51b30fd13e5db53060526124daf0de87125c156150aa047049166cc35022427ad40e1ec54a17785868fb6143b13d1716f1ec4299d06d501b5352c8b072fcf12f89d8957df5f3593343c49c7ac8297e5a16b6076a92e9cd2e8c0ff0c7189a25a0fd76fc3072a74b0cb16eb3beaff24339e6a5d8a6dc873581dc39f227fbcd8dfbda1ac6ea6033eb64e17c75bea7657e38ab5fce98e39e82d11b8e0629cb5ebae35dbe84de435c4909bc611adb6e650ab7e9012a4a2f0219b094de82cf81"},
[38]={23,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6ee2636a3b705a2501588815a13c052923aee2b8467ecac240e7b561d77e965c883b6336d9673e9f11df80ae3c381b33ea56112e5330d98498b0edb7c3349bc75c461b3eec6cf9654c6fa0f449b5548ea1b33b3b74f2ab0952c85d870073ab568a6e753d059623715b7afd3fafadb40b2eedc7aa2598f0f920535df0b752312d17c3548b767afa11376c9b42dff04946486b3f529197e0d09854004315be4318d4a2b34d566a6e31d8247485012f2cb02f596cf97dcc421e3cc00f12a4711e88080a8886d9436afc4ca0e49a4ffe0804e4607f275394c692ec1b33ee914c710196a41c54797531e462f3605ee5b3b99d4c5df72229075a0fe11b9f75bc6ecc9d19f8de7fbbe657bc69ebabb2cc8fcf0338f47a9f1f76b6e79cfd477a2f26e584b05ebae35dbe84de435c4909bc611adb6e650ab7e9012a4a2f0219b094de82cf81"},
[39]={23,"67ba43d493e62a8fad5de319e6d4cb05a0be54575b3e5d421f7daacf0f8dc9168db80a357f1bc6d644000a8fb557535415ff99f223e3047b45630024e64ac3906597769f04fc51a373aec994d5e431f044a5da36f9bc3c2c81747ca9b27992e09f881802995594bb7114fe3e3268111f9c9c6cb19c2cdf011cf05da402467e746e0177e0a7e7968bf97af4c94587d1aa076f31ec6359b27227ad54755b656cbd68d977bce88a344f29fba0ca5e7eb499c7377c9759f2eac14ec7d816958a1018053bf4af471b95861d25bcd0dab6efa70685bcab0bb762e413e779c664d02e9e4ff38532b7ceed1a54e9c6619380b9c0b092adbacd2e1fcd608346f962fb5a42bcf753c9c5051c4a7367d3320297d9488ac1d4ec003ffc41eecac6703f622e91e726c7bccbb59c77fa2f130c8fa31fa24ed966d779a28f8fd27e3368473f4f9a5ebae35dbe84de435c4909bc611adb6e650ab7e9012a4a2f0219b094de82cf81"},
[40]={23,"67ba43d493e62a8fad5de319e6d4cb05e603550b22520dab25b04d780e4771f202ef5f92ee74a1edeeb8ea2cb3e27edb385a73ac7d827de257a9334a9f7ccafbd6f5f781581ba0e17bb6c2edb7ed5e6e28624fd8a2df2d58c67b8eac346ed5e600f84f572f1d536ab102e7cfa310f57b668b9d90ecf7760da965de1f8947072ea1860c21b0f0535bb0d0325f9d7b73ee6018aedc58020a0eaa7ebb94df49c33431b08ca5b1be79cf01a1f23e64265301c61e4b621bac96862dfb9d8fe0737a9abe5fdd47915d535c1a0ff4f6679c068f654203019cb64e274d6f43f0ffdfd665dc03256f3397ed0cdfd85a897278a5110fa82916be636de3c5d3e2ae63c581c30b2519d805ca72cdcc1b6c127b62b937bbeb80a6cf79498e9579aa35f5fe37c50c874d63a61f983334e38ca6e046513891bd8ab4af90d0f5bdd95f2634418aed88429cc3fb698bc91b20c68153077edd741743cfbb0e24fdaf5216b6a9d95ed8"},
[41]={23,"e6c251c97380dfa7355de02443d9073a09c208ef97f9cc94d8a060f7d0a4ce87b79c5f3c30aca230d5656dc59f5d9d491587b8eb65bd5ddd29a8a24735b33b15a42d6f3f5e1adca8fa464f2ddbfd44d796d2adf61613d29dbbba8a279862544a83a7fa9242a98ea405ec762128be64c702aea8ecdeb22e80661ba6a2aa51d10ea4c33a1e91023fe18945ea162acce0038568fb7bf3c17e5263878aafb571a0c3a7903d781424b4115d70517d76c8b06219c968eb768420fb47ec9d347dfebff8de568740285919deb973f1200d9b8163126cc33196a08d393081fd1c6ceb8f07f5c59dfcf79f6da8722a3c0e0c5bdd308b46a5aa7e9dba96d9feab2e81257b8f12a21c5471b17840aa591a309ba091aa263e983b6c77ef2761ce43e7eb5a1c8beec3af003b8b85f27b360b8be958c731650ab7e9012a4a2f0219b094de82cf81"},
[42]={23,"9abfec485ab18341bb0131446ab966842c75b43cdac5b1c62e1b0caa184de366fd986415b953081c041bc30b445b0c0b401d475d0975e5fcc5d0249ace4c845178d6f9f973a1ba75d374b19926ea4f2611a83e74258a6826822de653c6c359de235f71ccf0267e96618b8656eacfe85120ece2d3908917d9fc2f4d38cbccc8effb9b9dc36be004fe0ca2e2b181c33828190c15f6dd7b4b1c88bd7af39f07129741e095f42da294800e6216039ef258233df55112aea4a86d57b7237f1335bd5dbad7dcc58a7932501c50d237bc764ccf40ac0b0d871da153564537c1edf3d51ce623113b39a21ff49fc5a5206633625e4b37da9941f418abb4fc11bd57693b08da22e9a7a4d144c6f7860d39dc10dc8bdc079eee5d288022c5ec71f5490ee5cb2a28b33aaf234fbc8a84e6e7eaa7421df27e8519d945f2a082aad17f4cfe39ea"},
[43]={23,"afd2330b04e71ddacae572623c493746aa7476683db9459c98cfa4c546350baf2ad9473f4ab59121d3e5a45e77a65f6508b9f07887812c4515af337d55b3ca0d2bc65ef8b1b1da3c29e894d64d9c2082758972c91230bb2f0b8cc0ba55316572800d7ea9713ad68c4a2ebbc044a3145f43dfa5ee3db131a97536e981eaea62af2b793e304498dd0c7db41223b49ddbef86e6f137c59bf96a0c1b4527be08c7450402895e1f04cac5b1f23a6f89c3b608ee6966ef56d2fdf5cef5471d2ee5cefb90edcd40dcaf5310871a6e6f4d7caf10528924c66e482b317625940c266ce59e36ee4c37121f82d58cca637b5b6d442bbf84931cefb1b48114c691cfac5c48d11e584ec9895aa03d9960dcd8929688a9eb85130aac93245949a1aa296c36ca445d428aa425c5280463619fa5c399b1f4ae73993a6d728100df4ff571574d0a48"},
[44]={23,"11a49e1022d2cd6937713ddd305eb23a83d02bbe8eb72da841d8aa5079420d7bde4df323137318fb23a464750e73893ef79ef292eb938f8defdaa124aa13913c23418276e53134b7b2b968b0408256489cda25c87ce3fd1514e99693458ce6183424e1b6271c360a6770d57915b10e2d2fe032f9ea36a056f8e24b138e9f751f7b11ea37e9c8bca5e92d9cc83779fcf3ea1013b7f5f7fb99606f5efb6d74d5506d8cf07c890fed3332627f09e32b2bf81d42a6b6f7f2fe800280c0b9afc2d0be3727280169fe717a157b97ef5eaae237693e66810dc08e860be128426ef20a8dd40af88df23f873e6acd303571f2fda01eadb0d63b9bdc34d93a88ec773959a4637b4be76fd54c0a1d0436aa84ccee63ed8542e3d154a5cb38452a510e1367c54ef009c63b1fe91d77d4b21e00e507c23121f8e39256b14293db83f6ce108153e313422cfc3b43b7acc143a12075f0c7"},
[45]={23,"6444ce6a56b7eb9aeec9f0737a4680ead0dc7fe89c0c329c7339b7e8cc894cb3aba54fe6b2c8a5607ce721de677064a377aa4d71850516ed41475f679f6a3c34c1563e20b84a0e554c753de1a162b14e2c22593a949b694e16135e787de5380556f2e496c42e7c1009071cf3a67b1ca8f67481e846500e511a7057f6303706457099f902a75e393a8899cb15967be363dc098f8399ed231edf628282fb68c885c9e1251463a71809bbfb7a41dec677f2223581f57c65a374343d6a6cd4d160d4afe54944162c26b972bb0724534da3004c9100254c80a93bee583a325b064a9a540f0cd6e87a391a88f2baec14419568b04419884011eb47758766580d54b7a6db8bd9a2a550e53c4890f9d23ff157c60b387bbf512374417e212b306d51fdae69bb56bd0158736e684485bf29e402710c6b012eb602f14a70ad6063406715f0fd28bdb96eb06c8cd4c52b056cb82c49"},
[46]={25,"28a04977f82547c0085a7c1fb1230e1b62a38628cc174744d9ff1a3f31830d1343977decf05f0ad3b7ade4ec2bae2abb8bc3961a15c3349d55d06dc15450f012fcb3a76a55e9f17b330f3311ef8e322609fe9eb7e7f0a4bb98f0d365338f2a8a1d3f3026c20b98b10747a0e2dca07de84f1ccf5ce7d3645c23851e4dafa327f473fbb66965a22054aad5ff89886e546c9eeaa85b0c2cccd9eab2bc0d0fe47d5cac7cbc16c8aaf57b9004fb2c6b35b5c27553356384fb68ef5a74e25888bc7fa82e45600e78d38b6dee6ac09ba6c5ad1936df66c67dfd0508d40d2223c838839d14142eaaf9c416d75dcb5f295adf01c8d1cad68f12084f8f9a4969aed2f93ecd58f8379d5afe6e6b8555c947b63d4c9486e5ec9d65a2c5479ebbc4a59cde58ec01daa4b22c36a5f976dc8037cabbc2a8"},
[47]={25,"67ba43d493e62a8fad5de319e6d4cb05507fe1ed384fce5ad0df8c2d9e8f6d5a9a41e641f665ee387854915748ce1c5188dd5227c63620d4c701823e1eee04c820de8534e8f46774760b11517ba6e18560f673548a056ee09b29d1ea36c0272972865936371536dfba87e203ef308544d8ba0f9740870d3e54682dde1cb12163fc8677631c3afb49befb7d7530c73a19643e9a60951d206c9f5614e04941370cb303d0dafffa4a68d591b5785266bbd1a6c861e1f74ed5d329528f449796fbb4ad082c8a47478002651233e93db8f67a6a7c8f05e193ead80536c708fca0f540b17e9fc6ba9e5e1108b7b319f1b36269969b1a523fed934346b3cf266d7f423b58c9915f0e9fd66b54993f2c632764cb07e932ae033081d8d6a290451a265cfdd38b42dbff516743e5916254edf22e67"},
[48]={25,"67ba43d493e62a8fad5de319e6d4cb05db32642c74224a3a704ae0e4f63a43312b078a3cfaea8d8e9c8ddf2d7329619ee944506992bcf63404cc2864e51f0b9392edeb8bd9b208f8ccf8fffb5dc2e27b0e4e768cab1ab579bbf1b3fd9b58c05d8113114ea64ba173b527c20f8ae24ef9507d416760f6d168b898e8ec9635882bc95c7238432a055d0577da62e2ffca08685e6633d94620acf5605ebaaa939101f7b4bcaacdcbb6073598bcf4b47247b53e04e376a2c618dad0e9e73bdc7260896e84779212941747d382c55d5d3dee3b55b039cf5268169c58a22c7a8f16106e91c12e9034fa0acf23969e54a929cd06a07370dc921d8a04a35a41a6e1fc78c4f05c431ff5abc89bf6d7cec2099b152474b6925097738a7ecf74ccce3b2a7ae40ab219164d0ed5bbc3c7eb1acf975e4c"},
[49]={25,"67ba43d493e62a8fad5de319e6d4cb05fa50d6a2c51d24a32d2fa3821b97a561632b6810f11ca594217bd7ebae2a2fdf5efb4682d2043beb6b9032d5252ab2d7dc42b60a7de77bd5461ea36d71510cdcf198fc5a560f11ea4b1759003584d7c9f92f1c4e9d80ae8d997eee89946cd22af560973996a76e06dd8dd100aa6e4c42190c548e63e11a71ac9719f0d9322f9b91a701c1ac2500cd4cbb5be1efa73d384907cd10d1f63ee7166c1c1e857d7501176174c509b3ea28d3f284faa44b2aeef89efc650aa9a20cd12cea0747b33ab6cfa252f4db12a47489014b489f7c8e6be80200a8eb7b71efec6544edcd04f3aa971b636f29632b7456150778878abb62ac1b5f9de1c1aa0c9a09f95c40b8385c0017ac4e2b338e4bc365ad46c410adb984d7363f8556f23d61458a6ee75b9227"},
[50]={25,"67ba43d493e62a8fad5de319e6d4cb05630619b4b2a4c485deebc5827985c7b8994a0bb0695abe553f740258af13171af8b8a5b65bf41d4736f0aa030005f21529e0decaa98d4cee97d65c372b7b37a754344d7109165ec04edbf710b5bbc7e346b2305c56da341f875b3668ad966e0e62104a9ce514f787dac29dd2edf2eb005ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6eb71fb1634336e0a4594bbd591953d0d87414e6f887323b76ce47622d38434e1515123c68445a08370d457ba2575d0062025235cd7999964706d2a4dea5ba4ef5267802ed97e07b21a66d7902b86bae53317c4636198556157c09837bc88016530da4701ebbba1aea1b3c8a15c315b957e5d4b08d5f0e5eb86efa9dacb03585ed"},
[51]={25,"67ba43d493e62a8fad5de319e6d4cb05ffaf6e99cc07bf5e4dd492f98834d3aa510dbf180cb9d8a5cd94d66341addcbd2d83bb43750ba817912b28300e1ec3fa73f8b3856c40271dcbe104c14aa920e88d7ed8ec5cf2104a44b05d7146c2e3b1ee17f71dd88de13cb02b129abcfa721fe36438c012d2058488a85787595f596f5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e00061f89d7fb8e6ef7e9e195e5a20261de4a2f0fc8dc6672bbd6a212c5aa3e58dab91c3dae5a723436bbf2ef521a6063ccae0e0b01b67ac9b57eb68d84a6b74486a6923868c11dbb8ea8241d27f6b557efd83e912cfb7cd2f5206b5dba0886baee499c04fa74026e725b0b74e520304ab38749b68ad52c7a240b8f2d93a96943"},
[52]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6edc5113139e8be97596bb96b5762c42b6203cafbb079ab28aa4fc415edf6855dfcc526ccc048ffbd247932477837d572497a9b28c303df6e4127a5da912c6c8b0c59294eb43b3fd1b9e805d1ae7dc79065ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e3b704ed73ab54a476d1a8c018ca8ca865ebae35dbe84de435c4909bc611adb6e0d122b137fd7c9d4a96a421e4dd82a807a4ac554917c231f00bce6d9c2b2506467ba43d493e62a8fad5de319e6d4cb05"},
[53]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6ec203024f94c111555cdd050f1bfc54f22a54993536e7cfa08aa29e12f54ab2c167ba43d493e62a8fad5de319e6d4cb05"},
[54]={25,"67ba43d493e62a8fad5de319e6d4cb055ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e5ebae35dbe84de435c4909bc611adb6e73a3facc9ac4d34c155eec9818cb2908f58e572bc806c6d4d457af2794d2378867ba43d493e62a8fad5de319e6d4cb05"},
[55]={25,"67ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb0567ba43d493e62a8fad5de319e6d4cb05"},
},
[571]={
[9]={11,"9802902870532e528e1b308a81d558c3d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fedc74a55375e9eae10fbb42383c81b0fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f1f4500a9c60e52ec24f99eac4d17158bd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a55aaa05407a4fa1407042693af8d9a584f51234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a55d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f395770c18a89ca64327544a796fbb876"},
[10]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a5551234e15d5fe742353c75bd84ee86a55d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[11]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a550faa269c3416c979090fc75138770afdd398ca8ab437e15b7f2ca16107764eee0346d8e7e44c8ca70abdbd943b9a1555d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[12]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a55d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fdd70d6ef5a5bd987868a4fcbc949129788ee9463df96c5ac0e9cc0e44672b18dc7299f73ce3a8e1e46c439e4b01154792562783080cfc4e0eb14aaff517021ffb0a0003c039b1982659c487fdf0a6eae9714af07891541ed0e930d53d47b80ead0ce609cc3c5fa5e8e435a451091b13caa36cf7f6debf520a17c287c1cbf84c5d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[13]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f7a2711f76af79596838c8870ba843c925feca41cb93b0e039da5ec0c776da285ae27e8c8b6afc14f77ff629716126680210a6746b1e8ecfe02a4af694869da6cbfbf3013a182511d929fdb4d41242b7540f09ee0fed173b616b9847624c5606a2cace3234ec5e9f7782d4d763b0f1484b1e8804786290587725faeda13df4708032e56d1e79d5374f93ce81dbba54b15dcfd88f5a3a621079c3c998dad131604b73cbb8e4fdf0f085a03f498a57f3350d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[14]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fe62e063922689decf4890c8bd49380ca75009807dbbe3358e685f40f5b1665cbffb5ff28acca9dffd0169f6969ef15809abd0b095dbfd515a49f41d16efcd086a63b73d2ccffca3062845a2931378d4c9c26c3193fbff7e44744dd7cbdb317e1966519d6f0fa54b04c03ce32869801545a4bf0d7cfdd00491470dfb1fca1227229309cec69a3456bed5793d1818da4645b2ec7be432cc1e4aeabd340178509673ea20268e461c31219b7695c39b6c4f4556c92d29983a419fcfee314b1c775679177ebb9b48bd77bf3971ab8aa9b2e89e6fd09aa3cac4ef9669e837b078f9cb8d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[15]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f5eb28208a347f25d22a6f9323f34dbfed922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f76092fcc86f8c6dc6486eae3c85aa2f44ddf8eb4af07866b32677d77d6db009c7cefb74805e40d50b359579c005ae6ad19648c11f91107c822bbda751fc1c8307456e93f473929a304296a7ce5f4a0f09356390c11d56104e3ecfe31211ac26ca043a71d88c5348626942f8a579e310471761a313120027a77f90c25fa0fb95695db91c7195c92a704107efc373c650c1f9deae141b36796b883c99af6a2923f01a7a7fb14cbcfacc45233071d95fa5be5bdb267d7ff950cad2e86c50c5b2ae48bdef760cbd2026766dc8e72609d923ff7503a16ea07b463f0384c5ead9ffd5511905e85b4e76730919226852916af97faf91253d81900b12ef3da0ad9eea8c4d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[16]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f1b301908b16585513fbc9f8dd666b11a9a8e9c042c28bb778f44478a65d8a2d1c8c3fbf6d511de21aeb04e57f6eb8050a49ca4cc2091e5edd5fb9282b5f2093ee03c3ce1dd689ea44cbdf624c04e6fbcde1d2970f6eb5776a6d9d2b3c1f01025c013f34dbee62c1e61793f94f1169e4a8f6d2c2714011bbfd4498bfdf4144049d6bbd3699738f10cd3086fcedfcaf7357ea00127e58de652d02c171b4dfcbf068f97928fb8a176e079091fc24e7361c6345890f794ef9dd9bd5203ac18a59619fc18a5d8fe99f7d2584c19f35863eef7090ef5716e45b4af898ade3a6ce1c19f6525c45e524f7d76b101f17812856443cf6a81c880b9543cd688e60849e665102beb62e0993baa1888b778a91fc131e0a129581feb09f8b064d36a3dbea55e93d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f38552f26faa98fe15db233fb396aac28"},
[17]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fb39b72724ada4230d4f9a1a9957f60dd01fdf54da6da6fae72c99981e3375cee096be21bc3fb196aefe140cab0c19d8fc3f7d12f4a9ca360b8f78d4ef4e84db4928b7875976dc9e46941b8385b74be6ce9cf55fbc953d18a6b969b81ae7ce300626e3e38cd4a59790b8133a2ca3513fb94cd52759d7f75533182e62f83c380543b9f3eb7be6a0e482f6508cd4ed7cc798c261fedd2159d876ca9fa83144927e27661020b0486a3e1c02efee6085c20148cf04fce1b14b24409be9191b266f35d6deef485b19e88875a7886c1c017156ea88af0ea376e10ea23d14e35df0496f47c15a335126a4e453d352bd466864a51aa5f97407a73b42009e33809e704e628f15b3b1aa5959dfea5dc4692399401c3945eae74887e5f8067f7f2f18d07e448457818fe5fde69035a18357cdcbb8f912c09ce5da0b6a06510b347b526d42010d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[18]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fef4e9a1371145acb380fa2fbf24d21b75eb453ee6799a7e5e50517e0ee54b0dae3ff71b909e668ee0fbd746d7376e5e079d75220dec36862c9acff9667ba83ef8df01d2bbba463b34aca744526df85dfda0beb970607067efabd4094ae264702b254fa44ceedfa5eb71199f5ff7d173302369b3e8024f9808f83c1e370d51e617a875f0448ae53fc0c1a339abab7923a7ed8bf963c9bf1220c5cd2f79c8e8ddceae10cb1be63aadfc7c148b1504f5c9625e43fbfc4d6c1b782eb3adf0a13be4f927f984ed07d03fa3c0d8ea7a25e1a14a7daaef2080c4105b31138bfda4485d591ae508101e2c0897d66ee8819a34dfdd2e01357bffab28546a188605e79cff0d169ea10ecaa019e35d6eaafafc897f1e7a5df01c2aff584077d5c651e63689ced9759062107eee311380aea263b9899f4d82a1f52f710558a43e2dbc1626e70c6d090a676ca1e365e8cfc510300d1d2135d9635ab361aa125f55b22217b80afd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[19]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f6a64ea7b83dcaffa9cc2545d0c266612f84f4881e347e9defe6243482644bf0dc1606e73d680a0da7fd43f08c4d8f9eb45dd69d6f42f7490db75281a7e170c6e5b558b5df10113710576b2db43432ec2c56f568c649840b3716ceddbd31d7ed4b2ccd9c6f8a5b6bd297e2497f0fd602887bdc6b7b07cb2f3260ac3b4c1c9f97b8e7b487d77e482cf3828f8e68434ef1f74a39d47f06493f6319c117ab3943924da71fe2a15cf73c63a30ed055aa1266083c7f3a14b14db54c6bc72fc98fe4aed11e3dcc6b42a72ef0688d06cc32f2e17cdda90f7598d8eaa43c2ef64449ccc934c542f6b13feff3e50657b00347ef43a54895ce16e55795cab62a33e4e8c85e05954ca81a7f53672ac0f7062f705c4c5f4ae0bcad72211399f9cf818bbc77f0e424092168913620061488c799617026910894bd494656ce668d40429719c8d90da79f450b01e6de33d982b97238879ef81035b58b9161dcb055197d34419ce122dc2ed2cd6da1e8a69b695def547f5c5d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[20]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a55d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fecd235ba6f9b53a3fcfa84d45ba776259809cbcdead73dfd7de196bc2ba9539fc624103a6d91d93e768e86df3efc1ddf4f4be133becc2e0a174634b1617f2e79c33f8fafbc5baa8e7fa758e986487881a71b5be44a185a859a60f400ce315782267d2ad87d7580b0f0a4d466312ad53622bca75e3fbfb45cb6686f8ec44cd3a14a8d0fa05af45025bf2922dcc08fee98cb9e2416ace2da030908ed2a1b663839f17820283db2d8539d230ced1fddd17572c37e82cd79e59c7d4980d13469145b5d16d835cbc4c43bdc681120df84a38f03e6aac1c314388ecfcff01d78f364dd03985f2b135d9ac73ae3bacf64717635cf1d6560b3949d99d0a599c761777305f0ba007aa3a4670732307e9e0e3136ffb6daa2f47e545375296cd3849de3b424e8fd44ed3a7cce06dd33b740b756cefe11cb359879eb0af149e60bf8f0af5199e43042560fef489fe46e1382a0e027d291224335ec63968b17d5ab5da99ae891c2b6448eae1a0910a80f6ecc0dddf3e7d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[21]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a55d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f28e489674b82f139174ba176b991ec72b9b59c508619c9f40d61a96621336d7aa6e9f6a438d84027e52589b7fbeaef2a752be70303c5f3067fd46e90589ad0e11670eccfe43164dc2adc99b994fba89fdb045e3bab0ca79917cb91de283568d1b9030e51666c15af801ffe4d70c0463802c449a55bacfa06354f99fd16f45283d50320e9726217593f9463a017ec3743c6d42f932237470626d9b130213588de23fb8e942902c9109f82e0fc0224b3c702753ca37edefda6dcd7b5ba58af05ccf53c245762d896d3b698ee066af732ae8ae5701eb05e38e5a86ebb804cd77dbd19ccc53ab2d721bade2b3f2a783834c0712fe5edaadbf96b66511a763810fb2cda0283e9ac72584a2cd9216e49ece638bb0d2985fcbccb7bda800836ef05a22bbbd04e84bde2237a9c0487e04ca12216b6765e01dceb542e66ab570b4b10e039d7a720203864ed9836773b8cc38b5cf500375709787253be838a269b4b41b8d0552a5c0e884613c84422c0f11bd47aa99c80d1544031d3b1295ed4ec974735bad922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[22]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a55d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f70765205b207fac3f22c7d2f860f53c86bd27b982b35c0a63baa57ab41bfadcbd7c598ddb3028069968e345ae7cfdd792d5116fe6ed42705ad913842ac8c2b4d287b62211e28543e5a1d4eae4038d249c6772a1e56f07737b039f738182ef9631046390c01e05dc3a29bd47be42f27e570b159a23b5d3680c21fd174d5ed4480a1a1624ce9ca6267c36861d9df9bdddcbf8b14c8572b2335f0551d08fd74d016aa08fbfbbd75b54e4f22a0fdf572ca823ff56030ff76270e858dbbf2bf889cea1036937582b9945078fe6188869504bfc1b01bca35e0cf9c1ccc99ad5210d49a30072cd2f7254167bf4b20dc7f6bb6e1da2ae05add74c73a514ed6ef600a3cd4b6174fc40546d3523bf3ef2cb6a8faebb8eefe87d2a3a447d890b15f5c40bf46dfd62973196673a4df9a3cb41b922f596a77408be011949b8290d135ebb6248e00df4cea8c05b8dbfd8196dee6834813394f3496f48a211d5d82d1dcc6873bb8193b33cabdb92498b041252217be9c6de905212a532fc1998156e4923c658c2b450c1cf710e7d2f1dc81b913d7af42a7d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[23]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a55fbc0c617b3728dc3336715d49bb6a969cf44771fc416c1124ddee53ae45ea14751bff1bdce239bbb7902bdda132253f452a9ec259ecf20de06ae2c84ab527c819d04af1efd03bf6ed6c7af9cc6112fda7916d98044b1df83f1d2acdbfc14fabf7e7311a3fc1b6727dcf02c226459bd8c4d72d762c3dacf0aae39dc86f4736b66b4866b6cdfab7f5f3742c9f202343a140eb0d2efb214367a5375231cfb8f87fe267587b8412eb2f5862ffbe1e3f796e20ebc568014d4080db3ddc11a681f23fce92079fcabe881b621ca6a38ce795b9b27237692d79aabaf4aa66df08826c7d3d25a3f1f1507d66adf675710749198e4773988245e5d3866b2cb808c80b83a92099cdc63bf5c34cfb3d394526fe805e9b89c743dea7554e19c19a4ead24f6108dd9e1cd0c0a25c3457dd34daeee42985aa72c4a1c0bb64c2839f295e1f835e866ea831ac1e56eb03a26343f6b0a1557c160f08d87614671d1326fd8f4ac6df60d7b89552c41bcbe7dcc6556ac986334b3a631b4e2b2985a846dbc81d98193bda88e45a6443b41a212f80246c954593fb3d70290278bf41d1f4d6cc7e15e4c45a2c18313f4f58b5f37affc5cb845535674e8a42b00f0dc514b950e5449b788818d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[24]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f51234e15d5fe742353c75bd84ee86a55716ab444822651b5736f9a9241ce360fe445f101fd35c8c659e1201803ca23668450ad2ed726f660c0509613f336b8df662088203a6e96051e24c0e977493da0561f4484f284757c6a94ccad1303a26d6d57410f529799d92da172c6082017697680a25c16e035ebb37d68b543cd31697d253ee6a21189179ca20b8d7de9986cb495ac202c9d1b591c1ee7fcd6d78b587dffe6996e34eb5ef9b11334901b4d25d0ce3a947331968433176117d040e44e4ba7377458db24ab6f84ac0d210c60c6eb0b4ba55d6937bdcea3246e0ae8e06872fc053682c99434347c932850baead5fb93217accc0b97d68ee48e11d9daacdcf322257929908550d3bf340124d9b7f4db6f88e38afc5a077e708285cc8b9bcb4200f319b13cd9bf53814ccdb8f586985c57269ef3c2fde96dc0ff8e001cb1e4ed4aabef7238297bfa4524be44343b552d9987519af4fb84fca7bc6d7446f8a2c2066bd8d132c67d3b1e7122b9f061d77a5a5b141faea2d4f2a5c8934d6ca684051e371f6392f41cc56b2474e779aa391f62b1997d54dd35b4c2b0ba65ac1a30f9b5643c039d91105a9d3e4cd691c3e380ef90e2a6e3ad69916b5116a1de7fad922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[25]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f291d340083a196f957a3eedec73c150664895d34ef839339fe16d18c6d2c985991b19cbe7ebfcf5940c1861a3c24a5a8e3a55a03404a80f29928e8580db19582f834adab451e875dbd11acdd7ee69e30cfb0cbdf9ad6adbde0ff3d3908eb1f81cf804b95cd020467f8b3444832d2be34b17d23b9f69f5d3540fea47ae8a21632531b3e429c6b91014a7098d1f41a0bec9e33f2267c36b050c5470419d9e9d400f6427debd6022df7a94c561631bae755c85a31f2877a821b0331e347ebc2244aa39438f6a1b6249bbfcd337f12dbaa6fd99b53e1968433ae393e3fdacbc1be76ce43ca30b1c88e299ccbe0af09f17090a7190be1c6a866aec2791eb641345fcaa10aae8b5a95753a9720a68326b7d67deb872739127e589489380c8e45f93a413d2fac557b63d890db0711b796fb7638b43dbb198582ecafd397d0b6a7b613bf714ca644a0a043d2c45c801e65742e8441e760a006d5b099fd870764c1a0344b355286d40b604de93a1592cabba126a7c06361e4ce614317140c7e2c50b8a89760656f7e592c6dec3cf307fe167b75f7b786fcf27e06278fa73585aad86854a267e67bf99f1c5ddeec2956f75a4902fdcacde50ef6b895800f3522fb5594b6309670f41a4acd2b853f7db93991f0d2cbd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[26]={11,"4d3b38f904930e2d5ebb6f341684b3e1d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f07cb324c04b0bd02190422f28430fa84afcbeff331c034f87df3db3f66758e26f470f47438e8721163d67872c862cb4c1ff1bb16d6e83d9e2cdcd1f21174f80282c918ebe625f836ea3cdb88bdc00baf6bb5a55c885a2781c50da0241894ffa627b373c9e03811d18ae61ed34b197859f17e6ee3ddbb16798f656ce4d464cef28fd85602abc7bf9966b3651b304e97676c9d71be7683074ffbae1c50be020b896e2e0168a3d429fef43d6b7f6d3ba953ce2c837f68d424ab3f7dfb3df0e39ac356a68a742c4bf3dad28cf24927b6212085403a353bf089dcacba13a0a4e66479abebaff028332e284f431914496c7db76bb5e54336eb6b2dc6851dc438a4438eb1871b2117c80a491696381a263f9f8826c18ec9ffc77de491853fdb6ed92a417b9395665850d3091afbab586e3f570e6d0ea476abf5835bda9dc8f1aa9340e1db642d661345b2b25ef1f00d90927ee6d352980911c59d6a65b36f78583293127a2f7ba01f9bebfd45cca92d76c31add169b198d4930bce97e2200a41a81f28246d5627fb2ebe98382af547b061ccf9a6ef544f9dd0d571714b7f3ac5753687ae5a3735645b78796e59bbf6868ead449af7b1f9878bc9bccfede792f1a3ddb5cd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[27]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4ff16f7d7e3302cc4e5019807b6e52530022d586cded70f431664dec2815a411cba9188f9c7c45c02c5a9b224d02ca3915e49669436a40eae6ca7fb9d4a13b99da4c96378a71bf1ded26267161f2814c636b93526879da51ce23b0cb6a15ea5799b02cdbee3e73680246ba429685297636a57a0ef0389dc031c120486df6296dac3576928f5826f1dac91d8d435d479783c72e17512560bee9397bdec1483703e1fd5f87929c70698c0b60b82eb7781be2f181c304cee6d430db98ce8759ce42c28f041d54fca1e0fd1b5523a6c003472bad4dc257e3687ac022d04964ac5de7f69b76d6e2bf7af908612779ba29e648163d363f403e8db9697e3f558086ba3eebbbd67be5a48727cc715f883a5f4bf189eceb302247c77e4bdd9e16cc120671a71fedfde62b0b4ab9d87bb83abb2bd348340265f79055e13e7eff660ad6d3d44d11075164223e4102f2a008e599c6431e452489442c86fa293e3cc56fcf9e937b06c34294ce3293a65158d91150fc6ebf0e0fccc7f00b49a1533775d8a5b7c4cc41666af8b12fc7a7ef459b8050f33881cdb264915d06566bba43d38909be4c370b5faf1bf57ce70da49318181da39af9d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f56de9bdd39314a1ac30b575d8dfe5fd6"},
[28]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f478ecb001a3017610fd0ad5d5a6ba392056ec89f0491872bfbc739176b6971e6107e5168fd334f7861a726d323e395df62229d97eecca0da26e24e8a6c17a796971e7d5e17f83f934f4f2616372725e95e7b8ae90a19b3f2f22bcea681557679d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f77b57a55a09a3e5e9c0e712ecba98857d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4ffdf9795638ef463a31ef8afcf590f65ffa7841126b9408c97b7bdced8f9044abd922f6d7681bc0683c69d44591a0db4f46cbee94f117128fcbdea1c88d74b7bdbc4cc55ec61b345d4c87459f15253fee34ab737892794221a22f6cb81dca7bf061aa6c9870e1b6158732f3a540c31f9e808e358ba77901b45969a2c4f1a3d9084f2226d18e8cc13b30e73e327570c8a9ec99f0bf2fb7f1a712f5bb16671694e569235aa5d15aa34f1a6cc79b90e6877c62c16543ccbe5a9b0ae1872b99d9c7aaf802b6459b6ffdb20cb26a4aca1f824bf4d7ae6e135c291d5d9fd7f85b58f8cad922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[29]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f4f078f441c96da9aa216cdb46194ab7de297c450f5e5210b606d22c757b34071e3593648aac82baecf236ea9c9bc2716d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fbf663ce365473eba2d1a242d7626ac1697d99c06f724ace34aff51b3abd793d9db2cadb81b4208beeb60128fea8bc8c112298ff7dbb8327bed450a1247d3a3203e925b087b653e049cfa26fb036a55764c5eca9f2dd85c76a58135d7bccf2e0eb5c7dd072c88aaf06d45ffcd776319ffd5097ee16efe0298036d1508e933ac5d9d596a8a7549a7934de32a6c6b99a7c11bea76593990c6d202390bcd6c73c1d0d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[30]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4ffd570d8919c86feccb26b3dcbeb06ebd182716b3d4101145acb048463be65609d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fc583a4705f6a867eefc8fbebb593cb290ac9ef4a8eddffc8e1284828df5925606ce6514ac1c6b9340067e01017a450144f207d349e9e4a6529bc8b78c493d91699648eef7bc21ffe8a9bd708587c63ef64490313e9e1f665f20582552f40c1934a223b5ef485f86aca0557d144262e0d731c99c24c7f91f8b3d644f2089fe0b9adc016998bb47772b71d0e57496e34820b5ad8dbe6f7b8368e9a97b023d414368e8c65dd2562216d2a8b03ff687d222fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[31]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f38d565030e6eccbd7cd6ff15e7e0b065f9635c1dbd69baf30625a6e70726e513c8a36ad317f86dfc1a07670620fd7bfed412d51da9b7a32152d69b3cf10cb86d8efd2806ac7a834631b48e1f6f60adf84280eed3600b649873018302b8082b386f3ac55606f36e9b0a239be0a1b0b035da56c41ba392872689d1cd2e10fa5a688b1a1e3a0b6313451966d7b88784f21804aa63eda675fd92e806a3c217bd6e8dd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[32]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f4237019c433cf42fc88d3cf9b3a190ecab706461189b54cd6ff94d16bee1d2ab529c6facb90915644c42e7358916d8216f5a4f0971cf33d8ec7aef7ae22558d73d30f9f907dc6b6511e986601cdc1d27fac6dfcfa034773dfe9432f746f050253d00329f6204b2faef545c98fad396d60e2978b3a45c53e55ed3be9604bd5491b7363569221d193f882830a19a227703d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[33]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f5887553c9709e729e7f203073f6e7b73c0c1375c85c6dcaac8bda6b9df910f6911eeca6ec0befa35dcd93adbaf19a857aac9cffa46faa2f1f4e3fd6189115ba5b10b6cde58138faf528faad424255609e0ffaebbcbc78cd380e19bf959e521e0d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[34]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[35]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f2078b67554da42fc17d719f4532b229c"},
[36]={11,"d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd5ab776bd4d3e3127a68a75f5dd94406d922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4fd922f6d7681bc0683c69d44591a0db4f070315ab3e2af9da7fa9212747ae4e23"},
[37]={11,"4c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd88bfedde5833ba5e8662c359c20a320b5421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd86f1d2f5f8de9e19dfd28a9235d2a8721421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd84c5b0c29cfa3cc311e744def037a73bb421bc7212944e75f6636ec4f69f5ddd8ebbd247d4e4af80284b60bd82daaeacb"},
},
}
local regions={
["Durotar"]={1,35.679687,28.609375,9.914062,6.609375},
["Mulgore"]={1,28.160156,32.511719,9.632812,6.421875},
["Barrens"]={1,27.082032,28.976563,18.999999,12.667969},
["Alterac"]={0,30.531250,29.187500,5.250000,3.500000},
["Arathi"]={0,33.625000,32.250000,6.750000,4.500000},
["Badlands"]={0,35.898437,43.042968,4.664062,3.109375},
["BlastedLands"]={0,34.328125,51.812499,6.281250,4.187501},
["Tirisfal"]={0,26.312500,24.804688,8.472656,5.648437},
["Silverpine"]={0,25.531250,28.875000,7.875000,5.250000},
["WesternPlaguelands"]={0,31.218750,25.687500,8.062500,5.375000},
["EasternPlaguelands"]={0,36.289062,25.054688,7.558594,5.039062},
["Hilsbrad"]={0,30.000000,31.250000,6.000000,4.000000},
["Hinterlands"]={0,34.953125,29.250000,7.218750,4.812500},
["DunMorogh"]={0,28.621094,39.269531,9.234375,6.156250},
["SearingGorge"]={0,32.605469,43.437500,4.183593,2.789062},
["BurningSteppes"]={0,32.500000,45.183593,5.492187,3.660157},
["Elwynn"]={0,29.121094,46.886718,6.507812,4.339843},
["DeadwindPass"]={0,33.562500,50.499999,4.687500,3.125001},
["Duskwood"]={0,30.437500,50.218749,5.062500,3.375000},
["LochModan"]={0,35.738281,40.414062,5.171875,3.449218},
["Redridge"]={0,34.945312,48.078125,4.070312,2.714843},
["Stranglethorn"]={0,27.835938,52.941406,11.964843,7.976561},
["SwampOfSorrows"]={0,36.167968,50.039062,4.300781,2.867188},
["Westfall"]={0,26.343750,49.625000,6.562500,4.374999},
["Wetlands"]={0,32.730469,36.027343,7.753906,5.167969},
["Teldrassil"]={1,24.847656,9.816406,9.546875,6.363281},
["Darkshore"]={1,26.484375,16.375001,12.281250,8.187500},
["Ashenvale"]={1,28.812500,23.238282,10.812499,7.207031},
["ThousandNeedles"]={1,32.812500,39.437500,8.249999,5.499999},
["StonetalonMountains"]={1,25.914063,26.531250,9.156250,6.105468},
["Desolace"]={1,24.062501,31.152344,8.429687,5.621094},
["Feralas"]={1,21.796875,36.437500,13.031250,8.687499},
["Dustwallow"]={1,33.828125,35.812500,9.843750,6.562500},
["Tanaris"]={1,32.410156,43.015625,12.937499,8.625000},
["Aszhara"]={1,38.144531,21.984375,9.507811,6.339844},
["Felwood"]={1,28.921875,18.625001,10.781249,7.187500},
["UngoroCrater"]={1,31.000000,43.187500,6.937500,4.625000},
["Moonglade"]={1,34.589844,16.078126,4.328125,2.886718},
["Silithus"]={1,27.242188,43.171876,6.531251,4.355468},
["Winterspring"]={1,32.593750,16.000001,13.312500,8.875000},
["Stormwind"]={0,28.769531,46.992187,3.257812,2.171874},
["Ogrimmar"]={1,38.901127,27.736480,2.629883,1.753906},
["Ironforge"]={0,33.337984,40.567327,1.482422,0.989258},
["ThunderBluff"]={1,31.031250,33.593750,1.957031,1.304687},
["Darnassis"]={1,26.490570,12.803157,1.984375,1.323243},
["Undercity"]={0,30.362764,28.478853,1.798828,1.200195},
["EversongWoods"]={530,40.414062,11.296876,9.234375,6.156249},
["Ghostlands"]={530,41.906249,16.500001,6.187500,4.124999},
["AzuremystIsle"]={530,51.687500,37.238281,7.632812,5.089843},
["Hellfire"]={530,21.613282,29.222656,9.683593,6.457031},
["Zangarmarsh"]={530,14.234375,28.371094,9.425782,6.285156},
["TheExodar"]={530,52.749438,38.768156,1.981445,1.321290},
["ShadowmoonValley"]={530,24.078125,35.652344,10.312500,6.874999},
["BladesEdgeMountains"]={530,15.414063,23.734376,10.171875,6.781249},
["BloodmystIsle"]={530,50.890625,33.421875,6.117186,4.078125},
["Nagrand"]={530,12.695313,31.921875,10.359375,6.906250},
["TerokkarForest"]={530,18.718751,33.875000,10.125000,6.750000},
["Netherstorm"]={530,21.718751,21.769531,10.453124,6.968750},
["SilvermoonCity"]={530,44.001406,12.961796,2.271485,1.512695},
["ShattrathCity"]={530,20.496390,34.763665,2.449219,1.632813},
["BoreanTundra"]={571,15.929688,22.816407,10.808593,7.207031},
["Dragonblight"]={571,25.199219,21.546875,10.515625,7.011719},
["GrizzlyHills"]={571,34.082031,21.656250,9.843750,6.562500},
["HowlingFjord"]={571,34.621094,26.156250,11.335937,7.558593},
["IcecrownGlacier"]={571,21.792969,14.324219,11.757812,7.839844},
["SholazarBasin"]={571,19.007813,18.335938,8.167969,5.445312},
["TheStormPeaks"]={571,28.546875,12.878907,13.335937,8.890624},
["ZulDrak"]={571,33.125000,17.621095,9.363281,6.242187},
["Sunwell"]={530,41.941406,6.558596,6.238281,4.160154},
["LakeWintergrasp"]={571,23.882813,21.281250,5.578125,3.718750},
["CrystalsongForest"]={571,29.292969,19.808594,5.105469,3.402343},
["HrothgarsLanding"]={571,26.753907,11.785156,6.894531,4.597657},
}
local instances={
{0,29.053306,32.433105,"Shadowfang Keep","ShadowfangKeep",7,false},
{0,30.409981,48.429460,"Stormwind Stockade","TheStockade",1,false},
{0,28.847842,53.014623,"Deadmines","TheDeadmines",2,false},
{1,36.142326,33.408371,"Wailing Caverns","WailingCaverns",1,false},
{1,35.112897,40.361467,"Razorfen Kraul","RazorfenKraul",1,false},
{1,30.596774,24.032899,"Blackfathom Deeps","BlackfathomDeeps",3,false},
{0,37.540620,43.362841,"Uldaman","Uldaman",2,false},
{0,30.253252,41.679991,"Gnomeregan","Gnomeregan",4,false},
{0,39.492440,51.068944,"Sunken Temple","TheTempleOfAtalHakkar",3,false},
{1,36.754759,40.742905,"Razorfen Downs","RazorfenDowns",1,false},
{0,33.521119,26.577059,"Scarlet Monastery","ScarletMonastery",4,false},
{1,37.421146,44.732331,"Zul'Farrak","ZulFarrak",-1,false},
{0,34.311953,46.104738,"Blackrock Spire","BlackrockSpire",7,false},
{0,33.741199,45.458928,"Blackrock Depths","BlackrockDepths",2,false},
{1,39.035790,40.912461,"Onyxia's Lair","OnyxiasLair",1,true},
{1,39.862837,48.407801,"Opening of the Dark Portal","CoTTheBlackMorass",-1,false},
{0,36.786057,29.609785,"Scholomance","Scholomance",4,false},
{0,34.296082,54.342612,"Zul'Gurub","ZulGurub",-1,true},
{0,38.334656,25.639406,"Stratholme","Stratholme",2,false},
{1,26.515667,34.686307,"Maraudon","Maraudon",2,false},
{1,40.293822,28.593583,"Ragefire Chasm","Ragefire",1,false},
{0,33.943809,46.082309,"Molten Core","MoltenCore",1,true},
{1,29.881243,39.327561,"Dire Maul","DireMaul",6,false},
{0,34.285000,46.368899,"Blackwing Lair","BlackwingLair",4,true},
{1,29.138064,47.214621,"Ruins of Ahn'Qiraj","RuinsofAhnQiraj",-1,true},
{1,29.137277,47.209483,"Ahn'Qiraj Temple","AhnQiraj",3,true},
{0,35.757622,52.832014,"Karazhan","Karazhan",17,true},
{-1,32.000000,32.000000,"Naxxramas","Naxxramas",6,true},
{1,39.841344,47.334702,"The Battle for Mount Hyjal","CoTMountHyjal",-1,true},
{530,26.254183,32.575172,"Hellfire Citadel: The Shattered Halls","TheShatteredHalls",1,false},
{530,26.090014,32.553911,"Hellfire Citadel: The Blood Furnace","TheBloodFurnace",1,false},
{530,26.247696,32.675093,"Hellfire Citadel: Ramparts","HellfireRamparts",1,false},
{530,26.175058,32.619188,"Magtheridon's Lair","MagtheridonsLair",1,true},
{530,19.034226,30.567089,"Coilfang: The Steamvault","TheSteamvault",2,false},
{530,19.309864,30.566322,"Coilfang: The Underbog","TheUnderbog",1,false},
{530,18.853763,30.608453,"Coilfang: The Slave Pens","TheSlavePens",1,false},
{530,19.127670,30.545401,"Coilfang: Serpentshrine Cavern","CoilfangReservoir",1,true},
{-1,32.000000,32.000000,"Tempest Keep","TempestKeep",1,true},
{-1,32.000000,32.000000,"Tempest Keep: The Arcatraz","TheArcatraz",3,false},
{-1,32.000000,32.000000,"Tempest Keep: The Botanica","TheBotanica",1,false},
{-1,32.000000,32.000000,"Tempest Keep: The Mechanar","TheMechanar",2,false},
{530,22.731570,38.826290,"Auchindoun: Shadow Labyrinth","ShadowLabyrinth",1,false},
{530,23.252014,38.303492,"Auchindoun: Sethekk Halls","SethekkHalls",2,false},
{530,22.732332,37.792843,"Auchindoun: Mana-Tombs","ManaTombs",1,false},
{530,22.331647,38.306450,"Auchindoun: Auchenai Crypts","AuchenaiCrypts",2,false},
{1,39.615329,47.580893,"The Escape From Durnholde","CoTHillsbradFoothills",-1,false},
{530,31.405074,38.833489,"Black Temple","BlackTemple",7,true},
{530,22.354717,25.389776,"Gruul's Lair","GruulsLair",1,true},
{530,46.980713,19.154336,"Zul'Aman","ZulAman",-1,true},
{571,41.128291,29.727951,"Utgarde Keep","UtgardeKeep",3,false},
{571,41.114288,29.689232,"Utgarde Pinnacle","UtgardePinnacle",2,false},
{571,18.902308,24.687639,"The Nexus","TheNexus",1,false},
{571,18.905113,24.751394,"The Oculus","Nexus80",4,false},
{530,44.702310,8.465445,"The Sunwell","SunwellPlateau",1,true},
{530,45.768303,7.846433,"Magister's Terrace","MagistersTerrace",2,false},
{1,40.357659,48.417663,"The Culling of Stratholme","CoTStratholme",2,false},
{571,33.812762,15.271638,"Halls of Stone","Ulduar77",1,false},
{571,35.793217,23.047657,"Drak'Tharon Keep","DrakTharonKeep",2,false},
{571,27.928859,25.114596,"Azjol-Nerub","AzjolNerub",3,false},
{571,34.600232,14.777960,"Halls of Lightning","HallsofLightning",2,false},
{571,34.090954,14.451179,"Ulduar","Ulduar",5,true},
{571,40.727945,19.421129,"Gundrak","Gundrak",1,false},
{571,31.066162,21.332207,"Violet Hold","VioletHold",1,false},
{571,31.511748,25.553463,"The Obsidian Sanctum","TheObsidianSanctum",1,true},
{571,18.904381,24.743785,"The Eye of Eternity","TheEyeofEternity",1,true},
{571,28.189880,25.172266,"Ahn'kahet: The Old Kingdom","Ahnkahet",2,false},
{571,26.674374,21.709767,"Vault of Archavon","VaultofArchavon",1,true},
{571,28.126377,21.168271,"Icecrown Citadel","IcecrownCitadel",8,true},
{571,28.243196,21.367266,"The Forge of Souls","TheForgeofSouls",1,false},
{571,30.619743,16.033839,"Trial of the Crusader","TheArgentColiseum",2,true},
{571,30.514587,15.928560,"Trial of the Champion","TheArgentColiseum",2,false},
{571,28.230742,21.514893,"Pit of Saron","PitofSaron",-1,false},
{571,28.300088,21.445859,"Halls of Reflection","HallsofReflection",1,false},
{-1,32.000000,32.000000,"The Ruby Sanctum","TheRubySanctum",-1,true},
{1,36.142326,33.408371,"Wailing Caverns Lite","WailingCavernsLite",1,false},
{0,30.409981,48.429460,"The Stockade","StockadeGenerous",1,false},
}
local floorSizes={
["TheNexus"]={[1]={1101.281,734.188}},
["CoTStratholme"]={[0]={1825.000,1216.667},[1]={1125.300,750.200}},
["Ahnkahet"]={[0]={972.917,647.917},[1]={972.418,648.279}},
["UtgardeKeep"]={[1]={734.581,489.722},[2]={481.081,320.720},[3]={736.581,491.055}},
["UtgardePinnacle"]={[0]={6550.000,4366.667},[1]={548.936,365.957},[2]={756.180,504.119}},
["HallsofLightning"]={[0]={3400.000,2266.667},[1]={566.235,377.490},[2]={708.237,472.160}},
["Ulduar77"]={[0]={3400.000,2266.667},[1]={920.196,613.466}},
["TheEyeofEternity"]={[0]={3400.000,2266.667},[1]={430.070,286.713}},
["Nexus80"]={[0]={2600.000,1733.333},[1]={514.707,343.139},[2]={664.707,443.139},[3]={514.707,343.139},[4]={294.701,196.464}},
["Ulduar"]={[0]={3287.500,2191.667},[1]={669.451,446.300},[2]={1328.461,885.640},[3]={910.500,607.000},[4]={1569.460,1046.300},[5]={619.469,412.980}},
["Gundrak"]={[0]={1143.750,762.500},[1]={905.033,603.350}},
["TheObsidianSanctum"]={[0]={1162.500,775.000}},
["VaultofArchavon"]={[0]={2600.000,1733.333},[1]={1398.255,932.170}},
["AzjolNerub"]={[0]={1072.917,714.583},[1]={752.974,501.983},[2]={292.974,195.316},[3]={367.500,245.000}},
["DrakTharonKeep"]={[0]={627.083,418.750},[1]={619.941,413.294},[2]={619.941,413.294}},
["Naxxramas"]={[0]={1856.250,1237.500},[1]={1093.830,729.220},[2]={1093.830,729.220},[3]={1200.000,800.000},[4]={1200.330,800.220},[5]={2069.810,1379.880},[6]={655.940,437.290}},
["VioletHold"]={[0]={383.333,256.250},[1]={256.229,170.820}},
["TheArgentColiseum"]={[0]={2600.000,1733.333},[1]={369.986,246.658},[2]={739.996,493.330}},
["TheForgeofSouls"]={[0]={11400.000,7600.000},[1]={1448.100,965.400}},
["PitofSaron"]={[0]={1533.333,1022.917}},
["HallsofReflection"]={[0]={13000.000,8666.667},[1]={879.020,586.020}},
["IcecrownCitadel"]={[0]={12200.000,8133.333},[1]={1355.470,903.647},[2]={1067.000,711.334},[3]={195.470,130.315},[4]={773.710,515.810},[5]={1148.740,765.820},[6]={373.710,249.130},[7]={293.260,195.507},[8]={247.930,165.288}},
["TheRubySanctum"]={[0]={752.083,502.083}},
["Ragefire"]={[1]={738.864,492.576}},
["ZulFarrak"]={[0]={1383.333,922.917}},
["TheTempleOfAtalHakkar"]={[1]={695.029,463.353},[2]={248.177,166.035},[3]={556.169,370.388}},
["BlackfathomDeeps"]={[1]={884.220,589.480},[2]={884.220,589.480},[3]={284.224,189.483}},
["TheStockade"]={[1]={378.153,252.102}},
["Gnomeregan"]={[1]={769.668,513.112},[2]={769.668,513.112},[3]={869.668,579.778},[4]={869.670,579.780}},
["Uldaman"]={[1]={893.668,595.779},[2]={492.570,328.380}},
["MoltenCore"]={[1]={1264.800,843.199}},
["ZulGurub"]={[0]={2120.833,1414.583}},
["DireMaul"]={[1]={1275.000,850.000},[2]={525.000,350.000},[3]={487.500,325.000},[4]={750.000,500.000},[5]={800.001,533.334},[6]={975.000,650.000}},
["BlackrockDepths"]={[1]={1407.061,938.041},[2]={1507.061,1004.707}},
["TheShatteredHalls"]={[1]={1063.747,709.165}},
["RuinsofAhnQiraj"]={[0]={2512.500,1675.000}},
["OnyxiasLair"]={[1]={483.118,322.079}},
["BlackrockSpire"]={[1]={886.839,591.226},[2]={886.839,591.226},[3]={886.839,591.226},[4]={886.839,591.226},[5]={886.839,591.226},[6]={886.839,591.226},[7]={886.839,591.226}},
["AuchenaiCrypts"]={[1]={742.540,495.027},[2]={817.540,545.027}},
["SethekkHalls"]={[1]={703.495,468.997},[2]={703.495,468.997}},
["ShadowLabyrinth"]={[1]={841.522,561.015}},
["TheBloodFurnace"]={[1]={1003.519,669.013}},
["TheUnderbog"]={[1]={894.920,596.613}},
["TheSteamvault"]={[1]={876.764,584.509},[2]={876.764,584.509}},
["TheSlavePens"]={[1]={890.058,593.372}},
["TheBotanica"]={[1]={757.402,504.935}},
["TheMechanar"]={[1]={676.238,450.825},[2]={676.238,450.825}},
["TheArcatraz"]={[1]={689.684,459.789},[2]={546.048,364.032},[3]={636.684,424.456}},
["ManaTombs"]={[1]={823.285,548.857}},
["CoTTheBlackMorass"]={[0]={1087.500,725.000}},
["CoTHillsbradFoothills"]={[0]={2331.250,1554.167}},
["WailingCaverns"]={[1]={936.475,624.316}},
["Maraudon"]={[1]={975.000,650.000},[2]={1637.500,1091.666}},
["BlackwingLair"]={[0]={3400.000,2266.667},[1]={499.428,332.950},[2]={649.427,432.950},[3]={649.427,432.950},[4]={649.427,432.950}},
["TheDeadmines"]={[0]={5000.000,3333.333},[1]={559.264,372.843},[2]={499.263,332.842}},
["RazorfenDowns"]={[0]={3400.000,2266.667},[1]={709.049,472.700}},
["RazorfenKraul"]={[0]={1800.000,1200.000},[1]={736.450,490.960}},
["ScarletMonastery"]={[0]={5000.000,3333.333},[1]={619.984,413.323},[2]={320.191,213.460},[3]={612.697,408.460},[4]={703.300,468.867}},
["Scholomance"]={[0]={1800.000,1200.000},[1]={320.049,213.365},[2]={440.049,293.366},[3]={410.078,273.386},[4]={531.042,354.028}},
["ShadowfangKeep"]={[0]={4200.000,2800.000},[1]={352.430,234.953},[2]={212.427,141.618},[3]={152.430,101.620},[4]={152.430,101.625},[5]={152.430,101.625},[6]={198.430,132.287},[7]={272.430,181.620}},
["Stratholme"]={[0]={3400.000,2266.667},[1]={705.720,470.480},[2]={1005.720,670.480}},
["AhnQiraj"]={[0]={1800.000,1200.000},[1]={2777.544,1851.696},[2]={977.560,651.707},[3]={577.560,385.040}},
["CoTMountHyjal"]={[0]={2500.000,1666.667}},
["GruulsLair"]={[1]={525.000,350.000}},
["MagtheridonsLair"]={[1]={556.000,370.667}},
["CoilfangReservoir"]={[1]={1575.003,1050.002}},
["ZulAman"]={[0]={1268.750,845.833}},
["TempestKeep"]={[1]={1575.000,1050.000}},
["SunwellPlateau"]={[0]={906.250,604.167},[1]={465.000,310.000}},
["BlackTemple"]={[0]={783.333,522.917},[1]={1252.250,834.833},[2]={975.000,650.000},[3]={1005.000,670.000},[4]={440.001,293.334},[5]={670.000,446.667},[6]={705.000,470.000},[7]={355.000,236.667}},
["HellfireRamparts"]={[0]={658.333,437.500},[1]={694.560,463.040}},
["MagistersTerrace"]={[0]={547.917,364.583},[1]={530.334,353.556},[2]={530.334,353.556}},
["Karazhan"]={[0]={1758.333,1172.917},[1]={550.049,366.699},[2]={257.860,171.906},[3]={345.149,230.100},[4]={520.049,346.699},[5]={234.150,156.100},[6]={581.549,387.699},[7]={191.549,127.699},[8]={139.351,92.900},[9]={760.049,506.699},[10]={450.250,300.166},[11]={271.050,180.699},[12]={595.049,396.699},[13]={529.049,352.699},[14]={245.250,163.500},[15]={211.150,140.766},[16]={101.250,67.500},[17]={341.250,227.500}},
["WailingCavernsLite"]={[1]={936.475,624.316}},
["StockadeGenerous"]={[1]={378.153,252.102}},
}
-- END terrain index
-- Dalaran has no outdoor rectangle. DragonUI keys its city pins by floor.
-- DungeonMap records 27 and 26 give the city and Underbelly spans in yards.
floorSizes.Dalaran={[1]={830.015,553.340},[2]={563.224,375.490}}
local function liveZone()
    local file=GetMapInfo and GetMapInfo()
    local floor=GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel() or 0
    local terrainLevel=DungeonUsesTerrainMap and DungeonUsesTerrainMap()
    if terrainLevel and terrainLevel~=0 then floor=math.max(0,floor-1) end
    local levels=floorSizes[file]
    if floor==0 and levels and not levels[0] and levels[1] then floor=1 end
    return file,floor
end
-- Client minimap texture references, projected with DungeonMap bounds.
local instanceTerrain={
    ["AhnQiraj"]={
        [0]={0,26.3125002,46.8749994,3.3750000,2.2500000},
        [1]={0,26.5332123,46.3611633,5.2078952,3.4719305},
        [2]={0,27.2831940,47.0971182,1.8329249,1.2219498},
        [3]={0,27.6581940,47.6283685,1.0829251,0.7219501},
        tiles={
            [46]={27,"a8a05d31cc6a0573c92e089bd389a1824b73e79429a117d2a8684c9e97c24240                                be583a94b5fb533117a9f8b87d6784dd"},
            [47]={26,"a01236e9cc40bff3caefd0a868ecdd1e089b799d5128c151bec5845e64b4953357def742c8af66f4b253fcb1ec289d2cf99a169485fd3ee3ba4a68cb3631002c64d60393b1bbbd9f18f32d5b6f443f38"},
            [48]={27,"5ec36099678405da5fed0ad6a6a13bcfb4a158efc25990ee0b7c404e037025a804eb8ef3e7aead41c623339472a33d1bd6084fe6583b871d86e28b83377237f1"},
            [49]={30,"5be3ad69fa0d397aedac035541072393"},
        },
    },
    ["Ahnkahet"]={
        [0]={0,32.4375000,30.4062501,1.8242188,1.2148436},
        [1]={0,32.4374413,30.4087175,1.8232837,1.2155232},
        tiles={
            [30]={32,"37958600e19cc1ef86bdd29cf93bba6f89bc6a98242d8605c9113593eba5061121a56e163302eacf97a2358b7a8fb016"},
            [31]={32,"10bdcb07b4d6d1727fef50b1316a71aa731b46a44e0f80a58bd1b0f3c95465c70078eab399bc379476f67a3f4d2dd89d"},
        },
    },
    ["AzjolNerub"]={
        [0]={0,30.0859375,30.3632813,2.0117187,1.3398437},
        [1]={0,30.6444238,30.5110156,1.4118262,0.9412181},
        [2]={0,30.7006738,30.7891438,0.5493262,0.3662175},
        [3]={0,30.4444531,30.8000000,0.6890625,0.4593750},
        tiles={
            [30]={30,"0c07a15506da2b36f2cad7c8d3ca7a7fdd2d8f8e1308d4466f1b442d9f95a759"},
            [31]={30,"ccbc10c30bc9e555be065587d903e9fab733f41c8c0c39a52a4d7d5c1aacc701"},
        },
    },
    ["BlackTemple"]={
        [0]={0,29.8437500,30.2187501,1.4687500,0.9804687},
        [1]={0,29.6072748,30.8846881,2.3479680,1.5653119},
        [2]={0,30.5018750,30.0687500,1.8281250,1.2187500},
        [3]={0,30.4737500,29.9937500,1.8843750,1.2562500},
        [4]={0,30.9218741,30.8062494,0.8250018,0.5500012},
        [5]={0,30.8750000,29.9171931,1.2562500,0.8375000},
        [6]={0,30.8046875,30.2750000,1.3218750,0.8812500},
        [7]={0,31.0765625,30.4187500,0.6656250,0.4437499},
        tiles={
            [29]={30,"5cb78c41632187b5a6c8035a5b82956f0f4adc5dea0794b8e2f69057d1d80844b1c942f7ac2108dac0c728de73a6a22c"},
            [30]={29,"25d05e463f6cf0c74407f37d2f9d3e80510b7909f35dbf5451139b23cf19528dd52595cf1c3c4d65eff40e6008778164cb197abb4d787c53a44c841ee8d85943"},
            [31]={29,"8f31315f9bb24c6338de780e340ab90aae3d39f1d05ba25d7dbc4bdff61b845ad0fc000e167437fd31c427d3c9ea1b47877fc157075a7c767840a2e129a3a734"},
            [32]={29,"60562ccb98f2287c169f820fc2ed5544f52434e99f97b4d188382ef83e5329ec893c8530e4aee828ba24d69b0966f1d1"},
        },
    },
    ["BlackwingLair"]={
        [0]={0,30.8125000,43.8749994,6.3749997,4.2500006},
        [1]={0,33.5836663,45.8639752,0.9364276,0.6242807},
        [2]={0,33.3680431,45.7702252,1.2176757,0.8117807},
        [3]={0,33.3492931,45.7327252,1.2176757,0.8117807},
        [4]={0,33.4430431,45.5077252,1.2176757,0.8117807},
        tiles={
            [44]={32,"ec5c03c6d88267feb06232f5c6ae3c8d87dcbaacee33067335ca095fc553a0f7f9b3da79c9be1d42fe8a925889968871c9d6d184a0e23073611851d1912113b7"},
            [45]={32,"cd290279ae1c3031c71eef28f04425b39a9747f002523bd14a0bddedd7641f779a7ef84af5fe722d84e698eb973a55769fbeeaca66a2c91f308421ce1124e82e"},
            [46]={32,"b630c05d52a2a815c07ec57806d341cc8bf69cd3d74cc5d11e5e1a397fa826c422ac0b7b10f0c34eab1f00beaa55c83413755fd45b5358bfd8f3a8dd747c1a37"},
            [47]={32,"753f115b8efb8f0bd5396198565c9362a9156a68940cdc23a13b29948fdfd76c2f77f5b9e6a5cf29a3414993daf79109d6a4a12e65426f4b5f40eb565126ddca"},
        },
    },
    ["CoTHillsbradFoothills"]={
        [0]={0,28.5234376,26.1367189,4.3710936,2.9140624},
        tiles={
            [26]={28,"2cc63d475728d25edf94a06073c8bf99780c8848314f84e96e4d452f13eda1a677ccc2dc234dc60e0062c3dc1cc8d185f742d8d10442442a913aaaba8de35f75b471d27186dac8eeac337a3594c67ee0"},
            [27]={28,"4a92fa8c427dd41d7ea7c0b7f14ac7755150ce0996a09dc49b74f3cec8c9c9b3a312ca0bdeb9b96efc64b48a484a29549abed58920ee008d4579f2109147f15787d0c35c1333ce0ceba244b3de897fac"},
            [28]={28,"d02edb4c853eeb2a5002c23be8d876875d23ab189cc80d90667de61ae16c83640e8282ef3205028c699b80ed05ef97ee55c883ed58416d275a0503386271f117deb4fedd139df1d60ca41ae449f25aa8"},
            [29]={28,"81a113696e15c3c9b1c8a7acc4a76836fe37f3035d6ce489f67b9ce4565bde61d05d38f1c0304e33cb02b3e16efc51319e0266c911556c326ee53d8faabed651340d32aa6bad21275a8fa04706072caa"},
        },
    },
    ["CoTMountHyjal"]={
        [0]={0,34.8593750,20.4765631,4.6874995,3.1249997},
        tiles={
            [20]={34,"9ccf75e0f5304e04693a4e3ff167e060f2b30a354f21a709948b3c78ecd9b731032e1a199b81cacd8511f9a7b072ae0cc04801515b9553a14a927baee7e6656ede1eb295cc54311045b7f7b430c07958ae22d482d0018ea3fb3aa9e078c1dc97"},
            [21]={34,"ad1b4b03eb92b73a60d037882a79fe8f39c7152dfb7fd0d2e5517ae3b36f4879d82b46018d6abf12df177631ad1da5379c98adfc0ef4b4bf94067432cda751e55ffb5d2e9c4a07f4828f56a231497c158350a6eebb18784e7ee756f88eb8ad5c"},
            [22]={34,"4a0b5b62778e904c953564618bcc3fa700013a4985890dda61667826be20ef36a71598b281be4342da54557359ac4409876349588fde3dc1e2fdffe15a3a928dc0cf0e7e0ebb57310f37402f37e0efd6ddd803143e3ad1c7260d883b36d1d744"},
            [23]={34,"0382dcbe3d8cfc92ab07152e2ddca1c57e7ee29874dbfd674e7f178f283c295a1ddb982c500149971b512ae7bf0e7bdd13c9227f572a48d75efb280a23754b9d035c515ee0b94d0147faa7f7e92d9e27c25b3a947ef56a07b26c79cfe5bd6087"},
        },
    },
    ["CoTStratholme"]={
        [0]={0,27.9648439,27.6914066,3.4218749,2.2812497},
        [1]={0,28.5193250,27.0463251,2.1099375,1.4066249},
        tiles={
            [27]={28,"d558602632666931506094b00d79906cf842a5068f3475309d9c9ad4ff680c117ba9e09108b35fc5efa99522c2c6bc3bf06707a6dc9da0f4163da689ebf40b19"},
            [28]={27,"48fd6c94bffa64c68d52ec94fc152b0b272c44931cf5d266161430f32b789a3ef33dfee17f9c197395f54f1da0a7856181ccc2b1bf9d39e46b185a276d422573e1885d3311e595ffbf35bbc520c1d20c"},
            [29]={27,"469c06893ccafe205888e2bab0537763244f29875a9c33775e8a54e09f5c09da8f3df22d5d79d9a6a1ce85fea8e9bca2a883525bb3dab5c38dc19079ad94303036634b628f3dca22487d42ef08fe6ffd"},
        },
    },
    ["CoTTheBlackMorass"]={
        [0]={0,17.6562509,34.8125000,2.0390625,1.3593750},
        tiles={
            [34]={17,"4136cea20d8bcde1fa56559bd8691417c84d58df7c341e9e924d5c4d9312da9797e37fd73ef5520307c79706880128ab"},
            [35]={17,"55a9d669a4e12a75226d265e70103ff82ace9c07321bddcc30a847b358efd1230ce258db21cdd80a178147051174541d"},
            [36]={17,"3466a3101b2154b1a108e36984780a52b4cbd1dfee9fcfe09d11551d0f2bee0ccb9368075873d65060100d68640c22fe"},
        },
    },
    ["DrakTharonKeep"]={
        [0]={0,32.7070312,32.3164062,1.1757812,0.7851562},
        [1]={0,32.5757544,32.3423112,1.1623894,0.7749262},
        [2]={0,32.7163794,32.3423112,1.1623894,0.7749262},
        tiles={
            [32]={32,"890672c9b0caaa221eca49874995f46dc67474a55cc16abb2468f80b1592483c"},
            [33]={32,"0c5c51782ab4b12104f66c403ca05233b671497b20bfea0bdbc0d0ccec66ed84"},
        },
    },
    ["Gundrak"]={
        [0]={0,29.5429688,28.0195316,2.1445312,1.4296873},
        [1]={0,29.8157749,28.1208685,1.6969370,1.1312814},
        tiles={
            [28]={30,"258c6b44092e9cbf54cff4148b7a7ba8"},
            [29]={30,"03b414fbdc4297c9167a00a9f7c89c01"},
        },
    },
    ["HallsofLightning"]={
        [0]={0,27.3125000,27.8750000,6.3749999,4.2500000},
        [1]={0,31.4680887,29.1227374,1.0616907,0.7077937},
        [2]={0,31.6818350,29.3152250,1.3279444,0.8853001},
        tiles={
            [28]={32,"ed56ac1abe62f3b6038f6cd5b3db707fa7d2793b2b1f4ba65679a6a2fc6ff354"},
            [29]={31,"d29fa2299af31a71965a37183bb0783d4c050d3d9337b813a757503fd2f16a1316db4317fff5a0cb45f3c954df8e7038"},
            [30]={31,"b117ec8e9b7677e325af5d6b1e1568aac2974d3787b631ec2d6bdf8b6bcb7e033818c7061fb87b102301416aff7632d9"},
            [31]={32,"6de7d4f2be567af0a2aec9596d1b40c07a561910fbebfff95daa93cc6a0f07c7"},
            [32]={32,"066395834eb25b720e5b70d0f74ae8f77a61628b9f96abd781a9171677556a72"},
        },
    },
    ["HallsofReflection"]={
        [1]={0,27.5956062,21.2881067,1.6481625,1.0987866},
        tiles={
            [21]={27,"d72f6fdb7bebb311669aec372fca9f4a408121e20cf5e6d65714f3134e20896c38f568f616f017b5abe337902532f35c"},
            [22]={27,"43c251320fad8fdc2e3edb267ad9bf92990337a43ba341cb61da5ed803a9ffeeb18e2f49bc4f41b0cca7194f1c4e014b"},
        },
    },
    ["HellfireRamparts"]={
        [0]={0,28.3710938,33.9531249,1.2343751,0.8203125},
        [1]={0,28.2700999,33.9301999,1.3023001,0.8682001},
        tiles={
            [33]={28,"0bf69179fce8334ce18b9607f3d9948e22e6e35648785e299ff46bef45cdebc6"},
            [34]={28,"34f43f50938b4781ddc90b8e76fd23269169ae4df4f43737723242a3981874fe"},
        },
    },
    ["IcecrownCitadel"]={
        [1]={0,26.8628749,31.7397369,2.5415064,1.6943382},
        [2]={0,26.9412500,32.0812499,2.0006250,1.3337507},
        [3]={0,27.6653749,32.8437462,0.3665062,0.2443406},
        [4]={0,26.8113499,23.5095871,1.4507064,0.9671443},
        [5]={0,25.6909999,23.0595688,2.1538875,1.4359126},
        [6]={0,26.4494749,23.1783502,0.7007062,0.4671185},
        [7]={0,35.7092938,30.8641269,0.5498625,0.3665757},
        [8]={0,36.5006189,30.9136325,0.4648686,0.3099150},
        tiles={
            [23]={25,"782807d7616c2a5652b841cb584ad9dae2cc40e6ca5ba3da06ed0052b1ff394adc56af75457822bcd88cb981625959c298cfafbbae85ccec9eabf25317ca9a62"},
            [24]={26,"0c20570e8d72143938ce397fe110d79ec64bab40850d607031f5c8c01b9740a71ab5b7a4300ce2e821155f8201959d55"},
            [30]={35,"a186153c65738cdf1b8e6844c8830d12ebac004df7fcce9c1ec7589e212fd9bb"},
            [31]={26,"005b15b31cfd38a2c248631b43a9d2c4a8d4259b31dac7cbdeb6275a34f7eb63c545839a05294b60d44c226f032930ce093216aa9d8286f364a0db9b5b894424                                                                                                                                                                ab2ea34f5a301e02ce99466373d9be8afc6f68bc1cc50e516090e173f7498a86"},
            [32]={26,"6a4789c21d36843b6320c7a4427a135f65262a7a172221a3710b7c70c425a458db6850efd176021c9fc816fe6a5bc43a2790d10cc70d3d70340cb31a9a6f4e94"},
            [33]={26,"d5ba8542746af0dc66672f2d981fbc3e1ec9b8a9b42d82936bde868b6fdfc107529ae5c5107a20f4ce8331da8c30b71c384c6b4c5750a417398587602e342cee"},
        },
    },
    ["Karazhan"]={
        [0]={0,34.2343749,51.4804681,3.2968751,2.1992194},
        [1]={0,35.1405792,52.2929382,1.0313416,0.6875610},
        [2]={0,35.4191751,52.6570563,0.4834872,0.3223242},
        [3]={0,35.3514224,52.3178754,0.6471552,0.4314368},
        [4]={0,35.1312042,52.1991882,0.9750916,0.6500610},
        [5]={0,35.1845564,52.2747504,0.4390311,0.2926868},
        [6]={0,35.0454230,52.2554382,1.0904041,0.7269360},
        [7]={0,35.5160480,52.6023132,0.3591541,0.2394360},
        [8]={0,35.5593682,52.6480621,0.2612823,0.1741882},
        [9]={0,34.8312042,52.5366882,1.4250916,0.9500610},
        [10]={0,34.9810250,52.7865631,0.8442188,0.5628113},
        [11]={0,34.9146500,52.8207507,0.5082188,0.3388110},
        [12]={0,34.9765167,52.7148132,1.1157166,0.7438110},
        [13]={0,34.6887042,52.5995007,0.9919666,0.6613110},
        [14]={0,35.3513375,52.5865625,0.4598437,0.3065625},
        [15]={0,35.4011189,52.5741260,0.3959061,0.2639355},
        [16]={0,35.5979000,52.6803125,0.1898438,0.1265625},
        [17]={0,35.4010248,52.3896875,0.6398438,0.4265625},
        tiles={
            [51]={34,"de68702b61203a3f95bad54641bd9bc5c6ad1c8068448003e994cd3719a23be607b1697ea845c4c32d3b97063df3efff"},
            [52]={34,"cf73710a7d9fa8f0456c86e8b35c670b505a461d217505f5a72af45ec4d1fba9523c45d1b702a8b16515075013c44779"},
            [53]={34,"da091df43dcb5eceaffb04bcf06a3a7a311826fedc4147ee86ea0f12bf9bca38d95f934314e7063bf15493b227bab737"},
        },
    },
    ["MagistersTerrace"]={
        [0]={0,31.5312500,31.3906250,1.0273437,0.6835937},
        [1]={0,31.5760475,31.3891998,0.9943763,0.6629174},
        [2]={0,31.5760475,31.3891998,0.9943763,0.6629175},
        tiles={
            [31]={31,"ae4bde2c0b7a2111a83bee3e40beafe1beb01ad00895eaddcd85c96ec4424d2a"},
            [32]={31,"7900feebd4a603989535c92a97572f08f07c85ad8b6082a031f731bee00474bf"},
        },
    },
    ["Naxxramas"]={
        [0]={0,36.7265623,25.2539066,3.4804683,2.3203125},
        [1]={0,36.9505063,25.2203186,2.0509314,1.3672874},
        [2]={0,37.8880063,25.2203186,2.0509314,1.3672874},
        [3]={0,36.8506250,26.1200000,2.2500000,1.5000000},
        [4]={0,37.7881625,26.1184436,2.2506189,1.5004124},
        [5]={0,36.3692751,25.0789626,3.8808934,2.5872748},
        [6]={0,41.1244064,24.8439874,1.2298874,0.8199188},
        tiles={
            [24]={41,"9823b91c9cfdcadb232cd018628ee21253c3fe131a331a4e87a61dde25f947b2"},
            [25]={37,"5e634b2fd458430c6d2bca96b7bb7bc8350551b0bf75ecac81d9df3f2cb5d1f1b562843d2b9688084578fb04926e50149cdebc36a26a01d0e917706f6762e864014fdd3cfdf1642350c9fc43f77d17815f5f8c910d6130f8861e6d7f31aee22e"},
            [26]={37,"b9e098cc890d64b7f3ff5acfc27dd708a44ec321469a112fce87144d700f1f61a165cbd6d5696ad2955ba7666a219b44da915193e2d0c6ee2a32dc6640157195"},
            [27]={37,"8b75604c52a5ddf09523d8ad4a4053bc457c0a81cd170dcb0a2dd1b1ce330edb206878855321e3cb44cf4959503a22388a84cc7fe37f35b146f6ec8b8b073878"},
        },
    },
    ["Nexus80"]={
        [0]={0,27.6171875,28.3320315,4.8750000,3.2499998},
        [1]={0,29.5588251,29.7121063,0.9650756,0.6433856},
        [2]={0,29.4182001,29.4308563,1.2463256,0.8308856},
        [3]={0,29.5588251,29.6183563,0.9650756,0.6433856},
        [4]={0,29.7650751,29.7746188,0.5525644,0.3683700},
        tiles={
            [28]={28,"48219d622e675e463974d1778b12323262a5b512aeeb270274a7dc15b35f3337ed7fee458d498411371bc03bb3782183bfd1f4af414b38790324f674602fc4fc"},
            [29]={28,"c95f6b5e8275bdf4b994d3c1310336c076131f0dfc379dd61efc45a4a99a86aaae74ef83940f2c7600b938376a117c55ba3d2f68faeb8d9b5b60af9c6e1863d8"},
            [30]={28,"b8b3d5008be5620ebd14d0b6b83c06c60130ed74d6c73964cda01641d1d4c79be5e07b2b1e0eb93a0e02937c845c9c73831a3f9dbefefd06a15168a193ebff88"},
            [31]={28,"e8147e6c9c6ec34e164046470d4daae0719e1915281e7c6a06782386d68f57060c57e1302ff23e216c435ef698bdcd5f8f00a20c34395454b801eed7aa0c4a50"},
        },
    },
    ["PitofSaron"]={
        [0]={0,30.4257813,29.6445312,2.8750000,1.9179688},
        tiles={
            [29]={30,"e4cc8412287f25f1e5e85e6acddfcf82583382f6cccd9dce23806a6c0b0fedee48febec321081c43ec708d349b3c16d2"},
            [30]={30,"e47d07c80947a87d20f585d9bad7322c32eee9c8917eb60a20dae82a6ca40972f18201fb4093ef4725662f0c7e1cf880"},
            [31]={30,"0980415dc3dd2ee732b74ce838fa5d40fd05bf85936fc3df81fc3e671a849ead9496f355cf04bf4649c9ba49c76cb5b8"},
        },
    },
    ["RazorfenKraul"]={
        [0]={0,26.8125003,26.8750002,3.3749998,2.2500000},
        [1]={0,28.1395251,27.5944252,1.3808437,0.9205497},
        tiles={
            [27]={27,"8c7ec537cbee7d8fc4e554444a917110e8b84ca0651f11ddf84736a94b9a9e902df1e646392b0c0ae122f6157bf25307"},
            [28]={27,"62c1f139516daa13cec25c5970dc7950434252cb12b8e8a25ba3c9cd2b8b1aa5256711ab3b047143760125303797d0bc"},
        },
    },
    ["RuinsofAhnQiraj"]={
        [0]={0,26.3085941,47.4374994,4.7109373,3.1406250},
        tiles={
            [47]={27,"3459e742ba5209c8e4f2aeb72c8045cdf1813a2c9e5876f68e254b6dfb644c274de82a9e2be948b0f7d4bec40a2de4d8c5ce04ba5b75bbacdcbbc7b0ccff44c3"},
            [48]={27,"fde5db6b724c8060c6688ec9c7ffd68da145834176dd78702722cf72c62b6653f8a4d2fc04d6cb7e8dfbdc7c741cd1a236ff177a45734cb6d23a80ba0f91a2eb"},
            [49]={27,"6fb3b07b6acd07230c7dcc5cd03c387d07acdf16a8c021d6f1e15ef69d39d571bddf036b8ccd8c91f2c427b26c72dbcb754c25292a544fed2686fcd823b23566"},
            [50]={27,"47c631bf71205e12fcbbeea8846832cefa55724187b8b901d5fda676f01e69daf773f466a27bc76a22683ea7d720c7dc800afc44b933a2626075118f72d49705"},
        },
    },
    ["Scholomance"]={
        [0]={0,30.8125000,30.8750000,3.3749999,2.2500000},
        [1]={0,31.5286062,31.4043163,0.6000917,0.4000594},
        [2]={0,31.4161062,31.3668144,0.8250919,0.5500620},
        [3]={0,31.4441769,31.4230494,0.7688962,0.5125984},
        [4]={0,31.3307750,31.4605494,0.9957038,0.6638029},
        tiles={
            [30]={30,"d1cb0b163a02da49a5923f559eb9fbe36611aef3208c54a73efda949a6758ed5b5daa089e7e4b0f917df76f739a71b5ab749e0eb2cbddedde3ff108508a4936b4ca70ccb2eb7076da9b2927b9f624115"},
            [31]={30,"2f7530076e7a691c01bee7e087b3af8ab681108f9dfd8aa23d7901c7eb1a9b23fd7dac78b37d70ce56342f3900096f410e15be2209554c282e7500796d80ca94"},
            [32]={30,"afc2a15e8145f83911896f3cff3ad6a6cd6c488b8fc2779c4bcad90a519c17d6557cdc940de3eebbdfa4e764e59ca1404b393d8434607f1836b9eb450954e1fe"},
        },
    },
    ["ShadowfangKeep"]={
        [0]={0,23.5625000,29.8750002,7.8750000,5.2499998},
        [1]={0,27.5821251,32.1592430,0.6608064,0.4405376},
        [2]={0,27.5750311,32.3029944,0.3983002,0.2655337},
        [3]={0,27.7696251,32.1717426,0.2858061,0.1905374},
        [4]={0,27.7696251,32.1717318,0.2858061,0.1905463},
        [5]={0,27.7696251,32.1717318,0.2858061,0.1905463},
        [6]={0,27.7265001,32.0942364,0.3720561,0.2480374},
        [7]={0,27.6946251,32.1811176,0.5108061,0.3405374},
        tiles={
            [30]={26,"b4afdf0cbd3b5fc8986a4b9e380ec9415c893844209e76dcc306bdf99123c4f8edbfa1d5872f866ce8d232652d977586c5c589ec0849e82f474fa73ada824301"},
            [31]={25,"86d1afebdad59df9f0e586e6faf0c353cac6839e87047058699cd264f54ae5cb85cecb80b9265b6015699e5f93b9c4d4945ba05ea501a5687896a1980e20b0c970100e07ea84d6843f72d60c6d212c63"},
            [32]={25,"f1f582bcf804b9c29897dccff728cc57edf2edfe0727218f63c30b0197d44e596470360ac08bfbe43849b6fd207db4806938aa968c0d3f8dac8fdc165fb72b1ec97aa3d50e3fdbffb5fbce836ad82d6b"},
            [33]={26,"422c3cd70557e3ef0676a34b30748449c23b620d798da30e59b38338e44527bc9bc58d3d4f1d9be8ec4b9c6874dd06d1be5e376669207ccd5edf66eb795cfc9f"},
            [34]={26,"5d999e42bc4069d6f216b84cc1f7b30394a5e7a660c9d0ca74f801838d0a665253c7f5a5147c3d7daf12e304131efbf37cb63001b8bdd150b4f917c3d15966d3"},
        },
    },
    ["Stratholme"]={
        [0]={0,35.3124999,23.8750006,6.3749998,4.2499997},
        [1]={0,37.4599249,24.8572813,1.3232249,0.8821500},
        [2]={0,37.5536745,24.1822809,1.8857259,1.2571504},
        tiles={
            [24]={36,"f294e4de9a4a0f247c8c16d596c2ea47064c9e82eb80fa47e0c17e895985296c32b88e357351150bdaa2315eacfde8fcf96456c48fd1b812c519363435cdaf39b7604bdc28a6c3338f3f8065c74c6d06"},
            [25]={36,"aa0881b4b5e517032576260a092377322397ac8b20f1eaa8cf76b56f5c64254d6e91198464aed140d92aec880269c09d7bae98a2ea86cd127fb614d0913bbc2a6e59bdcaec477986222906d827d96879"},
            [26]={36,"361d16a61b0c0fab92d0f6b94c44ae7aaaf63dc2fa11c89165e94df1946475ccccd00869017a6678cf6ddc04c860f27791dbfe163a9e3ddb64fffab00815c81b03b80211d5c476e1c8a3c9239a2a8c17"},
            [27]={36,"0a8536631785b754d9f3f27d05dd018b355631158a29ca1b5ff7320ec2d0f5d5a059ee5b8a5a9c67fdfa8fdd3a8dde11e36e7ca93d1e12c3df6d5debad50ec6537952eaf4a97631fc6ee5b1e37bdbd14"},
        },
    },
    ["SunwellPlateau"]={
        [0]={0,29.7382812,28.2265627,1.6992188,1.1328124},
        [1]={0,30.4203125,28.4562500,0.8718750,0.5812500},
        tiles={
            [28]={29,"03e0071f331aff8c7c349dabae33c9ccf4bddc76b672eec8ecf5880175695312e831222748171103a7cb71272d099e5b"},
            [29]={29,"05e244d98a2aadaade9759ae602a4d1bc16781e8eb336efb1b5f9efc22c0105917b123749294f81c2b800cec8ce4fa67"},
        },
    },
    ["TheDeadmines"]={
        [0]={0,28.3125001,29.8750002,9.3749998,6.2499998},
        [1]={0,32.4450463,31.9337497,1.0486200,0.6990797},
        [2]={0,32.9700444,31.8775001,0.9361181,0.6240793},
        tiles={
            [30]={32,"ddd4f6ab71ca8bc137067ceb296c1d96"},
            [31]={32,"2a2e3a47c381a05ed501f8196ad935f88e457d8e06cc6be4010fb79111637ebe7f90ee41a59d147f45cf75e0412ac4f9"},
            [32]={31,"6e7048b8fd117981a9e9fa29ec8f091dfa8fcf2ca369070b4016cb9c697989be674c016e413bcf93a7d66532c3847c54e48a975f3dee8185566a826126494e95"},
            [33]={31,"c447ce6db8d28d463b92ba73db598723ef0770e46aa1a1b0543ded9ffc63191ec44d6402772fd432876252a13fe1f83c192d9759aa78d152bb8d5605673ce72b"},
            [34]={32,"0e68b57c1549c65ed85e3af9afee8148e904ac36f19a13a543714868dea44946"},
        },
    },
    ["TheEyeofEternity"]={
        [0]={0,26.8125003,27.8750000,6.3749997,4.2500000},
        [1]={0,29.2497874,30.3165481,0.8063814,0.5375869},
        tiles={
            [30]={29,"1a4eaf3ad9c4bb4103ddb074b42e0b81"},
        },
    },
    ["TheForgeofSouls"]={
        [1]={0,26.1235065,21.1626309,2.7151872,1.8101257},
        tiles={
            [21]={26,"07dd811f5a2e3cd71500e1208ee5d7d430b4556dc653806f7d3f28233c42eb22"},
            [22]={26,"17809c92d7e776e76cb0e3fe12e69e814d596e71e59ddc558ca4747155441453e5e8d8e661acf8a5d001347d573a167b"},
        },
    },
    ["TheObsidianSanctum"]={
        [0]={0,29.8750002,25.2187503,2.1796873,1.4531250},
        tiles={
            [25]={29,"7e0db5007ddffb74fad53018643089b45245a3676e10568f86cbcd8dbc5d2e22271366f3b89164fb97e8273178f1ba7317dc12c46f7391e548b5fe95caf4030c"},
            [26]={29,"c91e7ce81fc830be9c819fd6ac3c74a47fcad1062596e7b7e0717e0725edbfd9b28573ea124be916299f24b621323da86377d32c03032f607006bfc6f50f65d2"},
        },
    },
    ["TheRubySanctum"]={
        [0]={0,30.3085938,25.5703128,1.4101562,0.9414061},
        tiles={
            [25]={30,"ea9b5e398b185cfe8f16ad6600c334bd5820a8b7f4cd8c0a6148f5f130739f55"},
            [26]={30,"1a05d1d80455471e6ba4550545e730867ba297a897a07672570d641ad405d182"},
        },
    },
    ["Ulduar"]={
        [0]={0,29.0312502,29.8085938,6.1640623,4.1093749},
        [1]={0,31.5795950,28.5518562,1.2552206,0.8368126},
        [2]={0,30.7742731,27.1912251,2.4908644,1.6605748},
        [3]={0,30.8848438,27.8393750,1.7071875,1.1381250},
        [4]={0,25.8979063,26.0584436,2.9427374,1.9618126},
        [5]={0,31.4197719,27.7854687,1.1615044,0.7743375},
        tiles={
            [26]={27,"f1a8b103fda6e4dab0ace6b80f88f435a2cbe20ceda4f4edaf1644c760d18fe6"},
            [27]={27,"079cc2dd81867647d2b31121cd1601907deb376357999f19eb36c5f906275308                                84d555121f4184c59ed91ffe55b4bdb64cb0e23e62bb9e02ccfaea4d2dfc3a61d39f7e23d367b16954d1bd8033f6b119d7e14b4f5ad2aeb1b1125ac3888e79c9"},
            [28]={27,"573779bfe42ef91d7af33383cb7a2708a0a9fb8ab68c4abe6966552e58fd3fe2                                53b29f3f1ab153161872048d7e15a22db3c20d01ff51d0c70003efd711e40cfb6d9c85a642eea8e37b7169b06ddb9bec7cbf0b6e834d46a3c65f8fd7623e656c"},
            [29]={29,"4e853d487d6b40ca1e571b41a67f24e7555af6c9646c3acc7a950c864034f0b4ba8f73565d0b1afb6e9b51da5220faecfb5a22cf47895cb1de27d283f4d27f58"},
            [30]={29,"3a4e40d3b492628186ed20eb8a63a3172b7de9d1e27a47ac8ac779a59c57e978966b2012136e4ef31b504dbb3d82df3be180b831d43a40435c1e57c3fa5810dfb62ae42d5d1d60323c5880f726d3aa27cfd774412b4533ef0026b4c0ae71cd71"},
            [31]={29,"a4b2364e784359f0a38316e94bf03fbec873b8e9713b2b85d5085b4a2dc283480e72ff3b880a046ca66f0dd28ae5985c11f27ef477bb2488a3be448f5ffc16b92edb3b865fe81ccd6443235f3b1526be66351aaae711a970119c780ca98dac5e"},
            [32]={29,"bcc81c5a526b06d248222acd30f6e3ef87af0ae9225b456c4b0483813e9d680023cbf1199454149bb4110602e1a180bc2b4f20687a7f56c8f984e6f3bf9a4d0edd548639cc486ac14eb45ba38e281ca04e943cde1dce18febc34f98ca3ac9b1b"},
            [33]={29,"5e43dbd5b25c85633245c4bd289a7d5c66f45f290d21f028b9d482d7402af6eda3bd13cb0ea21442390ab0e4bc72e756e4f32a995293d6d84cf23346a347180a67105335d7f741b7c0b545363b0b97a963949816f205565eebefe18ab9902d9c"},
        },
    },
    ["Ulduar77"]={
        [0]={0,26.8125003,27.8750000,6.3749997,4.2500000},
        [1]={0,29.8877750,29.4201687,1.7253675,1.1502489},
        tiles={
            [29]={29,"74f3053efa2e8019649fe41a15c075c3bab147a6fcc1d361e37f0875f1d1b090866a0125c0ed98cc042166f69ffcd1b788561c1bc25c58a7e0499a06821cec06"},
            [30]={30,"62ef6738260034749befa1b79d0efc1bedf52d54ec8732c24ffc0075b603f3867f4a8745b06bd9374308eeccc806717d"},
        },
    },
    ["UtgardeKeep"]={
        [1]={0,31.2046719,31.0336475,1.3773394,0.9182278},
        [2]={0,31.5445156,31.4292744,0.9020269,0.6013505},
        [3]={0,31.5768594,31.2205231,1.3810894,0.9207272},
        tiles={
            [31]={31,"ec8af9158ca4c05e1444b39b080311e721e67beca66c480a1cb8a412642a5050"},
            [32]={31,"3645239ebaf53b420f2e7778d92f8c56f1996902a4677239a5a892527af93e1a"},
        },
    },
    ["UtgardePinnacle"]={
        [1]={0,32.2786681,30.9633556,1.0292550,0.6861694},
        [2]={0,31.9838338,30.7588287,1.4178374,0.9452231},
        tiles={
            [30]={31,"559a505974985cc014c3dc29639da099eccb30154ace1665f877b59ad7239cff5c76564a8e3572a7d9ce13e325babf74"},
            [31]={31,"b38401804a8593c30fb071427421c345f96356c46934ed3e7dacc708ad77e365ec0817f5fa342d72634d4c3521cfed13"},
        },
    },
    ["VioletHold"]={
        [0]={0,30.1562500,28.2382815,0.7187500,0.4804688},
        [1]={0,30.2720450,28.2796812,0.4804294,0.3202876},
        tiles={
            [28]={30,"a39df5ba66714e429564579381d63091"},
        },
    },
    ["ZulAman"]={
        [0]={0,28.5273439,30.9335938,2.3789061,1.5859375},
        tiles={
            [30]={28,"98f2d2e87249698c8d6794803322840fbbadea675b7fa939e71e6b37b42ae7eedf1cf32bee92c1c4cfe5fbea30a531a5"},
            [31]={28,"e56f67545f1c99f5c976866e6871cd7b02b006d9f836f27f8e7b399c115575570fd85b3cc5c25ade872d22d8f2961bef"},
            [32]={28,"e0f29ef496ed2de3d1a5b5756c3041bedbdcda21ee333130debcb2028aba877e552cdfafca031b88abd699f38093d794"},
        },
    },
    ["ZulFarrak"]={
        [0]={0,28.9531252,28.1523439,2.5937498,1.7304687},
        tiles={
            [28]={29,"445118a5a018aa5499650eb53361b0289b710f883e018802d69b638f3a2f3db60c25ae1630fd0837b3f4b95c10a771b1"},
            [29]={29,"df44a2d34d88e65eaf3a11e67860240e520b2a16f5fa6b96fc95f9eb9bb485016bd8072a7f1db3f51cb81bbe31857ff1"},
        },
    },
    ["ZulGurub"]={
        [0]={0,33.1484375,53.0468750,3.9765623,2.6523431},
        tiles={
            [53]={33,"fdb4537abf009e2e74deb5fdac8dfbb6df30cf46c2c9610991229ed94f88d6f402fa2486790ee4d0484e5476e3969ab2859f5e58b0fcf541ed1922c0493d4f1393a3147530c74cf75ca47770847f0e60"},
            [54]={33,"6737672b48ab2cc54ef6b3727832b2fa1857740f75fcfa51d109a4479f1355f10222e6481edd59979ae0cc7b946e4b28c770b60ad4b1e61bf32b423f47305282cdc6a220ca5e5ee2bcf2842b04b369fa"},
            [55]={33,"8a38494b81e07501c12ac1c7cda6458e54f4f7468f69c901a78125f97c353a331ed37d3154b148ce99fe07199545176242b725b7da1911cda8a3f3b7e4c0cce4264a94ac4f067f6beb37f94c852a8c62"},
        },
    },
}
local function detail(m,crop)
    local inst=instanceTerrain[m.file]
    local r=inst and inst[m.floor] or m.floor==0 and regions[m.file]
    if not r or not m.hd then return end
    local tiles=inst and inst.tiles or terrain[r[1]]
    local x,y=r[2]+m.x*r[4],r[3]+m.y*r[5]
    local left,top=math.floor(x),math.floor(y)
    local right,bottom=math.ceil(x+r[4]/m.zoom)-1,math.ceil(y+r[5]/m.zoom)-1
    if (right-left+1)*(bottom-top+1)>120 then return "Zoom +" end
    local count=0
    for j=top,bottom do
        local row=tiles[j]
        if row then
            for i=left,right do
                local k=(i-row[1])*32
                if k>=0 and k<#row[2] and row[2]:byte(k+1)~=32 then
                    local path="Textures\\Minimap\\"..row[2]:sub(k+1,k+32)..".blp"
                    crop(path,(i-r[2])*1002/r[4],(j-r[3])*668/r[5],1002/r[4],668/r[5],"OVERLAY",true)
                    count=count+1
                end
            end
        end
    end
    if count>0 then return "Atlas" end
end
-- Both map layers use the same zone-local list. Providers can arrive after login.
local function travelFile(m)
    if m.file=="Dalaran" then return m.floor==2 and "Dalaran2" or "Dalaran1" end
    return m.file
end
local function travelChanged(m)
    local world=DragonUI and DragonUI.WorldMap
    local flights=world and world.FlightPoints and world.FlightPoints[travelFile(m)]
    local doors=world and world.Entrances and world.Entrances[travelFile(m)]
    return flights~=m.flights or doors~=m.doors or (flights and #flights~=m.flightCount)
        or (doors and #doors~=m.doorCount)
end
local function entrances(m)
    local r=regions[m.file]
    local world=DragonUI and DragonUI.WorldMap
    m.flights=world and world.FlightPoints and world.FlightPoints[travelFile(m)]
    m.doors=world and world.Entrances and world.Entrances[travelFile(m)]
    m.flightCount=m.flights and #m.flights
    m.doorCount=m.doors and #m.doors
    m.near={};m.inside=nil
    local function add(x,y,name,entry,raid,faction)
        if type(name)~="string" or type(x)~="number" or type(y)~="number" or x<0 or x>1 or y<0 or y>1 then return end
        local flight=faction~=nil
        local label=flight and "Flight master  "..name..(faction~="" and "  "..faction or "")
            or (raid and "Raid  " or "Dungeon  ")..name
        local slot=0
        for _,p in ipairs(m.near) do
            if math.abs(p[2]-x)<.002 and math.abs(p[3]-y)<.002 then slot=slot+1 end
        end
        local art=flight and "Interface\\Icons\\Ability_Mount_Wyvern_01"
            or "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"..(raid and 8 or 2)
        local travel={kind=flight and "Flight" or "Entrance",file=m.file,level=m.floor,x=x,y=y,name=name,enter=entry and entry[5]}
        m.near[#m.near+1]={name,x,y,false,travel=travel,entry=entry,slot=slot,art=art,tip=label,option=flight and "mapFlights" or "mapInstances"}
    end
    local doors={}
    for _,p in ipairs(m.doors or {}) do
        if p.name and type(p.x)=="number" and type(p.y)=="number" then doors[p.name]=p end
    end
    for _,v in ipairs(instances) do
        if v[5]==m.file and (not m.inside or v==m.chosen) then m.inside=v end
        local door=doors[v[4]]
        if door then
            add(door.x,door.y,v[4],v,v[7]);doors[v[4]]=nil
        elseif r and r[1]==v[1] and not (v[2]==32 and v[3]==32) then
            add((v[2]-r[2])/r[4],(v[3]-r[3])/r[5],v[4],v,v[7])
        end
    end
    for _,p in pairs(doors) do add(p.x,p.y,p.name,nil,p.raid) end
    for _,p in ipairs(m.flights or {}) do add(p.x,p.y,p.name,nil,nil,p.faction or "") end
end
local function drawTiles(m)
    local used=0
    local function crop(path,x,y,w,h,layer,exact)
        local l,t=math.max(x,m.x*1002),math.max(y,m.y*668)
        local r,b=math.min(x+w,(m.x+1/m.zoom)*1002),math.min(y+h,(m.y+1/m.zoom)*668)
        if l>=r or t>=b or used>=(exact and 300 or 180) then return end
        used=used+1
        local tile=m.tiles[used]
        if not tile then tile=m.canvas:CreateTexture(nil,layer);m.tiles[used]=tile end
        tile:SetDrawLayer(layer);tile:SetTexture(path)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT",(l/1002-m.x)*m.w*m.zoom,-(t/668-m.y)*m.h*m.zoom)
        tile:SetSize((r-l)/1002*m.w*m.zoom,(b-t)/668*m.h*m.zoom)
        local fw,fh=exact and w or fileSize(w),exact and h or fileSize(h)
        tile:SetTexCoord((l-x)/fw,(r-x)/fw,(t-y)/fh,(b-y)/fh)
        tile:Show()
    end
    if m.file then
        local path="Interface\\WorldMap\\"..m.file.."\\"..m.file..(m.floor>0 and m.floor.."_" or "")
        for i=0,11 do crop(path..(i+1),i%4*256,math.floor(i/4)*256,256,256,"BACKGROUND") end
        if not m.remote and GetNumMapOverlays and GetMapOverlayInfo then
            for i=1,math.min(100,GetNumMapOverlays() or 0) do
                local tex,w,h,x,y=GetMapOverlayInfo(i)
                if tex and tex~="" and x and y and w and h and w<=2048 and h<=2048 then
                    for j=0,math.ceil(h/256)-1 do
                        for k=0,math.ceil(w/256)-1 do
                            crop(tex..(1+k+j*math.ceil(w/256)),x+k*256,y+j*256,math.min(256,w-k*256),math.min(256,h-j*256),"ARTWORK")
                        end
                    end
                end
            end
        end
    end
    local mode=detail(m,crop)
    caption(m.detail,mode or "HD","Terrain","Switch between illustrated and high-resolution terrain. Zoom in on large zones.")
    show(m.detail,regions[m.file] and m.floor==0 or instanceTerrain[m.file] and instanceTerrain[m.file][m.floor])
    for i=used+1,#m.tiles do m.tiles[i]:Hide() end
    show(m.empty,not m.file)
end
local function cursor(m)
    if not GetCursorPosition or not m.canvas.GetLeft then return end
    local x,y=GetCursorPosition()
    local l,t=m.canvas:GetLeft(),m.canvas:GetTop()
    if not l or not t then return end
    local scale=m.canvas:GetEffectiveScale()
    local u,v=(x/scale-l)/m.w,(t-y/scale)/m.h
    if u>=0 and u<=1 and v>=0 and v<=1 then return m.x+u/m.zoom,m.y+v/m.zoom end
end
local function coords(x,y)
    if x and y then return ("%.1f, %.1f"):format(x*100,y*100) end
    return "--"
end
local function bossKey(s)
    local k=(s or ""):lower():gsub("[^%w]",""):gsub("^the","")
    if k=="championsofthealliance" or k=="championsofthehorde" then return "factionchampions" end
    if k=="beastsofnorthrend" then return "northrendbeasts" end
    if k=="valkyrtwins" then return "twinvalkyr" end
    if k=="maidenofthevirtue" then return "maidenofvirtue" end
    if k=="queenlanathel" then return "bloodqueenlanathel" end
    if k=="reliquaryofsouls" then return "essenceofsuffering" end
    if k=="kalecgos" then return "sathrovarrthecorruptor" end
    return k
end
local guide,selected,pendingNext
-- The instance decoder can lag behind a kill. Keep observations separate
-- from its tables and discard them on world entry, even for the same map.
do
    local down,known={},{}
    local runName,watchedGUID,watchedName,corpseGUID
    function UI.bossSnapshot(run,reset)
        if reset or (run and runName and runName~=run.name) then
            down={};watchedGUID=nil;watchedName=nil;corpseGUID=nil
        end
        if reset or run then runName=run and run.name end
        known={}
        if run then
            for _,b in ipairs(run.bosses) do
                local key=bossKey(b.name)
                if key~="" then
                    known[key]=true
                    if b.dead or b.looted then known[key]="finished" end
                end
            end
        end
    end
    function UI.bossDown(name)
        if next(down) or next(known) then
            local k=bossKey(name)
            return down[k] or known[k]=="finished"
        end
    end
    local function destinationBoss()
        local p=UI.field and UI.field.point
        return p and p.boss
    end
    local function matches(key)
        return key~="" and (known[key] or selected and bossKey(selected.name)==key
            or destinationBoss() and bossKey(destinationBoss())==key)
    end
    function UI.bossDeath(guid,name)
        if not guid or not (selected or next(known) or destinationBoss()) then return end
        if guid==watchedGUID then name=watchedName
        elseif not name and guid==UnitGUID("target") and not (UnitIsPlayer and UnitIsPlayer("target")) then
            name=UnitName("target")
        end
        if not name or not IsInInstance or not IsInInstance() then return end
        local key=bossKey(name)
        if down[key] or not matches(key) then return end
        down[key]=true
        UI.refreshEncounter()
        if UI.mapRun() then UI.drawRun() end
    end
    function UI.checkBossTarget(deadOnly)
        if not (selected or next(known) or destinationBoss()) then return end
        local guid=UnitGUID("target")
        if not guid or (deadOnly and guid==corpseGUID) or (UnitIsPlayer and UnitIsPlayer("target")) then return end
        local name=UnitName("target")
        if not name or not matches(bossKey(name)) then return end
        watchedGUID=guid;watchedName=name
        if deadOnly or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("target")) then
            corpseGUID=guid;UI.bossDeath(guid,name)
        end
    end
end
local function runMap()
    local run=UI.mapRun()
    if not run then return end
    local name=bossKey(run.name)
    local file=GetMapInfo and GetMapInfo()
    local match,alias
    local j=ProjectEbonhold and ProjectEbonhold.JournalData
    for _,d in ipairs(j and (run.raid and j.raids or j.dungeons) or {}) do
        if name~="" and bossKey(d.name)==name then alias=d.file;break end
    end
    for _,v in ipairs(instances) do
        if v[7]==(not not run.raid) then
            if alias and alias==v[5] then return v end
            if name~="" and (name==bossKey(v[4]) or name==bossKey(v[5])) then
                if file==v[5] then return v end
                match=match or v
            end
        end
    end
    return match
end
local function objectives()
    local index={}
    if not opts().mapObjectives or not (GetNumQuestLogEntries and GetQuestLogTitle and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard) then return index end
    for i=1,math.min(200,GetNumQuestLogEntries() or 0) do
        local title,_,_,_,header,_,done=GetQuestLogTitle(i)
        if title and not header and (not done or done==0) then
            for j=1,math.min(20,GetNumQuestLeaderBoards(i) or 0) do
                local line,kind,finished=GetQuestLogLeaderBoard(j,i)
                if line and (not finished or finished==0) and (not kind or kind=="monster" or kind=="event") then
                    local name=line:lower():gsub(":%s*%d+%s*/%s*%d+%s*$",""):gsub("^%s*%d+%s*/%s*%d+%s+","")
                    name=name:gsub("%s+slain%s*$",""):gsub("%s+killed%s*$",""):gsub("%s+defeated%s*$","")
                    name=name:gsub("^kill%s+",""):gsub("^defeat%s+",""):gsub("^slay%s+","")
                    local k=bossKey(name)
                    if k~="" then index[k]=(index[k] and index[k].."\n" or "")..title.."  -  "..line end
                end
            end
        end
    end
    return index
end
-- Alternate room centers for journal pins that fall off the depicted floor.
-- Key by both file and encounter. Never change the server's journal entries.
-- Lockout-only encounters. Prefer a real journal pin if one becomes available.
local missingRooms={
    TheObsidianSanctum={[736]={0,123,97},[738]={0,155,68},[740]={0,158,125}},
    Karazhan={[662]={6,142,182}}, -- Master's Terrace
    CoilfangReservoir={[624]={1,122,116}}, -- Strange Pool
    BlackwingLair={[615]={3,116,96}},
    SunwellPlateau={[726]={0,184,171}}, -- Dead Scar approach
}
local raidRooms={
    Naxxramas={
        [673]={2,132,73},[677]={2,91,93},[679]={2,205,32},
        [681]={4,105,114},[683]={4,149,91},[685]={4,228,57},
    },
    Karazhan={
        [653]={3,81,126},[657]={11,157,140},[658]={10,215,53},
        [660]={14,108,124},[661]={17,154,62},
    },
    TheEyeofEternity={[734]={1,115,100}},
    Ulduar={[757]={1,238,92}},
    BlackwingLair={[614]={3,105,43},[616]={4,105,74},[617]={4,210,145}},
    IcecrownCitadel={[848]={3,155,43},[856]={7,149,105}},
    CoTMountHyjal={[618]={0,26,139},[619]={0,43,125},[620]={0,129,91},[621]={0,146,79}},
    BlackTemple={
        [602]={2,123,35},[603]={2,123,178},[605]={3,187,170},
        [606]={3,162,94},[607]={5,203,74},[608]={6,141,88},[609]={7,158,141},
    },
    AhnQiraj={[717]={3,171,126}},
    SunwellPlateau={[727]={0,191,146}},
}
for file,extra in pairs(missingRooms) do
    local rooms=raidRooms[file] or {}
    raidRooms[file]=rooms
    for id,p in pairs(extra) do rooms[id]=p end
end
for _,rooms in pairs(raidRooms) do
    for _,p in pairs(rooms) do p[2],p[3],p.estimated=p[2]/300,p[3]/200,true end
end
local function journalPin(v,b)
    if b.pin and b.pin.estimated and not opts().raidRooms then return end
    local rooms=v and v[7] and opts().raidRooms and raidRooms[v[5]]
    if rooms and b.pin and missingRooms[v[5]] and missingRooms[v[5]][b.enc] then return b.pin end
    return rooms and rooms[b.enc] or b.pin
end
local function lootLocked(b)
    if not b.enc or not opts().mapLockouts then return false end
    local api=ProjectEbonhold and ProjectEbonhold.RaidLockout
    if not api or type(api.IsLooted)~="function" then return false end
    local ok,value=pcall(api.IsLooted,b.enc)
    return ok and (value==true or value==1)
end
-- Locks can expire or arrive after the instance snapshot. Check only
-- displayed encounters and rebuild only when their state changes.
local function lockChanged(m)
    if not (m.inside and m.inside[7] or m.book and m.book:IsShown() and m.book.selected and m.book.selected[7]) then return end
    local now=GetTime()
    if now<(m.lockDue or 0) then return end
    m.lockDue=now+2
    local roster=ProjectEbonhold and ProjectEbonhold.RaidLockoutData
    if m.roster~=roster or m.rosterCount~=(roster and #roster) then
        m.roster=roster;m.rosterCount=roster and #roster
        return true
    end
    if m.inside and m.inside[7] then
        for _,p in ipairs(m.points or {}) do
            if p.lockout~=lootLocked(p.boss) then return true end
        end
    end
    if m.book and m.book:IsShown() then
        for _,row in ipairs(m.book.rows) do
            if row:IsShown() and row.encounter and row.claimed~=lootLocked(row.encounter) then return true end
        end
    end
end
local function pinArt(frame,point,texture,focus)
    local j=ProjectEbonhold and ProjectEbonhold.Journal
    local portrait=point and point.boss and not focus and point.boss.icon and opts().mapPortraits
    if frame.icon.SetTexCoord then frame.icon:SetTexCoord(0,1,0,1) end
    frame.icon:SetTexture(texture)
    if portrait and j and type(j.SetBossIcon)=="function" then
        local ok,result=pcall(j.SetBossIcon,frame.icon,point.boss)
        if not ok or result==false or (frame.icon.GetTexture and not frame.icon:GetTexture()) then
            frame.icon:SetTexture(texture)
        end
    end
    frame.icon:Show()
    if point and point.lockout and not frame.cross then
        local cross=frame:CreateTexture(nil,"OVERLAY")
        cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
        cross:SetSize(12,12);cross:SetPoint("BOTTOMRIGHT",2,-2)
        frame.cross=cross
    end
    if frame.cross then show(frame.cross,point and point.lockout) end
end
local function bossPoints(m)
    m.journal=ProjectEbonhold and ProjectEbonhold.JournalData
    m.points={}
    if m.findPin and m.findPin.kind=="Boss" and UI.bossDown(m.findPin.name) then m.findPin=nil;m.pinFile=nil end
    if not m.inside then return end
    local journal=UI.mapEncounter(m.inside)
    local run=m.inside==m.active and UI.mapRun()
    local states={}
    for _,b in ipairs(run and run.bosses or {}) do states[bossKey(b.name)]=b end
    for _,b in ipairs(journal and journal.bosses or {}) do
        local p=journalPin(m.inside,b)
        if type(p)=="table" and p[1]==m.floor and type(p[2])=="number" and type(p[3])=="number" then
            local k=bossKey(b.name)
            local state=states[k]
            local dead=(state and (state.dead or state.looted)) or UI.bossDown(b.name)
            local quest=m.tasks[k]
            local required=opts().mapObjectives and not dead and (state~=nil or quest~=nil)
            local status=state and (state.looted and "Looted" or dead and "Defeated" or (m.inside[7] and "Raid objective" or "Dungeon objective"))
            local lockout=m.inside[7] and lootLocked(b)
            local tip=b.name..(lockout and "\nRaid loot already claimed" or "")..(p.estimated and "\nEstimated raid room" or "")..(status and "\n"..status or "")..(quest and "\n"..quest or "")
            table.insert(m.points,{b.name,p[2],p[3],dead,boss=b,lockout=lockout,required=required,quest=quest,tip=tip})
        end
    end
end
-- Only the player's actual floor is projected onto the minimap. A remote
-- journal preview must never change this layer's coordinate system.
local insideWidths={300,240,180,120,80,50}
local outsideWidths={1400/3,400,1000/3,800/3,200,400/3}
-- Interface 30300 has no Line object. Rasterize only visible segments
-- into a reusable strip pool. The route is stored in reverse walking order.
local function clearLine(owner)
    local r=owner and owner.routeLine
    if not r or not r.path then return end
    for i=1,r.used do r[i]:Hide() end
    r.used=0;r.path=nil
end
local function cropAxis(start,delta,bound,lo,hi)
    if delta==0 then
        if start<0 or start>bound then return 1,0 end
        return lo,hi
    end
    local a,b=-start/delta,(bound-start)/delta
    if a>b then a,b=b,a end
    return math.max(lo,a),math.min(hi,b)
end
local function miniTransform(facing)
    local z=clamp(Minimap.GetZoom and Minimap:GetZoom() or 0,0,5)
    local indoor=IsIndoors and IsIndoors() or false
    local outer=GetCVar and tonumber(GetCVar("minimapZoom") or "")
    local inner=GetCVar and tonumber(GetCVar("minimapInsideZoom") or "")
    if outer and inner and outer~=inner then indoor=z==inner end
    local size=Minimap:GetWidth()
    local scale=size/(indoor and insideWidths or outsideWidths)[z+1]
    local a=GetCVar and GetCVar("rotateMinimap")=="1" and facing or 0
    local cos,sin=math.cos(a),math.sin(a)
    return size,scale,cos,sin
end

-- Portal coordinates provide a bearing only. Clip before sampling, even
-- when the actual destination is thousands of yards outside the minimap.
local function crumbs(host,w,h,x,y,u,v,round)
    if not host then return end
    local pool=host.ledgerTrail
    if not pool and not x then return end
    if not pool then pool={used=0};host.ledgerTrail=pool end
    if pool.x==x and pool.y==y and pool.u==u and pool.v==v and pool.w==w and pool.h==h and pool.round==round then return end
    pool.x,pool.y,pool.u,pool.v,pool.w,pool.h,pool.round=x,y,u,v,w,h,round
    local count=0
    if x and w>0 and h>0 then
        local dx,dy=u-x,v-y
        local len=math.sqrt(dx*dx+dy*dy)
        local lo,hi=cropAxis(x-3,dx,w-6,0,1)
        lo,hi=cropAxis(y-3,dy,h-6,lo,hi)
        if round and len>0 then hi=math.min(hi,(w/2-4)/len) end
        local last=math.min(len-6,hi*len)
        for dist=math.max(10,lo*len),last,11 do
            count=count+1
            local dot=pool[count]
            if not dot then
                dot=rect(host,0,0,4,4,.68,.53,1,1)
                dot:SetDrawLayer("OVERLAY",5);pool[count]=dot
            end
            dot:ClearAllPoints()
            dot:SetPoint("CENTER",host,"TOPLEFT",x+dx*dist/len,-y-dy*dist/len)
            dot:Show()
            if count==128 then break end
        end
    end
    for i=count+1,pool.used do pool[i]:Hide() end
    pool.used=count
end
function UI.portalTrail(p,pos,host)
    local c=opts()
    local valid=p and pos and pos.serverMap==p.map and pos.north and pos.west
    if valid and c.miniRouteLine and Minimap then
        local w,k,co,si=miniTransform(GetPlayerFacing and GetPlayerFacing() or 0)
        local dx,dy=(pos.west-p.west)*k,(pos.north-p.north)*k
        local hud=UI.widgets.map and UI.widgets.map.hdMap
        local host=hud and hud.used>0 and hud:IsShown() and hud or Minimap
        if host~=Minimap then crumbs(Minimap) end
        crumbs(host,w,w,w/2,w/2,w/2+dx*co-dy*si,w/2+dx*si+dy*co,c.shape~=1)
    else
        crumbs(Minimap)
        if UI.widgets.map then crumbs(UI.widgets.map.hdMap) end
    end
    local z=valid and host and (p.bounds or ProjectEbonhold and ProjectEbonhold.PortalData and ProjectEbonhold.PortalData[p.area])
    if z and c.zoneRouteLine and z.left~=z.right and z.top~=z.bottom then
        local w,h=host:GetWidth(),host:GetHeight()
        crumbs(host,w,h,w*(z.left-pos.west)/(z.left-z.right),h*(z.top-pos.north)/(z.top-z.bottom),w*p.x,h*p.y)
    else crumbs(WorldMapButton or WorldMapDetailFrame) end
end
local function lineSegment(r,x,y,u,v)
    local dx,dy=u-x,v-y
    local lo,hi=cropAxis(x,dx,r.w,0,1)
    lo,hi=cropAxis(y,dy,r.h,lo,hi)
    if r.round and lo<hi then
        local a,b=x-r.w/2,y-r.h/2
        local length=dx*dx+dy*dy
        local dot=a*dx+b*dy
        local disc=dot*dot-length*(a*a+b*b-(r.w/2-2)^2)
        if disc<=0 or length==0 then return end
        local root=math.sqrt(disc)
        lo=math.max(lo,(-dot-root)/length);hi=math.min(hi,(-dot+root)/length)
    end
    if lo>=hi then return end
    local n=math.max(1,math.ceil(math.min(math.abs(dx),math.abs(dy))*(hi-lo)/2))
    local step=(hi-lo)/n
    local w,h=math.abs(dx)*step+3,math.abs(dy)*step+3
    for i=1,n do
        if r.used>=r.limit then return end
        local t=lo+(i-.5)*step
        local px,py=x+dx*t,y+dy*t
        local l,b=math.max(0,px-w/2),math.max(0,py-h/2)
        local width,height=math.min(r.w,px+w/2)-l,math.min(r.h,py+h/2)-b
        r.used=r.used+1
        local strip=r[r.used]
        if not strip then
            strip=rect(r.parent,0,0,2,2,.10,.95,.85,1)
            strip:SetDrawLayer("OVERLAY",6);r[r.used]=strip
        end
        strip:ClearAllPoints();strip:SetPoint("TOPLEFT",r.parent,"TOPLEFT",l,-b)
        strip:SetSize(width,height);strip:Show()
    end
end
local function drawRoute(owner,mini,file,level,w,h,sx,sy,ox,oy,cos,sin,round)
    local path=selected and selected.path
    local dim=floorSizes[file] and floorSizes[file][level]
    if not path or not dim or selected.file~=file or not guide or not guide.px or guide.file~=file then
        clearLine(owner);return
    end
    local r=owner.routeLine
    if not r then r={parent=owner.canvas or owner,used=0,limit=mini and 220 or 1100};owner.routeLine=r end
    local ax,ay=guide.px,guide.py
    if r.w==w and r.h==h and r.path==path and r.count==#path and r.level==level and r.round==round and
        r.sx==sx and r.sy==sy and r.cos==cos and r.sin==sin and r.start==guide.floor and
        math.abs(r.ox-ox)<.5 and math.abs(r.oy-oy)<.5 and
        math.abs(r.ax-ax)*sx<.5 and math.abs(r.ay-ay)*sy<.5 then return end
    local old=r.used
    r.w,r.h,r.round,r.used=w,h,round,0
    r.path,r.count,r.level,r.sx,r.sy,r.cos,r.sin=path,#path,level,sx,sy,cos,sin
    r.start,r.ox,r.oy,r.ax,r.ay=guide.floor,ox,oy,ax,ay
    local x,y
    if level==guide.floor then
        if mini then x,y=w/2,h/2 else x,y=ox+ax*sx,oy+ay*sy end
    end
    for i=#path,1,-1 do
        local p=path[i]
        if p.level~=level then x=nil
        else
            local u,v
            if mini then
                local dx,dy=(p.x-ax)*sx,(p.y-ay)*sy
                u,v=w/2+dx*cos-dy*sin,h/2+dx*sin+dy*cos
            else u,v=ox+p.x*sx,oy+p.y*sy end
            if x then lineSegment(r,x,y,u,v) end
            x,y=u,v
            if r.used>=r.limit then break end
        end
    end
    for i=r.used+1,old do r[i]:Hide() end
end
local function guidanceEnabled()
    local c=opts()
    return c.bossArrow or (c.bossRoutes and (c.zoneRouteLine or c.miniRouteLine))
end
local function clearGuide()
    clearLine(guide);clearLine(map)
    selected=nil;pendingNext=nil
    if guide then
        guide.arrow:Hide();guide.arrow.target=nil
        if not (opts().miniBossPins or opts().mapFlights or opts().mapInstances) then guide:Hide() end
    end
end
local function rotateArrow(t,a)
    if t.SetRotation then t:SetRotation(a);return end
    local c,s=math.cos(a)*.5,math.sin(a)*.5
    t:SetTexCoord(.5-c+s,.5-s-c,.5-c-s,.5-s+c,.5+c+s,.5+s-c,.5+c-s,.5+s+c)
end
local followResult
local function resizeMini(g,file,level)
    g.file=file;g.floor=level
    g.active=runMap()
    g.chosen=g.active
    entrances(g)
    g.dim=floorSizes[file] and floorSizes[file][level]
    local r=regions[file]
    if not g.inside and r and level==0 then g.dim={r[4]*1600/3,r[5]*1600/3} end
    if g.inside and not g.tasks then g.tasks=objectives() end
    bossPoints(g)
    g.changed=nil
end
local function placePin(g,i,p,x,y,size,focus)
    local b=g.icons[i]
    if not b then
        b=CreateFrame("Frame",nil,g);g.icons[i]=b
        b.icon=fill(b,1,1,1,1)
        b.flag=text(b,0,0,14,"CENTER");b.flag:ClearAllPoints()
        b.flag:SetPoint("CENTER",b,"TOPRIGHT",0,-1);b.flag:SetText(gold.."!")
        b:EnableMouse(true)
        b:SetScript("OnEnter",function(self)
            if UI.tips("map") and GameTooltip then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(self.point.tip);GameTooltip:Show()
            end
        end)
        b:SetScript("OnHide",UI.clearHelp);b:SetScript("OnLeave",UI.clearHelp)
        b:SetScript("OnMouseUp",function(self,mouse)
            if mouse=="RightButton" then clearGuide()
            elseif self.point and self.point.travel then followResult(self.point.travel)
            elseif self.point and not self.point[4] and not UI.bossDown(self.point[1]) and guidanceEnabled() then
                pendingNext=nil
                selected={file=g.file,level=g.floor,x=self.point[2],y=self.point[3],name=self.point[1],run=UI.mapRun() and UI.mapRun().name}
            end
        end)
    end
    if b.point~=p or b.focus~=focus or b.size~=size then
        b.point=p;b.focus=focus;b.size=size
        pinArt(b,p,p.art or "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"..(focus and 1 or 8),focus)
        b:SetSize(size,size);show(b.flag,p.required and not focus)
    end
    x=math.floor(x+.5);y=math.floor(y+.5)
    if b.x~=x or b.y~=y then
        b.x=x;b.y=y;b:ClearAllPoints();b:SetPoint("CENTER",g,"CENTER",x,y)
    end
    if not b:IsShown() then b:Show() end
end
-- Map sketches in 501 x 334 atlas coordinates. Repeated points join branches.
-- A different floor at the start of a new chain never implies a staircase.
local sketches={
    StockadeGenerous={
        {1,250,268,250,121,250,81},
        {1,73,71,109,88,164,115,202,121,250,121,302,121,339,128,392,153,433,174},
        {1,339,128,347,103},
    },
    Ragefire={
        {1,306,25,343,37,335,59,331,117,330,186,344,224,309,231,300,203,299,107,279,90,260,102,260,143,246,165,245,210,205,193},
        {1,205,193,166,183,165,213,157,243,165,282},
        {1,166,183,135,210,134,258,128,281,163,302,193,302,208,288},
        {1,205,193,205,221,222,235,245,210},
    },
    ScarletMonastery={
        {1,422,276,416,265,380,265,380,219,358,197,324,201,324,188,144,188,122,188,122,170},
        {2,66,82,73,59,104,59,104,166,128,166,127,234,154,234,154,293},
        {2,154,234,193,234,193,208,226,208,226,134,262,134,262,66,417,66,417,249},
        {3,306,317,316,313,316,242,338,242,338,210,366,210,366,167,392,167,392,130,365,130,365,89,338,89,338,67,394,67,394,36},
        {4,312,309,300,294,245,294,245,277,218,277,218,219,207,219,207,161,245,161,246,91,246,56},
    },
    TheDeadmines={
        {1,150,44,121,41,116,76,97,88,117,91,119,135,138,157,138,181,160,197,189,204,229,210,210,246,219,270,218,288,247,291,286,290,324,304,306,265,306,244,285,228,284,203,302,191},
        {2,62,253,62,203,113,196,128,172,161,163,203,163,213,137,209,104,225,77,248,61,267,64,281,88,308,78,331,100,338,133,332,164,309,191,278,183,266,150,273,120,286,112,304,125,304,153},
    },
    WailingCavernsLite={
        {1,330,249,333,229,317,221,291,228,270,224,276,196,254,193,228,202,209,205,172,211,144,185,131,160,150,143,171,134,191,151,202,190,228,202,227,175,239,159,260,150,285,143,284,123,270,106,258,86},
        {1,144,185,134,205,150,222,174,229,177,248},
        {1,284,123,291,134,314,145,328,167,355,182,356,200,341,191,316,181,277,174,250,176,228,202},
    },
    Gnomeregan={
        {1,245,39,295,47,319,56,322,92,288,131,295,149,289,189,320,228,363,231,387,223,407,215},
        {1,289,189,268,210,231,210,204,184,204,147,227,122,268,122,288,131},
        {1,204,184,213,197,203,209,184,198,170,208,186,225,166,250,213,294,245,294},
        {2,380,155,296,151,274,163,271,211,251,226,183,226,162,183,127,162,83,175,61,209,101,220,123,229},
        {2,61,209,66,253,91,281,132,291,168,278,183,226},
        {3,144,127,183,166,167,188,192,217,180,273,184,289,220,289,252,297,264,223,192,217},
        {3,264,223,293,201,321,242,371,244,373,218,425,207,429,158},
        {4,336,270,303,291,275,266,252,273,215,232,140,211,142,156,156,99},
    }
}
sketches.TheStockade=sketches.StockadeGenerous
sketches.WailingCaverns=sketches.WailingCavernsLite
-- Additional floor sketches use a 300 x 200 coordinate grid.
local atlasPaths={
    VaultofArchavon={
        {1,147,176,147,110,147,73,147,34},
        {1,108,110,147,110,187,110},
        {1,147,73,187,73},
    },
    TheArgentColiseum={
        {1,81,104,137,104,153,104,169,104},
        {1,153,88,153,104,153,120},
        {2,153,145,159,71},
    },
    Naxxramas={
        {1,155,161,115,159,99,138,95,87,113,68,134,88,142,91,162,99,185,94},
        {1,113,68,90,43,79,28},
        {1,113,68,136,46,210,46},
        {2,108,158,111,134,132,120,151,103,151,130,183,140,203,139,203,79,179,69},
        {2,179,69,168,86,155,79,132,73},
        {2,111,134,91,122,91,93},
        {2,179,69,162,47,88,47},
        {2,203,79,192,53,205,32},
        {3,194,43,179,59,150,59,130,94,102,109,118,130,137,145,185,145,194,118,184,111},
        {3,102,109,91,153},
        {3,102,109,99,55,99,37},
        {4,105,53,105,114},
        {4,105,53,149,53,149,91},
        {4,149,53,198,55,228,57},
        {4,198,55,198,108,161,146,101,146},
        {5,159,101,135,81,105,50,91,54,93,98,93,138,126,145,159,101},
        {5,159,101,196,62,211,46,226,52,228,107,228,143,193,143,159,101},
        {5,105,50,122,31,204,31,211,46},
        {6,227,144,169,135,114,125,101,107,101,74,113,31},
    },
    TheEyeofEternity={
        {1,115,158,115,100,177,100},
    },
    TheObsidianSanctum={
        {0,155,68,156,83,150,96},
        {0,202,96,189,86,181,73,170,71,155,68},
        {0,202,96,186,109,173,120,158,125,155,109,150,96},
        {0,150,96,135,96,123,97},
    },
    Karazhan={
        {1,181,163,163,139,139,165},
        {1,163,139,187,134,172,115,172,83,145,83},
        {2,117,173,75,153,77,103,133,65,135,43,112,44},
        {2,135,43,219,53},
        {3,155,184,159,128,147,111,147,99,85,97,81,126},
        {3,147,111,210,112,214,79},
        {4,161,165,174,132,213,132,215,101,250,100},
        {4,215,101,168,84,127,78,110,48,77,41,35,41,35,69,51,69},
        {4,127,78,110,98,66,98,51,69},
        {5,140,171,182,170,228,149,240,102,205,63,154,47},
        {6,105,46,153,97,181,116,188,136,156,154,142,182},
        {7,151,133,171,98,150,124,110,124,171,41,213,72,234,125},
        {8,107,97,89,113,135,141,167,78,132,65,107,97},
        {9,108,152,77,114,109,121,150,103,139,63,159,52},
        {10,88,117,76,100,122,55,157,97,215,53},
        {11,195,58,128,101,157,140},
        {12,115,40,56,85,96,138,115,173,166,130},
        {13,161,159,105,89},
        {14,243,114,215,95,184,69,153,96,108,124},
        {15,68,75,101,119,165,67,211,126,244,149},
        {16,137,136,101,128,65,111,73,66,111,52,145,82,192,87,198,138},
        {17,151,177,120,164,129,130,153,110,154,62},
    },
    GruulsLair={
        {1,275,172,237,155,198,150,161,111,139,134,65,128,58,97,67,57},
    },
    MagtheridonsLair={
        {1,181,35,207,35,207,113,207,148},
    },
    MoltenCore={
        {1,79,45,97,44,115,22,148,28,126,68,98,96,87,145,115,142,141,152,159,170},
        {1,98,96,116,109,136,132,165,142,191,129,193,88,203,63,211,38},
        {1,165,142,151,154,159,170},
        {1,191,129,202,132,206,121},
        {1,202,132,216,135,238,165,249,166},
        {1,216,135,226,103,242,112,241,134},
        {1,193,88,174,82,145,98,166,110},
    },
    Ulduar={
        {0,159,188,144,162,145,114,146,68,146,26},
        {0,146,68,139,53,110,53},
        {0,139,53,160,53},
        {1,110,152,110,63,82,59,46,59,46,113},
        {1,110,63,111,26},
        {1,110,63,171,61,171,92,238,92},
        {2,153,173,138,141,129,123,154,111,175,128,164,145,138,141},
        {2,129,123,93,148,70,148},
        {2,154,111,159,51},
        {2,175,128,194,127},
        {2,175,128,184,101,207,97},
        {3,93,104,83,125,116,132,169,121,203,121,204,79},
        {4,130,166,131,81},
        {5,116,154,162,129,204,152},
        {5,162,129,162,69},
    },
    CoilfangReservoir={
        {1,110,170,108,141,119,117,122,79,93,79,99,53,122,53,143,38,178,56,178,74,159,79,122,79},
        {1,119,117,175,117,217,118},
        {1,119,117,122,116},
    },
    TempestKeep={
        {1,150,177,150,118,121,81,73,100},
        {1,150,118,178,80,221,99},
        {1,121,81,150,52,178,80},
        {1,150,52,150,29},
    },
    BlackwingLair={
        {1,157,166,127,119,103,83,103,54,136,52},
        {2,138,43,106,64,126,86,88,111,126,161,147,148,161,164,173,156,143,119},
        {3,160,167,145,115,143,88,119,87,92,86,70,60,94,50,105,43},
        {3,119,87,116,96},
        {4,51,115,105,74,138,127,118,145},
        {4,138,127,163,112,181,138,210,145},
    },
    OnyxiasLair={
        {1,101,41,110,63,130,69,130,107,181,169,203,174,205,68},
    },
    ZulAman={
        {0,36,106,66,106,66,86,103,61,105,46},
        {0,66,106,103,106,132,106,166,106,220,107,272,106},
        {0,103,106,103,130,121,153},
        {0,166,106,166,139},
        {0,166,106,169,47},
    },
    ZulGurub={
        {0,72,96,114,99,133,105,141,134,136,156},
        {0,133,105,115,149},
        {0,133,105,132,81,110,57,94,41},
        {0,110,57,144,48,167,55,193,67,183,96,162,112,169,124,190,139},
        {0,162,112,151,107,147,80},
    },
    IcecrownCitadel={
        {1,117,17,117,120,117,169},
        {2,137,51,137,76,112,84,99,111,112,138,137,148},
        {2,137,76,161,83,175,110,162,138,137,148},
        {3,155,152,155,43},
        {4,110,183,110,133,110,42},
        {5,156,151,156,107,110,107,89,107,59,107,33,108},
        {5,89,107,89,84,59,84},
        {5,89,107,89,131,59,131},
        {5,156,107,156,30},
        {5,156,107,230,107,230,147,230,184},
        {6,85,105,105,132,154,146,154,64},
        {6,154,146,203,132,223,105},
        {7,149,178,149,105},
        {8,106,150,148,100,211,115},
    },
    CoTMountHyjal={
        {0,18,149,26,139,43,125,64,127,98,105,129,91,146,79,164,100,190,104,223,86,230,68},
    },
    BlackTemple={
        {1,54,190,65,144,65,82,110,82,110,38,129,38},
        {2,78,35,123,35,123,63,110,63,110,139,123,139,123,178},
        {2,123,63,181,63,181,139,123,139},
        {3,162,94,162,43,224,43,224,168,187,170},
        {4,222,138,105,138,105,111,118,77,118,28},
        {5,25,102,25,132,68,132,81,113,81,74,203,74},
        {6,208,38,208,158,142,158,141,88},
        {7,103,40,158,40,158,141},
    },
    RuinsofAhnQiraj={
        {0,194,32,168,70,171,107,212,120,178,174,152,151,119,152},
        {0,168,70,149,89,116,71,93,73},
    },
    AhnQiraj={
        {1,99,78,136,69,138,44,156,31,186,46,217,36},
        {1,99,78,90,75,81,101,102,131,111,147,87,164},
        {1,111,147,143,166,168,149,188,147},
        {1,188,147,157,129,132,93},
        {2,145,177,133,137,138,102},
        {3,142,45,131,82,158,110,171,126},
    },
    TheRubySanctum={
        {0,149,59,147,109,149,151},
        {0,106,111,147,109,204,110},
    },
    SunwellPlateau={
        {0,114,28,93,51,94,102,149,102,163,129,191,146,197,182},
        {0,149,102,215,102,230,104,219,137,191,146},
        {0,197,182,184,171,191,146},
        {1,139,49,140,47,97,82,85,115,100,153,143,172,171,157,186,134,138,124},
    },
    ShadowfangKeep={
        {1,211,115,214,103,184,92,179,106,199,110,211,115},
        {1,184,92,172,130,179,129,181,138,198,142},
        {1,172,130,107,110,84,100,82,117,91,146,99,143},
        {1,82,117,85,142,77,142,61,184,50,162},
        {1,61,184,24,171,45,118,57,86,79,94,91,68,108,57,125,82,158,97,166,81},
        {2,178,23,165,32,148,76,139,71,91,154,84,171},
        {3,141,167,162,156,217,27,172,16,153,64,132,122,159,131},
        {4,154,177,149,155,116,135,104,102,117,72,146,55,185,63,174,76,172,87},
        {5,185,63,147,54,117,70,105,102,112,131,149,156,153,137,183,130,194,104,182,74},
        {6,134,172,149,179,167,124,177,107,181,87,207,94,222,60,192,40},
    },
    BlackfathomDeeps={
        {1,105,31,130,21,153,33,159,72,138,82,117,99,99,120,79,105,62,81,44,87,30,72},
        {1,99,120,99,152,94,175,131,184,154,178,174,181},
        {1,154,178,166,164,178,143,157,110},
        {2,117,48,117,78,109,100,90,125,107,146,119,134,121,162,156,163,160,139},
        {2,156,163,187,167,219,170,257,173},
    },
    RazorfenKraul={
        {1,217,169,188,161,185,146,207,144,232,138,243,109,226,81,201,78,194,84,177,73,171,60,194,66,217,56,251,69,264,83,250,114,232,138},
        {1,185,146,161,139,160,120,146,96,138,111,123,119,111,98,89,94,79,65,65,60,52,96,31,87,19,108,34,145},
    },
    RazorfenDowns={
        {1,73,43,95,39,105,55,93,86,73,114,84,126,116,90,145,85,172,94,201,82,228,73,252,83,257,91},
        {1,116,90,137,95,153,106,151,130,133,145,113,137,112,115,135,118},
    },
    Uldaman={
        {1,175,185,168,166,176,146,162,144,146,146,133,154,113,148,122,138,108,133,96,111,106,100,136,100,142,81,115,83,104,63,120,58,125,34},
    },
    ZulFarrak={
        {0,170,189,177,126,158,80,166,59,132,30,90,35,112,62,97,81,95,84,125,110,132,70,166,59},
    },
    Maraudon={
        {1,74,179,74,151,75,131,62,132,59,102,73,87,88,86,104,70,115,56,115,40},
    },
    TheTempleOfAtalHakkar={
        {1,150,19,150,50,150,86,150,132,150,149,147,178,207,174},
        {1,150,50,124,59,108,90,121,120,150,132,180,119,193,92,181,62,150,50},
        {1,121,120,90,130,72,130,74,91},
    },
    BlackrockDepths={
        {1,135,175,144,168,139,152,147,140,131,122,131,108,142,92,169,73,183,66,230,66,265,66},
    },
    BlackrockSpire={
        {1,100,91,89,87,88,72,112,72,113,54,91,54},
        {1,100,91,130,87,150,87,165,93,183,93,194,61},
        {1,150,87,147,65,154,49},
    },
    DireMaul={
        {1,67,114,136,114,154,114,154,127,203,127,226,122},
        {1,203,127,203,100,179,102},
    },
    Scholomance={
        {1,117,131,117,106,97,96},
        {1,117,106,187,107,209,102,241,128},
        {2,149,18,149,52,117,52,104,84,104,114,128,115,133,128,159,152},
    },
    Stratholme={
        {1,199,176,199,117,227,107,254,81,255,91},
        {1,199,117,179,107,179,66,151,49,116,65,117,78,91,80,67,94,58,110,81,150,56,167},
        {2,197,178,207,165,196,151,181,117,198,102,219,93,198,63,177,58,149,40,128,41,112,40},
    },
    HellfireRamparts={
        {1,151,137,161,118,143,96,128,60,117,40},
        {1,161,118,172,99,185,90,198,68},
        {1,161,118,128,140,105,163},
    },
    TheBloodFurnace={
        {1,146,181,174,180,174,112,149,98,144,82,108,82,96,90,91,65,98,36,123,44,150,44,173,44,201,64,207,84,190,96,175,83},
    },
    TheSlavePens={
        {1,146,177,146,156,146,107,146,38},
        {1,146,156,167,150,174,111,173,80,181,85,210,68,235,96,267,97,271,112,257,135},
    },
    TheUnderbog={
        {1,85,140,104,121,106,151,148,154,153,185,190,184,211,183,233,165,228,121,216,99,230,91,236,57},
        {1,230,91,205,78,198,47,176,52,149,53,122,50,129,82,109,96,87,69,73,94,85,140},
    },
    ManaTombs={
        {1,101,29,101,57,124,59,144,58,181,60,181,100,165,114,165,135,182,150,182,168,126,168,98,168,98,100,98,69,124,69,124,59},
    },
    AuchenaiCrypts={
        {1,132,158,132,116,132,81,132,44},
        {2,76,35,138,35,139,132,139,177,222,177,221,98},
    },
    CoTHillsbradFoothills={
        {0,273,111,244,148,229,129,204,140,151,120,175,102,175,67,149,63},
    },
    SethekkHalls={
        {1,221,79,221,55,177,55,177,103,144,103,146,136,146,180},
        {2,159,181,159,167,130,167,130,178,79,178,79,150,97,150,97,112,98,55,137,55},
    },
    TheMechanar={
        {1,148,179,148,141,122,141,122,117,115,105,115,57,155,63,182,58},
        {2,82,155,82,121,142,121,158,105,158,55,143,38},
    },
    ShadowLabyrinth={
        {1,66,23,66,41,92,41,115,51,115,74,97,78,59,78},
        {1,97,78,80,93,80,119,72,145,79,175,160,175,160,113,160,76,243,79},
    },
    TheSteamvault={
        {1,52,70,52,55,83,55,119,49,146,74,163,24},
        {1,146,74,158,92,151,137,123,143,96,167},
        {1,158,92,186,87,244,87},
    },
    TheShatteredHalls={
        {1,185,187,177,176,177,157,100,157,96,124,102,106,89,99,89,29,162,29,162,69,202,69,202,110},
    },
    MagistersTerrace={
        {1,248,86,248,112,200,112,117,112,85,111,82,100,22,100},
        {2,128,185,128,111,128,47,171,43,171,53,249,53},
    },
    CoTTheBlackMorass={
        {0,219,123,210,141,185,145,168,149,168,129,151,117,131,118},
    },
    TheArcatraz={
        {1,123,174,124,74,177,74,177,47,202,49,206,66},
        {2,262,100,269,86,257,77,179,77,151,66,87,58,84,110,95,149,73,149},
        {3,69,177,90,177,90,56,113,61,187,61},
    },
    TheBotanica={
        {1,271,76,246,100,203,98,157,98,144,114,131,104,144,77,144,54,130,48,104,32,77,52,58,56,58,94,21,96,43,140,59,160,102,179,102,73},
    },
    UtgardeKeep={
        {1,139,161,89,179,74,174,62,152,93,132,75,78,98,62,149,55,179,63,208,145,229,125,238,150},
        {2,84,124,120,114,130,154,148,169,177,120,160,79,145,40},
        {3,102,107,88,72,145,57,155,100,181,92,213,76,228,70},
    },
    TheNexus={
        {1,110,175,109,135,80,135,66,130,56,102,67,72,83,83,83,51,115,42,160,43,186,44},
        {1,160,43,160,91,153,126,169,145},
        {1,153,126,135,135,109,135},
    },
    AzjolNerub={
        {1,264,146,253,100,189,97,112,97,71,111},
        {2,177,73,176,41,150,31,130,48,93,80,129,116},
        {3,39,173,69,84,112,89,150,90},
    },
    Ahnkahet={
        {1,236,28,227,52,207,52,210,89,190,99,161,91,121,97,64,101},
        {1,161,91,157,110,145,147},
    },
    DrakTharonKeep={
        {1,69,192,88,163,106,164,112,176,140,175,143,85,170,63,170,41,197,38,193,65,208,95},
        {2,152,144,114,144,106,132,106,54,151,54,171,43,171,26,142,26},
    },
    VioletHold={
        {1,212,43,201,49,181,83,142,109,89,89,71,59},
        {1,59,132,91,113,142,109,186,110,226,106},
        {1,142,109,168,144,202,163},
    },
    Gundrak={
        {1,65,104,79,139,104,157,140,131,162,97},
        {1,140,131,118,98},
        {1,140,131,140,51},
    },
    Ulduar77={
        {1,150,26,150,72,150,109,123,109,120,120},
        {1,150,109,150,174},
        {1,150,109,207,109,254,154},
    },
    HallsofLightning={
        {1,12,107,97,107,97,144,151,144,165,144,165,107,266,107,268,88},
        {1,97,107,130,74,165,107},
        {2,175,35,175,59,134,59,134,42,115,42},
        {2,134,59,134,109,175,109,175,138,183,148,126,151,59,151,58,104},
    },
    HallsofReflection={
        {1,143,163,127,127,106,149},
    },
    PitofSaron={
        {0,120,161,120,133,155,122,184,112,206,106},
        {0,120,133,140,79,132,46},
    },
    CoTStratholme={
        {1,151,159,134,136,169,131,184,100,170,79,198,51},
        {1,170,79,146,94,95,92},
    },
    TheForgeofSouls={
        {1,191,181,185,169,207,159,214,136,196,111,165,122,130,100,146,83,130,62,149,40,130,24},
    },
    Nexus80={
        {1,149,159,147,125,132,85,181,101,212,134},
        {2,146,150,146,96,138,38},
    },
    UtgardePinnacle={
        {1,81,140,107,140,110,168,137,169},
        {1,117,87,166,87,166,39},
        {2,135,20,132,75,117,107,128,107,128,79,104,68,98,76,98,139,115,142,141,145,158,145,158,171,183,171,183,135,202,138,205,127},
    },
}
-- Paired landings only. Independent wings stay disconnected.
local landings={
    IcecrownCitadel={{4,110,183,5,230,184}},
    Karazhan={{1,187,134,2,219,53},{2,135,43,3,155,184},{3,159,128,4,174,132},
        {6,181,116,7,171,41},{7,110,124,8,89,113},{9,77,114,10,76,100},
        {14,215,95,15,211,126},{15,244,149,16,198,138},{16,198,138,17,151,177}},
    Ulduar={{1,111,26,2,153,173}},
    BlackwingLair={{2,161,164,3,160,167},{3,143,88,4,118,145}},
    AuchenaiCrypts={{1,132,44,2,76,35}},
    SethekkHalls={{1,146,180,2,159,181}},
    TheArcatraz={{1,206,66,2,262,100}},
    UtgardeKeep={{2,145,40,3,88,72}},
    ShadowfangKeep={{4,185,63,5,185,63},{5,149,156,6,149,179}},
    HallsofLightning={{1,268,88,2,175,35}},
}
local function gap(a,b)
    if a.level~=b.level then return math.huge end
    local x,y=a.x-b.x,a.y-b.y
    return math.sqrt(x*x+y*y)
end
local function node(nav,level,x,y)
    local d=nav.sizes[level]
    if d then return {level=level,x=x*d[1],y=y*d[2]} end
end
local function nearest(nav,p,limit,baseOnly)
    local found
    for i=1,baseOnly and nav.baseCount or #nav.nodes do
        local q=nav.nodes[i]
        if q.level==p.level and math.abs(q.x-p.x)<=limit then
            local d=gap(q,p)
            if d<=limit then limit=d;found=q end
        end
    end
    return found,limit
end
local function connect(a,b)
    if not a or not b or a==b then return end
    local cost=a.level==b.level and gap(a,b) or 12
    a.edges[b]=cost;b.edges[a]=cost
end
local function insertNode(nav,p)
    p.edges={};nav.nodes[#nav.nodes+1]=p
    return p
end
local function network(file,learn)
    local nav={file=file,sizes=floorSizes[file],nodes={},learn=learn}
    local width,height=501,334
    if atlasPaths[file] then width,height=300,200 end
    for _,line in ipairs(sketches[file] or atlasPaths[file] or {}) do
        local prev
        for i=2,#line,2 do
            local p=node(nav,line[1],line[i]/width,line[i+1]/height)
            if p then
                local anchor=nearest(nav,p,.1) or insertNode(nav,p)
                if prev then
                    local steps=math.ceil(gap(prev,anchor)/9)
                    local last=prev
                    for j=1,steps-1 do
                        local mid=insertNode(nav,{level=p.level,x=prev.x+(p.x-prev.x)*j/steps,y=prev.y+(p.y-prev.y)*j/steps})
                        connect(last,mid);last=mid
                    end
                    connect(last,anchor)
                end
                prev=anchor
            end
        end
    end
    if file=="TheDeadmines" then
        connect(nearest(nav,node(nav,1,302/501,191/334),1), (nearest(nav,node(nav,2,62/501,253/334),1)))
    end
    for _,pair in ipairs(landings[file] or {}) do
        local a=node(nav,pair[1],pair[2]/width,pair[3]/height)
        local b=node(nav,pair[4],pair[5]/width,pair[6]/height)
        if a and b then connect(nearest(nav,a,1),(nearest(nav,b,1))) end
    end
    nav.baseCount=#nav.nodes
    if not learn then return nav end
    local log=EchoLedgerArchive()
    if type(log.mapTrails)~="table" then log.mapTrails={} end
    local all=log.mapTrails
    if type(all[file])~="table" then
        while #all>=12 do
            local old=table.remove(all,1)
            if type(old)=="string" then all[old]=nil end
        end
        all[#all+1]=file;all[file]={}
    end
    nav.saved=all[file];nav.ids={}
    for i=1,math.min(#nav.saved,900) do
        local r=nav.saved[i]
        if type(r)=="table" and nav.sizes[r[1]] and type(r[2])=="number" and type(r[3])=="number"
            and r[2]>=0 and r[2]<=1 and r[3]>=0 and r[3]<=1 then
            local p=node(nav,r[1],r[2],r[3])
            local close=nearest(nav,p,5,true)
            nav.ids[i]=insertNode(nav,p);p.id=i
            if close and not close.id then connect(close,p) end
            for j=4,math.min(#r,12) do connect(p,nav.ids[r[j]]) end
        end
    end
    return nav
end
local function record(nav,p,x,y,now)
    if not nav.saved then return end
    if nav.time and now-nav.time>1 then nav.last=nil end
    nav.time=now
    local last=nav.last
    if last and gap(last,p)<5 then return end
    local near=nearest(nav,p,3)
    if not near or not near.id then
        if #nav.saved>=900 then nav.last=nil;return end
        local r={p.level,x,y}
        nav.saved[#nav.saved+1]=r
        p.id=#nav.saved;insertNode(nav,p)
        connect(p,nearest(nav,p,5,true))
        near=p
    end
    if last and (gap(last,near)<=14 or last.level~=near.level) and not last.edges[near] then
        local i,j=math.max(last.id,near.id),math.min(last.id,near.id)
        local r=nav.saved[i]
        if #r<12 then r[#r+1]=j;connect(last,near) end
    end
    nav.last=near
end
-- One shortest-path search per selection, shared by every candidate.
local function paths(nav,p)
    local root,offset=nearest(nav,p,12)
    if not root then return {},{} end
    local dist,prev,heap={[root]=offset},{},{{root,offset}}
    while #heap>0 do
        local top=heap[1]
        local tail=table.remove(heap)
        if #heap>0 then
            local i=1
            while i*2<=#heap do
                local j=i*2
                if heap[j+1] and heap[j+1][2]<heap[j][2] then j=j+1 end
                if tail[2]<=heap[j][2] then break end
                heap[i]=heap[j];i=j
            end
            heap[i]=tail
        end
        local u,d=top[1],top[2]
        if dist[u]==d then
            for v,w in pairs(u.edges) do
                local cost=d+w
                if not dist[v] or cost<dist[v] then
                    dist[v]=cost;prev[v]=u
                    local i=#heap+1
                    while i>1 do
                        local j=math.floor(i/2)
                        if heap[j][2]<=cost then break end
                        heap[i]=heap[j];i=j
                    end
                    heap[i]={v,cost}
                end
            end
        end
    end
    return dist,prev
end
local function route(nav,p,t,dist,prev)
    local goal=node(nav,t.level,t.x,t.y)
    if not goal then return math.huge end
    local last,cost=nil,math.huge
    for q,d in pairs(dist) do
        local r=gap(q,goal)
        if r<=10 and d+r<cost then last=q;cost=d+r end
    end
    if not last then return gap(p,goal) end
    local path={goal}
    while last do path[#path+1]=last;last=prev[last] end
    t.path=path
    return cost
end
local function chooseNext(g,p,run)
    local journal=UI.mapEncounter(g.active)
    if not journal then return end
    local live={}
    for _,b in ipairs(run.bosses) do if not b.dead and not b.looted and not UI.bossDown(b.name) then live[bossKey(b.name)]=true end end
    local dist,prev={},{}
    if opts().bossRoutes then dist,prev=paths(g.nav,p) end
    local best,score
    for _,b in ipairs(journal.bosses or {}) do
        local q=journalPin(g.active,b)
        if live[bossKey(b.name)] and type(q)=="table" and g.nav.sizes[q[1]] and type(q[2])=="number" and type(q[3])=="number" then
            local t={file=g.file,level=q[1],x=q[2],y=q[3],name=b.name,run=run.name}
            local d=route(g.nav,p,t,dist,prev)
            if not t.path then d=d==math.huge and 200000+math.abs(q[1]-p.level) or 100000+d end
            if not best or d<score then best=t;score=d end
        end
    end
    selected=best;pendingNext=nil
end
local function navigate(g,x,y)
    local c=opts()
    if not x or not g.dim or not g.inside or (WorldMapFrame and WorldMapFrame:IsShown()) then
        if g.nav then g.nav.last=nil end
        return
    end
    local run=UI.mapRun()
    local learn=c.learnRoutes and run and g.active==g.inside and true or false
    if not g.nav or g.nav.file~=g.file or g.nav.learn~=learn then
        g.nav=network(g.file,learn)
        if selected then selected.path=nil;selected.retry=nil end
    end
    local nav=g.nav
    if not learn and not selected and not pendingNext then return end
    local p=node(nav,g.floor,x,y)
    local now=GetTime()
    if learn and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then record(nav,p,x,y,now) else nav.last=nil end
    if pendingNext and run and pendingNext==run.name and g.active==g.inside then chooseNext(g,p,run) end
    local t=selected
    if not t or t.file~=g.file then return end
    if not c.bossRoutes then t.path=nil;t.retry=nil;return end
    if t.lastLevel and t.lastLevel~=p.level and (not t.path or t.path[#t.path].level~=p.level) then t.path=nil;t.retry=nil end
    t.lastLevel=p.level
    local path=t.path
    if path and path[#path].level==p.level and gap(p,path[#path])>20 then t.path=nil end
    if not t.path and (not t.retry or now>=t.retry and (not t.origin or gap(t.origin,p)>4)) then
        t.origin=p
        t.retry=now+2
        route(nav,p,t,paths(nav,p))
    end
    path=t.path
    if not path then return end
    while #path>1 and gap(p,path[#path])<4.5 do table.remove(path) end
    local step=path[#path]
    if step.level~=p.level then
        if step.level==t.level or #path>1 then return nil,step.level==0 and "Go outside" or "Go to floor "..step.level end
        t.path=nil;return
    end
    if #path>1 then return step end
end
local function aim(g,x,y,facing)
    local step,transition=navigate(g,x,y)
    local a=g.arrow
    if not selected or not opts().bossArrow then a:Hide();return end
    local t=selected
    local hint
    if t.file~=g.file then hint="Check current map"
    elseif transition then hint=transition
    elseif not step and t.level~=g.floor then hint=t.level==0 and "Outside" or "Floor "..t.level
    elseif not x or not g.dim then hint="Position unavailable"
    else
        local east,north=(t.x-x)*g.dim[1],(y-t.y)*g.dim[2]
        if step then east,north=step.x-x*g.dim[1],y*g.dim[2]-step.y end
        local d=math.sqrt(east*east+north*north)
        if not step and d<5 then hint="At marker"
        elseif not facing then hint="Facing unavailable"
        else
            a.angle=math.atan2(-east,north)-facing
            rotateArrow(a.icon,a.angle)
            a.range:SetText((step and "Turn  " or t.path and "" or "Direct  ")..math.floor(d+.5).." yd")
        end
    end
    if hint then a.angle=nil;a.range:SetText(hint) end
    show(a.icon,not hint)
    if a.target~=t then a.target=t;a.name:SetText(gold..t.name) end
    if not a:IsShown() then a:Show() end
end
local function updateMini(g,dt)
    g.elapsed=g.elapsed+dt
    if g.elapsed<(selected and .075 or .15) then return end
    g.elapsed=0
    local c=opts()
    if (selected or (UI.field and UI.field.point and UI.field.point.boss)) and UnitIsDeadOrGhost and UnitIsDeadOrGhost("target") then UI.checkBossTarget(true) end
    local file,level=liveZone()
    if g.changed or g.file~=file or g.floor~=level or travelChanged(g) or g.journal~=(ProjectEbonhold and ProjectEbonhold.JournalData) then
        resizeMini(g,file,level)
    elseif lockChanged(g) then bossPoints(g) end
    local x,y,facing
    if g.dim and GetPlayerMapPosition then
        x,y=GetPlayerMapPosition("player")
        if not x or not y or x<0 or y<0 or x>1 or y>1 or (x==0 and y==0) then x,y=nil,nil end
        facing=GetPlayerFacing and GetPlayerFacing()
    end
    g.px=x and x*g.dim[1];g.py=y and y*g.dim[2]
    aim(g,x,y,facing)
    local n=0
    local line=x and c.miniRouteLine and c.bossRoutes and selected and selected.path
    if not line then clearLine(g) end
    local pins=g.inside and g.points or g.near
    local count=(not g.inside or c.miniBossPins) and #pins or 0
    if line or (x and count>0) then
        local size,scale,cos,sin=miniTransform(facing)
        if line then drawRoute(g,true,file,level,size,size,scale,scale,0,0,cos,sin,c.shape~=1) end
        for i=1,count do
            local p=pins[i]
            local focus=selected and selected.file==file and selected.level==level and selected.name==p[1]
            local side=c.miniBossSize+(focus and 5 or p.required and 2 or 0)
            local e,h=(p[2]-x)*g.dim[1]*scale,(y-p[3])*g.dim[2]*scale
            local dx,dy=e*cos+h*sin,h*cos-e*sin
            local limit=(size-side)/2
            local edge=c.shape==1 and math.max(math.abs(dx),math.abs(dy)) or math.sqrt(dx*dx+dy*dy)
            if not p[4] and (not p.option or c[p.option]) and (edge<=limit or focus) then
                if edge>limit then dx,dy=dx*limit/edge,dy*limit/edge end
                n=n+1;placePin(g,n,p,dx,dy,side,focus)
            end
        end
    end
    for i=n+1,#g.icons do if g.icons[i]:IsShown() then g.icons[i]:Hide() end end
end
function UI.miniBossRefresh(reset)
    if reset then
        if guide then guide.nav=nil end
        clearGuide()
        if guide then guide:Hide() end
        return
    end
    if not guide then return end
    local run=UI.mapRun()
    if selected and (not guidanceEnabled() or selected.run and (not run or selected.run~=run.name)) then clearGuide() end
    local point=UI.field and UI.field.point
    local search=point and point.boss
    local function finished(name)
        if UI.bossDown(name) then return true end
        if not run then return false end
        local key=bossKey(name)
        for _,b in ipairs(run.bosses) do
            if (b.dead or b.looted) and bossKey(b.name)==key then return true end
        end
    end
    local searchDone=search and finished(search)
    if searchDone then UI.trackSearch(nil) end
    if (selected and finished(selected.name)) or (not selected and searchDone) then
        clearGuide()
        if run and opts().autoBoss and not run.cleared then pendingNext=run.name end
    end
    guide.changed=true;guide.tasks=nil
    if not run or pendingNext~=run.name or not opts().autoBoss then pendingNext=nil end
    local active=UI.mapState and (opts().miniBossPins or selected or pendingNext or (opts().learnRoutes and run)) and (run or (IsInInstance and IsInInstance()))
    if UI.mapState and (opts().mapFlights or opts().mapInstances) then
        local file=liveZone()
        if regions[file] or file=="Dalaran" then active=true end
    end
    show(guide,active)
    if not active then guide.nav=nil;clearGuide() end
end
function UI.attachBossGuide(f)
    if not guide then
        local g=CreateFrame("Frame",nil,Minimap)
        guide=g;f.bossLayer=g;g.icons={};g.elapsed=1;g:SetAllPoints(Minimap)
        g:SetScript("OnUpdate",updateMini)
        local a=CreateFrame("Frame",nil,g);g.arrow=a;a:Hide()
        a:SetPoint("TOP",UIParent,"TOP",0,-34);a:SetSize(228,46);a:SetFrameStrata("DIALOG")
        fill(a,.015,.035,.055,.91)
        a.icon=rect(a,6,5,36,36,1,1,1);a.icon:SetDrawLayer("ARTWORK")
        a.icon:SetTexture("Interface\\Minimap\\MinimapArrow")
        a.name=text(a,49,4,175);a.range=text(a,49,24,175)
        a:EnableMouse(true);a:SetScript("OnMouseUp",function(_,mouse) if mouse=="RightButton" then clearGuide() end end)
    end
    guide:SetFrameLevel(Minimap:GetFrameLevel()+2)
    UI.miniBossRefresh()
end
-- The Journal numbers outdoor encounters from zero on these multi-level maps.
local outdoor={SunwellPlateau=true,Ulduar=true,TheObsidianSanctum=true}
local browse
-- The atlas uses 1600/3 yard tiles, measured east and south from tile 0.
-- Project the same world point onto either side of a zone boundary.
local tileYards=1600/3
local function bounds(file)
    local r=regions[file]
    if not r then return end
    return (32-r[2])*tileYards,(32-r[3])*tileYards,r[4]*tileYards,r[5]*tileYards,r[1]
end
local function entrance(v)
    if not v then return end
    if v[1]<0 or v[2]==32 and v[3]==32 then
        -- Some instances only have a DragonUI entrance, no DBC return point.
        local doors=DragonUI and DragonUI.WorldMap and DragonUI.WorldMap.Entrances
        for file,list in pairs(doors or {}) do
            if regions[file] then
                for _,p in ipairs(list) do
                    if p.name==v[4] and p.x and p.y then return file,p.x,p.y end
                end
            end
        end
        return
    end
    local best,x,y,score
    for file,r in pairs(regions) do
        if r[1]==v[1] then
            local u,w=(v[2]-r[2])/r[4],(v[3]-r[3])/r[5]
            -- Overlapping zones share the same world location. Avoid edge slivers.
            local distance=(u-.5)^2+(w-.5)^2
            if u>=0 and u<=1 and w>=0 and w<=1 and (not score or distance<score) then
                best,x,y,score=file,u,w,distance
            end
        end
    end
    return best,x,y
end
local function mapPoint(file,level,x,y,title,arrival)
    local left,top,width,height,id=bounds(file)
    local dim=floorSizes[file] and floorSizes[file][level]
    if not id and dim then
        left,top,width,height,id=0,0,dim[1],dim[2],file
    end
    if not id or not x or not y then return end
    return {file=file,level=level,x=x,y=y,title=title,arrival=arrival or "At destination",
        west=left-x*width,north=top-y*height,map=id,indoor=not regions[file],
        bounds={left=left,right=left-width,top=top,bottom=top-height}}
end
local function project(p,file,level)
    if p.indoor then
        if file==p.file and level==p.level then return p.x,p.y end
        return
    end
    local left,top,width,height,id=bounds(file)
    if id and id==p.map and level==0 then return (left-p.west)/width,(top-p.north)/height end
end
function UI.searchPosition(p)
    local file,level=liveZone()
    local inside=IsInInstance and IsInInstance()
    if p.enter and file==p.enter then
        if p.nextPoint then return nil,"inside" end
        return nil,"entered"
    end
    if p.boss and UI.bossDown(p.boss) then return nil,"entered" end
    p.valid=false
    if p.indoor then
        if file~=p.file or level~=p.level then return nil,"Go to "..p.file.." / floor "..p.level end
    elseif inside then return nil,"Leave instance for "..p.file end
    local left,top,width,height,id=bounds(file)
    if p.indoor then
        local r=p.bounds
        left,top,width,height,id=0,0,-r.right,-r.bottom,p.map
    end
    if id and GetPlayerMapPosition and not (WorldMapFrame and WorldMapFrame:IsShown()) then
        if id~=p.map then return nil,"Travel to "..p.file end
        local x,y=GetPlayerMapPosition("player")
        if x and y and (x~=0 or y~=0) then
            local pos=p.position or {};p.position=pos;p.valid=true
            pos.north,pos.west,pos.serverMap=top-y*height,left-x*width,id
            return pos
        end
    end
    if not p.indoor then
        local pos=UI.field.read("Ebonhold","PlayerPosition")
        if pos and pos.serverMap==p.map and pos.north and pos.west then
            p.position=pos;p.valid=true;return pos
        end
        if pos and pos.serverMap then return nil,"Travel to "..p.file end
    end
end
function UI.clearSearchTrail()
    if map then
        crumbs(map.canvas)
        if map.findPin then map.findPin=nil;map.pinFile=nil end
    end
end
followResult=function(r)
    if r.kind=="Portal" then
        if selected or pendingNext then clearGuide() end
        UI.trackPortal(r.id);return
    end
    if r.kind=="World" then return end
    local file,level=liveZone()
    local v=r.instance
    local point
    if v and file~=v[5] then
        local zone,x,y=entrance(v)
        if zone then
            point=mapPoint(zone,0,x,y,v[4].." entrance","Near entrance")
            point.enter=v[5]
            if r.x then point.nextPoint=mapPoint(r.file,r.level,r.x,r.y,r.name) end
        end
    elseif r.x then
        point=mapPoint(r.file,r.level,r.x,r.y,r.name,r.kind=="NPC near" and "Near last sighting" or nil)
    elseif r.kind=="Zone" then
        point=mapPoint(r.file,0,.5,.5,r.name.." center","Near zone center")
    elseif v and file==v[5] then
        UI.trackSearch(nil);shared.say("Already inside "..v[4]);return
    end
    if point and r.kind=="Entrance" then point.enter=r.enter end
    if point and r.kind=="Boss" then
        if point.nextPoint then point.nextPoint.boss=r.name
        elseif not point.enter then
            if UI.bossDown(r.name) then return end
            point.boss=r.name
        end
    end
    if point and (selected or pendingNext) then clearGuide() end
    UI.trackSearch(point)
    if point and point.boss then UI.miniBossRefresh() end
    if not point then shared.say("No mapped location for "..r.name..".") end
end

local function markers(m)
    local c=opts()
    local n=0
    local function mark(x,y,art,label,size,entry,slot,required,point)
        if not x or not y or not m.file then return end
        local u,v=(x-m.x)*m.zoom,(y-m.y)*m.zoom
        if u<0 or v<0 or u>1 or v>1 then return end
        n=n+1
        local b=m.pins[n]
        if not b then
            b=CreateFrame("Frame",nil,m.canvas);m.pins[n]=b;b:EnableMouse(true)
            b.icon=fill(b,1,1,1,1)
            b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",m.wheel)
            b:SetScript("OnMouseUp",function(self,mouse)
                if mouse and mouse~="LeftButton" then return end
                local point=self.sourcePoint
                if point and point.travel then
                    followResult(point.travel)
                    if self.entry then browse(m,self.entry) end
                elseif point and point.boss and not point[4] then
                    followResult({kind="Boss",instance=m.inside,file=m.file,level=m.floor,x=point[2],y=point[3],name=point[1]})
                end
            end)
            b:SetScript("OnEnter",function(self)
                if not UI.tips("map") then return end
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(self.tip);GameTooltip:Show()
            end)
            b:SetScript("OnLeave",UI.clearHelp);b:SetScript("OnHide",UI.clearHelp)
        end
        local px,py=math.floor(u*m.w+.5),math.floor(v*m.h+.5)
        if slot and slot>0 then px=px+(u>.5 and -1 or 1)*slot*(size+2) end
        if px~=b.px or py~=b.py then
            b.px,b.py=px,py;b:ClearAllPoints();b:SetPoint("CENTER",m.canvas,"TOPLEFT",px,-py)
        end
        if b.art~=art or b.sourcePoint~=point then
            b.art=art;b.sourcePoint=point;pinArt(b,point,art)
            b.rotates=art:find("MinimapArrow",1,true)
            b.angle=nil
        end
        if b.icon.SetRotation then
            local angle=b.rotates and GetPlayerFacing and GetPlayerFacing() or 0
            if b.angle~=angle then b.icon:SetRotation(angle);b.angle=angle end
        end
        if b.side~=size then b.side=size;b:SetSize(size,size) end
        b.entry=entry
        if required and not b.flag then
            b.flag=text(b,0,0,16,"CENTER")
            b.flag:ClearAllPoints();b.flag:SetPoint("CENTER",b,"TOPRIGHT",0,-2)
            b.flag:SetText(gold.."!")
        end
        if b.flag then show(b.flag,required) end
        if b.lastLabel~=label or b.tipX~=x or b.tipY~=y then
            b.lastLabel,b.tipX,b.tipY=label,x,y
            b.tip=(label or "Map").."   "..coords(x,y)
        end
        if not b:IsShown() then b:Show() end
    end
    local x,y
    if not m.remote and GetPlayerMapPosition and m.file then
        if c.mapParty then
            local raid=GetNumRaidMembers and GetNumRaidMembers() or 0
            for i=1,math.min(40,raid>0 and raid or GetNumPartyMembers and GetNumPartyMembers() or 0) do
                local u=(raid>0 and "raid" or "party")..i
                if UnitExists(u) and not (UnitIsUnit and UnitIsUnit(u,"player")) then
                    local a,b=GetPlayerMapPosition(u)
                    if a and b and (a>0 or b>0) then mark(a,b,"Interface\\TargetingFrame\\UI-RaidTargetingIcon_4",UnitName(u),c.mapPin) end
                end
            end
        end
        x,y=GetPlayerMapPosition("player")
        if x==0 and y==0 then x,y=nil,nil end
        mark(x,y,"Interface\\Minimap\\MinimapArrow",UnitName("player"),c.mapPin+7)
    end
    if travelChanged(m) then entrances(m) end
    for _,p in ipairs(m.near) do
        if c[p.option] then mark(p[2],p[3],p.art,p.tip,c.mapPin+5,p.entry,p.slot,false,p) end
    end
    if c.mapBossPins and m.inside then
        if m.journal~=(ProjectEbonhold and ProjectEbonhold.JournalData) then UI.refreshEncounter() end
        for _,p in ipairs(m.points) do
            if not p[4] then
                mark(p[2],p[3],"Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",
                    p.tip,c.mapPin+(p.required and 12 or 6),nil,nil,p.required,p)
            end
        end
    end
    local trail=false
    if c.mapGuide then
        local zone,a,b=destination()
        local p=UI.field and UI.field.point
        local sx,sy=x,y
        if p and p.file then
            a,b=project(p,m.file,m.floor)
            zone=a and m.file
            if m.remote and p.valid and p.position and zone then
                local left,top,width,height,id=bounds(m.file)
                if id and id==p.position.serverMap then
                    sx,sy=(left-p.position.west)/width,(top-p.position.north)/height
                end
            end
        end
        if c.zoneRouteLine and p and zone and zone==m.file and sx and sy and a and b then
            local w,h=m.w*m.zoom,m.h*m.zoom
            crumbs(m.canvas,m.w,m.h,(sx-m.x)*w,(sy-m.y)*h,(a-m.x)*w,(b-m.y)*h)
            trail=true
        end
        if zone and zone==m.file then mark(a,b,"Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",p and p.title or "Astral",c.mapPin+4) end
    end
    if not trail then crumbs(m.canvas) end
    if m.pinFile==m.file and m.pinFloor==m.floor and not (trail and m.findPin) then
        mark(m.pinX,m.pinY,"Interface\\TargetingFrame\\UI-RaidTargetingIcon_3",m.findPin and m.findPin.name or "Personal pin",c.mapPin+4)
    end
    for i=n+1,#m.pins do if m.pins[i]:IsShown() then m.pins[i]:Hide() end end
    local dim=floorSizes[m.file] and floorSizes[m.file][m.floor]
    if c.zoneRouteLine and c.bossRoutes and dim and selected and selected.path then
        drawRoute(m,false,m.file,m.floor,m.w,m.h,m.w*m.zoom/dim[1],m.h*m.zoom/dim[2],
            -m.x*m.w*m.zoom,-m.y*m.h*m.zoom,1,0,false)
    else clearLine(m) end
    local a,b=cursor(m)
    local value=(m.remote and "Atlas" or "You  "..coords(x,y))..(a and "    Cursor  "..coords(a,b) or "")
    if value~=m.last then m.info:SetText(value);m.last=value end
end
local function paint(m,x,y,z)
    local c=opts()
    m.zoom=clamp(z or 1,1,5)
    local edge=1-1/m.zoom
    m.x=clamp((x or .5)-.5/m.zoom,0,edge)
    m.y=clamp((y or .5)-.5/m.zoom,0,edge)
    m.w=clamp(c.mapWidth,360,1050);m.h=math.floor(m.w*2/3)
    if m.directory then
        local step=math.floor((m.w-12)/6)
        for i,b in ipairs(m.directory.filters) do
            b:ClearAllPoints();b:SetPoint("TOPLEFT",4+(i-1)*step,-3);b:SetWidth(step-2)
        end
    end
    m:SetSize(m.w+12,m.h+92);m.canvas:SetSize(m.w,m.h)
    m:SetScale(math.min(1,UIParent:GetWidth()/(m.w+20),UIParent:GetHeight()/(m.h+100)))
    m:SetAlpha(c.mapOpacity/100)
    m.title:SetWidth(m.w-264);m.info:SetWidth(m.w-257)
    local title=m.file and m.file:gsub("(%l)(%u)","%1 %2") or "Zone map"
    m.title:SetText(palette[c.accent][2]..title..(m.floor>0 and "  "..m.floor or ""))
    caption(m.reset,math.floor(m.zoom*100).."%","Reset zoom")
    drawTiles(m);markers(m)
end
local function zone(m,remote,level)
    if m.closeSearch then m.closeSearch() end
    if m.travel then m.travel:Hide();m.travel.record=nil;m.find:Show() end
    if m.globes then show(m.globes,remote=="World") end
    if m.file then
        m.previous={file=m.file,remote=m.remote,floor=m.floor,x=m.x+.5/m.zoom,y=m.y+.5/m.zoom,zoom=m.zoom}
    end
    m.remote=remote
    if remote then m.file,m.floor=remote,level or 0 else m.file,m.floor=liveZone() end
    if type(m.file)~="string" or not m.file:match("^[%w_%-]+$") then m.file=nil end
    m.dirty=nil
    if not remote then m.chosen=nil end
    m.active=runMap()
    m.tasks=m.tasks or objectives()
    entrances(m)
    if not remote and m.active and m.active[5]==m.file then m.inside=m.active end
    bossPoints(m);m.book:Hide()
    paint(m)
end
local raids={}
for _,v in ipairs(instances) do if v[7] then raids[#raids+1]=v end end
browse=function(m,v,page,all)
    local f=m.book
    f.selected=v;f.page=page or 1
    f.all=all
    local journal=v and UI.mapEncounter(v)
    local run=v and (v==m.active and UI.mapRun() or journal)
    local encounters={}
    for _,b in ipairs(journal and journal.bosses or {}) do encounters[bossKey(b.name)]=b end
    local bosses=run and run.bosses or {}
    local listing=not v and not run
    local list=listing and (all=="raids" and raids or instances) or bosses
    local pages=math.max(1,math.ceil(#list/7))
    f.page=clamp(f.page,1,pages)
    f.title:SetText(gold..(run and run.name or v and v[4] or all=="raids" and "Raids" or "Dungeons & raids"))
    for i,b in ipairs(f.rows) do
        b:Hide()
        local a=list[(f.page-1)*7+i]
        if a then
            b.entry=listing and a or nil
            b.boss=not listing and a.name or nil
            local k=bossKey(b.boss)
            b.encounter=encounters[k]
            b.point=b.encounter and journalPin(v,b.encounter);b.instance=run and run.name
            b.claimed=b.encounter and v[7] and lootLocked(b.encounter)
            local down=a.dead or a.looted or (v==m.active and UI.bossDown(a.name))
            local required=not down and opts().mapObjectives and (m.tasks[k] or v==m.active)
            b.raid=run and run.raid or v and v[7];b.torment=run and run.torment
            b.label:SetText(listing and ((a[7] and gold.."R  " or shared.mint.."D  ")..a[4])
                or ((b.claimed and "|cffff635cX  " or "")..(required and gold.."!  " or "")..(not b.point and muted.."No pin  " or b.point.estimated and muted.."~ " or "")..(down and muted.."Done  " or shared.mint)..(a.name or "?")))
            b:Show()
        end
    end
    f.count:SetText(#list==0 and "No boss data" or f.page.." / "..pages)
    show(f.prev,pages>1);show(f.next,pages>1)
    show(f.floor,v and (m.file~=v[5] or v[6]>1 or outdoor[v[5]]))
    if v then
        caption(f.floor,m.file==v[5] and (m.floor==0 and "Outside  >" or "Floor "..m.floor.."/"..v[6].."  >") or "View map")
    end
    f:Show()
end
local function focusBoss(m,v,p)
    if not v or type(p)~="table" or type(p[1])~="number" or type(p[2])~="number" or type(p[3])~="number" then return end
    if p[1]<0 or p[1]>math.max(0,v[6]) or p[2]<0 or p[2]>1 or p[3]<0 or p[3]>1 then return end
    local file,level=liveZone()
    m:Show();m.chosen=v
    if file==v[5] and level==p[1] then zone(m) else zone(m,v[5],p[1]) end
    paint(m,p[2],p[3],2)
    return true
end
local function library(m)
    local f=CreateFrame("Frame",nil,m.canvas);m.book=f
    f:SetPoint("TOPRIGHT",-4,-4);f:SetSize(261,226);f:SetFrameLevel(m.canvas:GetFrameLevel()+8)
    f:EnableMouse(true);UI.chromeFill(f,"panel");f:Hide()
    f.title=text(f,8,6,218);f.rows={}
    local function control(x,y,w,label,fn)
        local b=button(f,x,y,w,fn);UI.chromeFill(b,"control");caption(b,label);return b
    end
    control(231,2,25,"X",function() f:Hide() end)
    for i=1,7 do
        local b=UI.mapBossRow(f,29+(i-1)*21);f.rows[i]=b
        b:SetWidth(251);b.label=text(b,5,0,242)
        b:SetScript("OnMouseUp",function(self)
            if self.entry then browse(m,self.entry);return end
            if self.boss and f.selected and f.selected==m.active and UI.mapRun() then
                UI.focusRunBoss(self.boss,true);return
            end
            if not focusBoss(m,f.selected,self.point) then say("No journal location for this boss.");return end
            if guide and UI.mapState and guidanceEnabled() and f.selected[5]==liveZone()
                and IsInInstance and IsInInstance() and not UI.mapRun() then
                clearGuide()
                selected={file=f.selected[5],name=self.boss,level=self.point[1],x=self.point[2],y=self.point[3]}
                guide.elapsed=1;UI.miniBossRefresh()
            end
        end)
    end
    f.count=text(f,51,178,160,"CENTER")
    f.prev=control(4,174,34,"<",function() browse(m,f.selected,f.page-1,f.all) end)
    f.next=control(222,174,34,">",function() browse(m,f.selected,f.page+1,f.all) end)
    control(4,199,47,"All",function() browse(m,nil,1,true) end)
    f.raids=control(54,199,63,"Raids",function() browse(m,nil,1,"raids") end)
    f.floor=control(120,199,136,"View map",function()
        local v=f.selected
        if not v then return end
        local first=(v[6]<1 or outdoor[v[5]]) and 0 or 1
        local level=m.file==v[5] and m.floor<v[6] and m.floor+1 or first
        m.chosen=v;zone(m,v[5],level);browse(m,v,f.page)
    end)
end
-- Build the directory only on demand. No per-frame NPC scans or service calls.
local continents={{"Kalimdor","Kalimdor",1},{"Azeroth","Eastern",0},{"Northrend","Northrend",571},{"Expansion01","Outland",530}}
local sightings={}
local function sight(unit)
    if not UnitExists or not UnitExists(unit) or not UnitIsPlayer or UnitIsPlayer(unit)
        or not GetPlayerMapPosition or (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    local name=UnitName(unit)
    local file,level=liveZone()
    if not name or not file or not (regions[file] or floorSizes[file]) then return end
    local x,y=GetPlayerMapPosition("player")
    if not x or not y or x<=0 or y<=0 then return end
    for i=#sightings,1,-1 do
        local r=sightings[i]
        if r.name==name and r.file==file and r.level==level then
            r.x,r.y=x,y;return
        end
    end
    if #sightings>=128 then table.remove(sightings,1) end
    sightings[#sightings+1]={name=name,file=file,level=level,x=x,y=y}
end
local function stones()
    local svc=ProjectEbonhold and ProjectEbonhold.CheckpointService
    if svc and svc.GetCheckpoints then
        local ok,list=pcall(svc.GetCheckpoints)
        if ok and type(list)=="table" then return list,svc end
    end
    return {}
end
local function directory(d)
    local rows={}
    local function add(kind,name,file,x,y,level,aliases,id)
        if not name or type(file)~="string" or not file:match("^[%w_%-]+$") then return end
        if x and (type(x)~="number" or type(y)~="number" or x<0 or y<0 or x>1 or y>1) then return end
        rows[#rows+1]={kind=kind,name=name,file=file,x=x,y=y,level=level or 0,id=id,
            key=(kind.." "..name.." "..file.." "..(aliases or "")):lower()}
        return rows[#rows]
    end
    local pe=ProjectEbonhold or {}
    local areas=pe.CallboardMapAreas or {}
    local function area(id)
        local a=areas[(id or 0)-1]
        return a and a.name
    end
    local labels={}
    for id,a in pairs(areas) do
        if a.name then labels[a.name]=GetMapNameByID and GetMapNameByID(id+1) end
    end
    for file in pairs(regions) do
        add("Zone",labels[file] or file:gsub("(%l)(%u)","%1 %2"),file)
    end
    add("World","Azeroth overview","World",nil,nil,0,"global")
    for file,title in pairs({Azeroth="Eastern Kingdoms",Kalimdor="Kalimdor",Expansion01="Outland",Northrend="Northrend"}) do
        add("World",title,file,nil,nil,0,"continent")
    end
    for _,v in ipairs(instances) do
        local entry=add(v[7] and "Raid" or "Dungeon",v[4],v[5],nil,nil,(v[6]<1 or outdoor[v[5]]) and 0 or 1)
        entry.instance=v
        local file,x,y=entrance(v)
        if file then
            local door=add("Entrance",v[4].." entrance",file,x,y,0,v[7] and "raid entrances" or "dungeon entrances")
            door.enter=v[5]
        end
        local j=UI.mapEncounter(v)
        for _,b in ipairs(j and j.bosses or {}) do
            local p=journalPin(v,b)
            if p then
                local boss=add("Boss",b.name,v[5],p[2],p[3],p[1],"npc "..v[4])
                if boss then boss.instance=v end
            end
        end
    end
    local dragon=DragonUI and DragonUI.WorldMap
    for file,nodes in pairs(dragon and dragon.FlightPoints or {}) do
        for _,p in ipairs(nodes) do
            add("Flight",p.name.."  "..(p.faction or ""),file,p.x,p.y,0,"taxi flight master fly master flymaster npc")
        end
    end
    for _,p in ipairs(stones()) do
        local kind=p.kind and p.kind:find("MEETINGSTONE",1,true) and "Stone" or "Waystone"
        add(kind,(p.unlocked and "" or "[Locked] ")..p.name,area(p.mapId),p.x,p.y,0,"teleport waystone meeting stone travel "..p.id,p.id)
    end
    for _,src in ipairs(UI.field.read("AffixLoot","Tomes") or {}) do
        if type(src.boss)=="string" and src.zx and src.zy then
            add("Tome",src.boss,src.zone,src.zx,src.zy,0,"npc boss")
        end
    end
    for _,p in ipairs(sightings) do add("NPC near",p.name,p.file,p.x,p.y,p.level,"sighting") end
    local portals,mapId=UI.field.read("Portals","Open")
    for _,p in ipairs(portals or {}) do
        local z=pe.PortalData and pe.PortalData[p.area]
        if p.map==mapId and z and z.left~=z.right and z.top~=z.bottom then
            add("Portal","Demonic Portal #"..p.id,area(p.area),(z.left-p.y)/(z.left-z.right),
                (z.top-p.x)/(z.top-z.bottom),0,"wave defense astral",p.id)
        end
    end
    d.data=rows
end
local function navigation(m)
    local d=CreateFrame("Frame",nil,m.canvas);m.directory=d
    d:SetFrameLevel(m.canvas:GetFrameLevel()+16);d:SetPoint("TOPLEFT",3,-3);d:SetPoint("TOPRIGHT",-3,-3)
    d:SetHeight(232);d:EnableMouse(true);d:EnableMouseWheel(true);UI.chromeFill(d,"panel")
    d.rows={};d.results={};d:Hide()
    local box=CreateFrame("EditBox",nil,m);m.search=box
    box:SetPoint("TOPLEFT",116,-33);box:SetPoint("TOPRIGHT",-92,-33);box:SetHeight(22)
    box:SetAutoFocus(false);box:SetMaxLetters(60);box:SetFontObject(GameFontHighlightSmall)
    UI.chromeFill(box,"field")
    if box.SetTextInsets then box:SetTextInsets(7,6,0,0) end
    local hint=text(box,7,2,140,"LEFT");hint:SetText(muted.."Find on map...")
    local function close()
        d:Hide();box:ClearFocus();d.data=nil;d.results={}
        for _,b in ipairs(d.rows) do b.record=nil end
    end
    m.closeSearch=close
    local function render()
        local count=#d.results
        d.offset=clamp(d.offset,0,math.max(0,count-7))
        for i,b in ipairs(d.rows) do
            local r=d.results[d.offset+i];b.record=r
            if r then
                b.kind:SetText(r.kind);b.name:SetText(r.name)
                b.area:SetText(r.file);b:Show()
            else b:Hide() end
        end
        d.info:SetText(count==0 and "No matches" or ("%d-%d / %d"):format(d.offset+1,math.min(count,d.offset+7),count))
    end
    local function find(query)
        if not d.data then directory(d) end
        local q=query:lower():match("^%s*(.-)%s*$")
        q=q:gsub("%f[%a]masters%f[%A]","master"):gsub("%f[%a]waystones%f[%A]","waystone")
            :gsub("%f[%a]npcs%f[%A]","npc"):gsub("%f[%a]portals%f[%A]","portal")
            :gsub("%f[%a]dungeons%f[%A]","dungeon"):gsub("%f[%a]raids%f[%A]","raid")
        local list,terms={},{}
        for term in q:gmatch("%S+") do terms[#terms+1]=term end
        local continent
        if q=="" then
            for _,v in ipairs(continents) do if m.file==v[1] then continent=v[3] end end
        end
        for _,r in ipairs(d.data) do
            local match=q~="" or r.kind=="World" or r.kind=="Zone" and (not continent or regions[r.file][1]==continent)
            for _,term in ipairs(terms) do if not r.key:find(term,1,true) then match=false;break end end
            if match then list[#list+1]=r end
        end
        table.sort(list,function(a,b)
            if a.kind~=b.kind then return a.kind<b.kind end
            return a.name<b.name
        end)
        m.book:Hide();d.results=list;d.offset=0;d:Show();render()
    end
    local function jump(r)
        if not r then return end
        close()
        local file,level=liveZone()
        followResult(r)
        if r.file==file and level==r.level then zone(m) else zone(m,r.file,r.level) end
        if r.x and not (r.kind=="Boss" and UI.bossDown(r.name)) then
            m.pinFile,m.pinFloor,m.pinX,m.pinY=r.file,r.level,r.x,r.y
            m.findPin=r
            paint(m,r.x,r.y,2.5)
        end
        if r.kind=="Waystone" or r.kind=="Stone" then
            m.travel.record=r;m.find:Hide();m.travel:Show()
        end
    end
    for i=1,7 do
        local b=CreateFrame("Button",nil,d);d.rows[i]=b
        b:SetPoint("TOPLEFT",4,-(i-1)*25-28);b:SetPoint("TOPRIGHT",-4,-(i-1)*25-28);b:SetHeight(24)
        UI.chromeFill(b,i%2==1 and "row" or "alt")
        UI.highlight(b)
        b:SetScript("OnEnter",function(self) UI.hover(self,true) end)
        b:SetScript("OnLeave",UI.leaveButton)
        b.kind=text(b,5,3,78);b.name=text(b,86,3,160);b.area=text(b,0,3,108,"RIGHT")
        b.area:ClearAllPoints();b.area:SetPoint("TOPRIGHT",-4,-3)
        b.name:SetPoint("TOPRIGHT",-119,-3)
        b:SetScript("OnClick",function(self) jump(self.record) end)
    end
    d.info=text(d,10,207,120)
    local function control(parent,x,y,w,label,fn,right)
        local b=button(parent,x,y,w,fn,right);UI.chromeFill(b,"control");caption(b,label);return b
    end
    control(d,7,205,24,"X",close,true)
    control(d,35,205,35,">",function() d.offset=d.offset+7;render() end,true)
    control(d,74,205,35,"<",function() d.offset=d.offset-7;render() end,true)
    d:SetScript("OnMouseWheel",function(_,n) d.offset=d.offset-3*n;render() end)
    d.filters={}
    for i,k in ipairs({"Zone","Portal","Fly","Teleport","NPC","Dungeon"}) do
        local b=control(d,4+(i-1)*56,0,54,k,function() box:SetText(k);find(k) end)
        d.filters[i]=b
    end
    box:SetScript("OnEditFocusGained",function() find(box:GetText() or "") end)
    box:SetScript("OnTextChanged",function(self)
        local q=self:GetText() or "";show(hint,q=="")
        if m:IsShown() then find(q) end
    end)
    box:SetScript("OnEscapePressed",close)
    box:SetScript("OnEnterPressed",function() jump(d.results[d.offset+1]) end)
    m.zones=control(m,6,33,55,"Zones",function() if d:IsShown() then close() else find("") end end)
    m.back=control(m,64,33,46,"Back",function()
        close()
        local r=m.previous
        if not r then zone(m);return end
        if r.remote then zone(m,r.file,r.floor) else zone(m) end
        paint(m,r.x,r.y,r.zoom)
    end)
    m.travel=control(m,6,33,81,"Travel",function(self)
        local r=self.record
        if locked() then say("Travel is unavailable in combat.");return end
        local list,svc=stones()
        for _,p in ipairs(list) do
            if r and r.id==p.id and p.unlocked and type(svc.UseCheckpoint)=="function" then
                svc.UseCheckpoint(p.id);self:Hide();m.find:Show();return
            end
        end
        say("Waystone unavailable or locked.")
    end,true)
    m.travel:Hide()
    m.find=control(m,6,33,81,"Search",function() box:SetFocus();find(box:GetText() or "") end,true)
    m.travel:SetFrameLevel(m.find:GetFrameLevel()+1)
    m.globes=CreateFrame("Frame",nil,m.canvas)
    m.globes:SetSize(348,28);m.globes:SetPoint("BOTTOM",0,6);m.globes:Hide()
    fill(m.globes,.014,.026,.043,.94)
    for i,area in ipairs(continents) do
        local file=area[1]
        control(m.globes,3+(i-1)*86,3,84,area[2],function() zone(m,file,0) end)
    end
    m:SetScript("OnHide",close)
end

local function zoom(m,d)
    local z=clamp(m.zoom+d*.5,1,5)
    if z==m.zoom then return end
    local cx,cy=m.x+.5/m.zoom,m.y+.5/m.zoom
    local u,v=cursor(m)
    if u and v then
        cx=u+(cx-u)*m.zoom/z
        cy=v+(cy-v)*m.zoom/z
    end
    paint(m,cx,cy,z)
end
local function build()
    local m=CreateFrame("Frame","EchoLedgerMap",UIParent)
    m:SetFrameStrata("DIALOG");m:SetPoint("CENTER");m:SetClampedToScreen(true)
    m:EnableMouse(true);m:SetMovable(true);m:RegisterForDrag("LeftButton")
    m:SetScript("OnDragStart",function(self) self:StartMoving() end)
    m:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerMap") end
    UI.chromeFill(m,"panel")
    UI.chromeBand(m,30)
    m.title=text(m,11,8,212)
    m.canvas=CreateFrame("Frame",nil,m);m.canvas:SetPoint("TOPLEFT",6,-58)
    m.canvas:EnableMouse(true);m.canvas:EnableMouseWheel(true)
    m.tiles={};m.pins={};library(m);navigation(m)
    m.empty=text(m.canvas,0,0,310,"CENTER");m.empty:ClearAllPoints();m.empty:SetPoint("CENTER")
    m.empty:SetText("Zone unavailable. Try World map.")
    m.info=text(m,10,0,235);m.info:ClearAllPoints();m.info:SetPoint("BOTTOMLEFT",10,8)
    local function action(x,w,label,fn)
        local b=button(m,x,4,w,fn,true);UI.chromeFill(b,"control")
        caption(b,label);return b
    end
    m.close=action(6,24,"X",function() m:Hide() end)
    m.settings=action(33,38,"UI",function()
        m:Hide();UI.openPage("Minimap")
        if shared.edit and shared.edit.list then shared.edit.list:findLabel("Zone map") end
    end)
    m.plus=action(74,24,"+",function() zoom(m,1) end)
    m.reset=action(101,58,"100%",function() paint(m) end)
    m.minus=action(162,24,"-",function() zoom(m,-1) end)
    m.home=action(189,68,"Here",function()
        if not locked() and SetMapToCurrentZone and not (WorldMapFrame and WorldMapFrame:IsShown()) then SetMapToCurrentZone() end
        zone(m)
    end)
    m.detail=action(0,59,"HD",function() m.hd=not m.hd;drawTiles(m) end)
    m.detail:ClearAllPoints();m.detail:SetPoint("BOTTOMRIGHT",-191,5)
    m.bosses=action(0,85,"Bosses",function()
        m.closeSearch()
        if m.book:IsShown() then m.book:Hide() else browse(m,m.inside or (not m.remote and m.active)) end
    end)
    m.bosses:ClearAllPoints();m.bosses:SetPoint("BOTTOMRIGHT",-103,5)
    m.world=action(6,94,"World map",function(_,key)
        if key~="RightButton" then zone(m,"World",0);return end
        if locked() then say("The native map shortcut is unavailable in combat.");return end
        if ToggleWorldMap then m:Hide();ToggleWorldMap() end
    end)
    m.world:RegisterForClicks("LeftButtonUp","RightButtonUp")
    caption(m.world,"World map","World map","Choose a continent, then Zones. Right-click for the native map.")
    m.world:ClearAllPoints();m.world:SetPoint("BOTTOMRIGHT",-6,5)
    m.wheel=function(_,d) zoom(m,d) end
    m.canvas:SetScript("OnMouseWheel",m.wheel)
    m.canvas:SetScript("OnMouseUp",function(_,mouse)
        if mouse=="RightButton" then m.findPin=nil;m.pinFile=nil;markers(m);return end
        local u,v=cursor(m)
        if not u or not m.file then return end
        if IsShiftKeyDown and IsShiftKeyDown() then
            m.findPin=nil;m.pinFile,m.pinFloor,m.pinX,m.pinY=m.file,m.floor,u,v;markers(m)
        end
    end)
    m:RegisterEvent("PLAYER_TARGET_CHANGED")
    m:RegisterEvent("WORLD_MAP_UPDATE");m:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    m:RegisterEvent("QUEST_LOG_UPDATE")
    m:SetScript("OnEvent",function(self,event)
        if event=="PLAYER_TARGET_CHANGED" then sight("target");return end
        if not self:IsShown() then return end
        if event=="QUEST_LOG_UPDATE" then self.questDirty=true
        elseif not self.remote then self.dirty=true end
    end)
    m:SetScript("OnUpdate",function(self,dt)
        self.elapsed=(self.elapsed or 0)+dt
        if self.elapsed<.15 then return end
        self.elapsed=0
        if lockChanged(self) then
            bossPoints(self)
            if self.book:IsShown() and self.book.selected then browse(self,self.book.selected,self.book.page) end
        end
        if self.questDirty then
            self.questDirty=nil;self.tasks=objectives();UI.refreshEncounter()
        end
        if self.dirty then
            self.dirty=nil
            local file,level=liveZone()
            if file~=self.file or level~=self.floor then zone(self) else drawTiles(self);bossPoints(self);markers(self) end
        else markers(self) end
    end)
    return m
end
function UI.refreshEncounter()
    UI.miniBossRefresh()
    if not map or not map:IsShown() then return end
    map.active=runMap()
    if map.inside then bossPoints(map) end
    if map.book:IsShown() and not map.book.all then
        browse(map,map.book.selected,map.book.page)
    end
end
function UI.bindZoneMap()
    local c=opts()
    if guide and guide.roomMode~=c.raidRooms then
        guide.roomMode=c.raidRooms
        if selected and raidRooms[selected.file] then clearGuide() end
        UI.miniBossRefresh()
    end
    if map and map:IsShown() then map.hd=c.mapTerrain;map.tasks=objectives();UI.refreshEncounter();paint(map,map.x+.5/map.zoom,map.y+.5/map.zoom,map.zoom) end
    if locked() or not (GetBindingKey and SetOverrideBindingClick and ClearOverrideBindings) then return end
    local enabled=(c.ledgerM or c.mapKey) and not UI.saved
    if not enabled and not keyButton then return end
    if not keyButton then
        keyButton=CreateFrame("Button","EchoLedgerMapKey",UIParent)
        keyButton:RegisterForClicks("LeftButtonUp")
        keyButton:SetScript("OnClick",function() UI.zoneMap(false,true) end)
    end
    local keys=c.mapKey and {GetBindingKey("TOGGLEWORLDMAP")} or {}
    if c.ledgerM and keys[1]~="M" and keys[2]~="M" then keys[#keys+1]="M" end
    local stamp=enabled and table.concat(keys,",") or ""
    if stamp==keyButton.stamp then return end
    keyButton.stamp=stamp;ClearOverrideBindings(keyButton)
    if enabled then
        for _,k in ipairs(keys) do SetOverrideBindingClick(keyButton,false,k,"EchoLedgerMapKey","LeftButton") end
    end
end
function UI.focusRunBoss(name,fromMap)
    if not locked() and SetMapToCurrentZone and not (WorldMapFrame and WorldMapFrame:IsShown()) then SetMapToCurrentZone() end
    local v=runMap()
    local journal=v and UI.mapEncounter(v)
    for _,b in ipairs(journal and journal.bosses or {}) do
        if bossKey(name)==bossKey(b.name) then
            local point=journalPin(v,b)
            if not point then break end
            -- Inspecting an earlier kill should not switch the active route.
            for _,entry in ipairs(UI.mapRun().bosses) do
                if bossKey(entry.name)==bossKey(name) and (entry.dead or entry.looted or UI.bossDown(name)) then
                    map=map or build()
                    focusBoss(map,v,point)
                    return
                end
            end
            clearGuide()
            if guide and UI.mapState and guidanceEnabled() and type(point)=="table" and type(point[1])=="number"
                and type(point[2])=="number" and type(point[3])=="number" and point[2]>=0 and point[2]<=1 and point[3]>=0 and point[3]<=1 then
                selected={file=v[5],level=point[1],x=point[2],y=point[3],name=b.name,run=UI.mapRun().name}
                guide.elapsed=1;UI.miniBossRefresh()
            end
            if selected and not fromMap and not opts().bossOpenMap then return end
            map=map or build()
            map.tasks=nil;map.hd=opts().mapTerrain
            if focusBoss(map,v,point) then return end
        end
    end
    say("No journal location for "..name..".")
end
-- Reuse the zone atlas at the real minimap zoom. One minimap spans
-- less than one terrain tile, so at most four cropped textures are live.
local function clearHD(h)
    if h.used>0 then
        for i=1,h.used do h[i]:Hide() end
        h.used=0;h.arrow:Hide();crumbs(h)
    end
    h.cx=nil
end
local function updateHD(h,dt)
    h.age=h.age+dt
    h.check=(h.check or 0)+dt
    if h.age<.06 then return end
    h.age=0
    local c=opts()
    if not c.miniHD or c.shape~=1 or not GetPlayerMapPosition then clearHD(h);return end
    if h.check>=.4 or h.rotate==nil then
        h.rotate=GetCVar and GetCVar("rotateMinimap")=="1" or false
        h.check=0
    end
    if h.rotate or (IsIndoors and IsIndoors()) or
        (IsInInstance and IsInInstance()) or (WorldMapFrame and WorldMapFrame:IsShown()) then
        clearHD(h);return
    end
    local file,level=liveZone()
    local r=regions[file]
    if not r or level~=0 then clearHD(h);return end
    local x,y=GetPlayerMapPosition("player")
    if not x or not y or (x==0 and y==0) then clearHD(h);return end
    local facing=GetPlayerFacing and GetPlayerFacing() or 0
    if facing~=h.facing then rotateArrow(h.arrow,facing);h.facing=facing end
    -- Outdoors and north-up only. Avoid querying rotation and indoor CVars
    -- again on every movement sample.
    local size=Minimap:GetWidth()
    if not size or size<=0 then clearHD(h);return end
    local zoom=clamp(Minimap.GetZoom and Minimap:GetZoom() or 0,0,5)
    local tile=size/outsideWidths[zoom+1]*1600/3
    local cx,cy=r[2]+x*r[4],r[3]+y*r[5]
    if h.cx==cx and h.cy==cy and h.tile==tile and h.size==size and h.file==file then return end
    local half=size/(2*tile)
    local used=0
    for j=math.floor(cy-half),math.ceil(cy+half)-1 do
        local row=terrain[r[1]][j]
        for i=math.floor(cx-half),math.ceil(cx+half)-1 do
            local k=row and (i-row[1])*32
            if not k or k<0 or k>=#row[2] or row[2]:byte(k+1)==32 then
                h.used=math.max(used,h.used);clearHD(h);return
            end
            used=used+1
            local t=h[used]
            if not t then t=h:CreateTexture(nil,"BACKGROUND");h[used]=t end
            if t.row~=row or t.k~=k then
                t:SetTexture("Textures\\Minimap\\"..row[2]:sub(k+1,k+32)..".blp")
                t.row,t.k=row,k
            end
            local u,v=(i-cx+half)*tile,(j-cy+half)*tile
            local l,b=math.max(0,u),math.max(0,v)
            local right,bottom=math.min(size,u+tile),math.min(size,v+tile)
            t:ClearAllPoints();t:SetPoint("TOPLEFT",h,"TOPLEFT",l,-b)
            t:SetSize(right-l,bottom-b)
            t:SetTexCoord((l-u)/tile,(right-u)/tile,(b-v)/tile,(bottom-v)/tile)
            t:Show()
        end
    end
    for i=used+1,h.used do h[i]:Hide() end
    h.used,h.cx,h.cy,h.tile,h.size,h.file=used,cx,cy,tile,size,file
    h.arrow:Show()
end
function UI.mountHD(f)
    local h=f.hdMap
    if not h then
        h=CreateFrame("Button",nil,f);f.hdMap=h
        h:SetAllPoints(Minimap);h.used=0
        h.arrow=h:CreateTexture(nil,"ARTWORK")
        h.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
        h.arrow:SetSize(22,22);h.arrow:SetPoint("CENTER");h.arrow:Hide()
        h:RegisterForClicks("LeftButtonUp","RightButtonUp")
        h:SetScript("OnClick",function(_,key)
            if UI.saved or UI.unlocked then return end
            if key=="RightButton" then show(f.mapMenu,not f.mapMenu:IsShown())
            else f.mapMenu:Hide();UI.zoneMap(false,true) end
        end)
        h:EnableMouseWheel(true)
        h:SetScript("OnMouseWheel",function(_,d)
            if Minimap.GetZoomLevels and Minimap.SetZoom and Minimap.GetZoom then
                Minimap:SetZoom(clamp(Minimap:GetZoom()+d,0,Minimap:GetZoomLevels()-1))
            end
        end)
        h:SetScript("OnUpdate",updateHD)
        h:SetScript("OnHide",clearHD)
    end
    h:SetFrameLevel(f:GetFrameLevel()+2)
    if f.bossLayer then f.bossLayer:SetFrameLevel(f:GetFrameLevel()+3) end
    h.age=1;h.check=1;h:Show()
end
function UI.zoneMap(track,hd)
    if not track and map and map:IsShown() then map:Hide();return end
    local file=track and destination()
    if track and not file then say("Destination map unavailable.");return end
    if not track and SetMapToCurrentZone and not locked() and not (WorldMapFrame and WorldMapFrame:IsShown()) then SetMapToCurrentZone() end
    map=map or build()
    map.hd=hd or opts().mapTerrain;map.tasks=nil
    map:Show();zone(map,file and file~=liveZone() and file or nil)
    return true
end
end
do
local function tile(parent,w,label,fn)
    local b=button(parent,0,0,w,fn)
    b:ClearAllPoints();b:SetHeight(20)
    b.bg=UI.chromeFill(b,"control")
    b.keepColor=true;caption(b,label)
    b.label:ClearAllPoints();b.label:SetPoint("CENTER")
    return b
end
local function clickNative(b)
    if b and b.Click then b:Click("LeftButton") else say("This map control is unavailable.") end
end
function UI.buildMapButtons(f)
    local panel=CreateFrame("Frame",nil,f)
    f.mapMenu=panel;panel:SetSize(98,114);panel:EnableMouse(true)
    panel:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-4,24)
    panel:SetFrameLevel(f:GetFrameLevel()+6);UI.chromeFill(panel,"panel");panel:Hide()
    local function selectAction(fn)
        return function() panel:Hide();fn() end
    end
    panel.world=tile(panel,90,"World map",selectAction(function()
        if locked() then UI.zoneMap() elseif ToggleWorldMap then ToggleWorldMap() else clickNative(MiniMapWorldMapButton) end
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
    panel.zone=tile(panel,90,"Zone map",selectAction(function() UI.zoneMap() end))
    panel.zone:SetPoint("TOPLEFT",4,-69)
    panel.settings=tile(panel,90,"Settings",selectAction(function() UI.openPage("Minimap") end))
    panel.settings:SetPoint("TOPLEFT",4,-91)
    f.mapTools=tile(f,24,"...",function(_,mouse)
        if mouse=="RightButton" then panel:Hide();UI.zoneMap()
        else show(panel,not panel:IsShown()) end
    end)
    f.mapTools:RegisterForClicks("LeftButtonUp","RightButtonUp")
    caption(f.mapTools,"...","Map tools","Right-click for the zone map.")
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
            cell.bg=UI.chromeFill(cell,"row")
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
                if not (UI.saved or UI.unlocked) and (label~="Reaper" or not locked()) then fn() end
            end)
            b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",x,4)
            UI.chromeFill(b,"control");caption(b,"|cffbad8ed"..label,label)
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
