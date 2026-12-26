EchoLedgerModule("FieldData", function(UI,shared)
-- A read-only adapter for optional EbonAPI services. Never alter provider snapshots.
local F={history={},spec=1,tracked=0}
UI.field=F
local fallback=UI.astralDefaults or {}
local function options(committed)
    local db=committed and UI.saved or shared.db
    return db and db.hud and db.hud.astral or fallback
end
F.options=options
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c=pcall(fn,...)
    if ok then return a,b,c end
end
local function read(service,key,...)
    local obj=EbonAPI and EbonAPI[service]
    if type(obj)=="table" then return call(obj[key],...) end
end
local function spell(id)
    return call(GetSpellInfo,id) or read("EchoCatalog","BaseName",id) or "Echo #"..tostring(id)
end
local function group(id) return read("EchoCatalog","GroupKey",id) or id end
local function entry(rows,title,value,detail,ratio,icon)
    local r={title=title,value=tostring(value or ""),detail=detail or "",ratio=ratio,icon=icon}
    rows[#rows+1]=r
    return r
end
local function ordered(a,b) return a.title<b.title end
local function dirty(tab)
    if F.changed then F.changed(tab) end
end
function UI.recordImpact(f)
    if options(true).capture==false then return end
    if not f.stop or not f.start or f.stop<=f.start or not f.damage or f.damage<=0 then return end
    local sample={seconds=f.stop-f.start,damage=f.damage,echoes={},owned=f.owned or {}}
    for id,row in pairs(f.echoes or {}) do
        if (row[2] or 0)>0 then sample.echoes[id]=row[2] end
    end
    table.insert(F.history,1,sample)
    F.history[61]=nil
    dirty("impact")
end
function F.impact(rows)
    local cfg=options()
    local limit=cfg.fights or 60
    local totals={}
    for i,f in ipairs(F.history) do
        if i>limit then break end
        local function add(id)
            local t=totals[id] or {n=0,d=0,total=0,s=0,active=0}
            totals[id]=t
            local damage=f.echoes[id] or 0
            t.n=t.n+1;t.d=t.d+damage;t.total=t.total+f.damage;t.s=t.s+f.seconds
            if damage>0 then t.active=t.active+1 end
            if i==1 then t.last=damage end
        end
        for id,rank in pairs(f.owned) do if rank>0 then add(id) end end
        for id in pairs(f.echoes) do if not f.owned[id] then add(id) end end
    end
    for id,t in pairs(totals) do
        local ratio=t.d/t.total
        if cfg.zero~=false or t.d>0 then
            local r=entry(rows,spell(id),("%.1f%%   %.1f DPS"):format(100*ratio,t.d/t.s),
                ("%d/%d fights with damage   /   %d total   /   last %s"):format(t.active,t.n,t.d,t.last or "-"),ratio,id)
            r.score=cfg.sort==2 and ratio or cfg.sort==3 and t.d/t.s or t.d
        end
    end
    table.sort(rows,function(a,b)
        if cfg.sort==4 or a.score==b.score then return ordered(a,b) end
        return a.score>b.score
    end)
    return math.min(limit,#F.history).." / "..limit.." recent fights   /   direct damage   /   "..(cfg.capture==false and "Recording paused" or "Session only")
end
local function wish()
    local list=read("State","GetActiveWishlist")
    return list and list.echoes or {},list and list.name
end
local function owned()
    local counts,seen={},{}
    for _,key in ipairs({"GetOwned","GetLocked"}) do
        local data=read("State",key)
        if not data or not data.perks then return end
        for _,p in ipairs(data.perks) do
            local id=tonumber(p.spellId)
            if id then seen[id]=math.max(seen[id] or 0,tonumber(p.stack) or 0) end
        end
    end
    for id,n in pairs(seen) do local k=group(id);counts[k]=(counts[k] or 0)+n end
    return counts
end
function F.wishlist(rows)
    local cfg=options()
    local targets,name=wish()
    local counts=owned()
    local done,total=0,0
    for _,e in ipairs(targets) do
        local k=group(e.spellId)
        local n=counts and (counts[k] or 0)
        local goal=math.max(1,tonumber(e.stacks) or 1)
        local met=n and n>=goal
        if not e.avoid then total=total+1;if met then done=done+1 end end
        if (e.avoid and cfg.showAvoid~=false) or (not e.avoid and (not met or cfg.showCompleted~=false)) then
            local label=e.avoid and "Avoid" or met and "Complete" or n and ("Need "..(goal-n)) or "Waiting"
            local r=entry(rows,spell(e.spellId),(n or "?").."/"..goal.."   "..label,
                e.avoid and "Excluded by your active wishlist" or "Select to find tome sources for this family",n and n/goal,e.spellId)
            r.family=k;r.order=e.avoid and 3 or met and 2 or 1
        end
    end
    table.sort(rows,function(a,b)if a.order==b.order then return ordered(a,b) end return a.order<b.order end)
    return name and (name.."   /   "..done.." of "..total.." goals reached   /   grouped variants") or "Activate an Ebonhold Echo wishlist to compare stacks."
end
function F.farm(rows)
    local wanted={}
    for _,v in ipairs(wish()) do if not v.avoid then wanted[group(v.spellId)]=true end end
    local list=read("AffixLoot","Tomes")
    for _,src in ipairs(list or {}) do
        local k=group(src.echo)
        if F.family==k or (not F.family and (not F.wantedOnly or wanted[k])) then
            local where=read("AffixLoot","TomePlace",src) or src.zone or "Unmapped"
            local xy=src.zx and src.zy and ("   %.1f, %.1f"):format(src.zx*100,src.zy*100) or ""
            local r=entry(rows,spell(src.echo),src.odds or (src.places and src.places.odds) or "Odds unknown",
                where..xy.."   /   "..(src.boss or (src.vendor and "Vendor" or "Select for enemy reports")),nil,src.echo)
            r.src=src;r.wanted=wanted[k] or false
            if r.wanted then r.title="* "..r.title end
        end
    end
    table.sort(rows,ordered)
    return (F.family or F.wantedOnly) and "Wishlist filter   /   Show all to clear this filter" or "Class tomes   /   * on wishlist   /   select a source to inspect it"
end
function F.survival(rows)
    local s=read("State","GetRun")
    if not s then return "Waiting for run data. Use Refresh to request a snapshot." end
    local function remaining(label,key,max)
        local used,cap=tonumber(s[key]),tonumber(s[max or key.."Max"])
        local n=cap and cap>0 and used and math.max(0,cap-used)
        entry(rows,label,n and (n.."/"..cap.." left") or "Unknown","Used "..(used or "?"),n and cap>0 and n/cap or nil)
    end
    if options().revives~=false then
        remaining("Accepted revives","acceptedRezs")
        entry(rows,"Self revives",(s.selfRezs or "?").." / "..(s.selfRezsMax or "?"),"Server count and limit")
        remaining("Class revives","classRezs")
        entry(rows,"Fatal hits avoided",s.avoidedFatalAttacks or "?","Recorded this run")
    end
    if options().resources~=false then
        remaining("Rerolls","usedRerolls","totalRerolls")
        remaining("Freezes","usedFreezes","totalFreezes")
        entry(rows,"Banishes",s.remainingBanishes or "?","Remaining this run")
    end
    entry(rows, "Next paid revive",(s.costNextReset or "?").." Ash","Paid revives used   "..(s.nbResetAvoided or "?"))
    entry(rows,"Soul points",(s.soulPoints or "?").." / "..(s.soulPointsMax or "?"),"Shards   "..(s.soulShards or "?"))
    return "Run resources   /   remaining counts use server limits"
end
local learnedRanks
local function inspect(link,known)
    local a=read("Affixes","GetFromLink",link)
    if not a then return nil,known end
    if not read("Affixes","IsLearnedReceived") then return a,"pending" end
    local learned=read("Affixes","IsLearned",a.enchantId)
    if learned then
        if not learnedRanks then
            learnedRanks={}
            for _,v in ipairs(read("Affixes","GetLearned") or {}) do
                if v.familyId then learnedRanks[v.familyId]=math.max(learnedRanks[v.familyId] or 0,v.rank or 0) end
            end
        end
        if learnedRanks[a.familyId] and learnedRanks[a.familyId]<(a.rank or 1) then return a,"upgrade" end
    end
    return a,learned==nil and "pending" or not learned and "new" or known=="upgrade" and "upgrade" or "known"
end
function UI.protectAffix(link,known)
    if F.allowSale or options(true).guard==false or not EbonAPI or not EbonAPI.Affixes then return false end
    local _,state=inspect(link,known)
    return state and state~="known"
end
function F.anvil(rows)
    local review=options().reviewOnly
    for bag=0,4 do
        for slot=1,(call(GetContainerNumSlots,bag) or 0) do
            local link=call(GetContainerItemLink,bag,slot)
            if link then
                local name,_,q=call(GetItemInfo,link)
                local _,known=call(UI.bagAffix,link)
                local a,state=inspect(link,known)
                if (F.bag==bag and F.slot==slot) or (review and state and state~="known") or (not review and (a or q==5)) then
                    local status=({pending="Review",new="Unlearned",upgrade="Upgrade",known="Learned"})[state] or "Legendary check"
                    local r=entry(rows,name or "Item pending",status,("Bag %d   /   Slot %d   /   %s"):format(bag,slot,a and a.name or "Upgrade eligibility"))
                    r.bag,r.slot,r.link,r.affix=bag,slot,link,a
                    r.protected=state and state~="known"
                    if F.bag==bag and F.slot==slot then F.selected=r end
                end
            end
        end
    end
    if options(true).guard==false then return "Affix guard disabled in Astral settings" end
    return F.allowSale and "Affix sale guard paused until reload. Favorites and BoE still follow bag settings." or "Guard on   /   protects pending, new and higher affixes in Ledger bags"
end
function F.specs(rows)
    local data=F.preview
    if not data or data.specIndex~=F.spec then return "Select a specialization to request a read-only comparison." end
    local names,active={},{}
    local _,class=UnitClass("player")
    for tree=1,(call(GetNumTalentTabs) or 0) do
        local treeName=call(GetTalentTabInfo,tree)
        for i=1,(call(GetNumTalents,tree) or 0) do
            local name,_,row,col,rank=GetTalentInfo(tree,i)
            local id=call(EchoLedgerTalentID,class,treeName,row,col,call(GetTalentLink,tree,i))
            if id then names[id]=name;active[id]=rank or 0 end
        end
    end
    local sum,changed=0,0
    local function add(id,n)
        local old=active[id]
        local delta=old and n-old
        sum=sum+n
        if delta==0 and options().changesOnly then return end
        if delta and delta~=0 then changed=changed+1 end
        local r=entry(rows,names[id] or "Talent #"..id,(old or "?").."   >   "..n,
            delta and (delta==0 and "Unchanged" or ("%+d ranks"):format(delta)) or "No live talent match")
        r.sort=delta and delta~=0 and 1 or 2
    end
    for id,n in pairs(data.ranks) do add(id,n) end
    for id,n in pairs(active) do if n>0 and not data.ranks[id] then add(id,0) end end
    table.sort(rows,function(a,b)if a.sort==b.sort then return ordered(a,b) end return a.sort<b.sort end)
    return ("Spec %d   /   %d points   /   %d changes   /   current > preview"):format(F.spec,sum,changed)
end

function F.moved()
    local pos=read("Ebonhold","PlayerPosition")
    if read("Portals","Open")~=F.portalList or call(GetCurrentMapAreaID)~=F.area then return true end
    if not pos or not F.origin then return (pos or false)~=(F.origin or false) end
    if not pos.north or not pos.west or not F.origin.north or not F.origin.west then return false end
    return pos.serverMap~=F.origin.serverMap or math.abs(pos.north-F.origin.north)+math.abs(pos.west-F.origin.west)>12
end
-- Cache only the latest server list. Reuse its projected rows while moving.
local portalCache
local function nearer(a,b)
    if a.dist~=b.dist then return (a.dist or math.huge)<(b.dist or math.huge) end
    if a.localArea~=b.localArea then return a.localArea end
    return a.portal.id<b.portal.id
end
-- First page only needs eight ordered entries. Keep the rest for scrolling.
function F.order(rows,last)
    if rows.sorted then return end
    if last>8 or #rows<=8 then
        table.sort(rows,nearer);rows.sorted=true
    elseif not rows.firstPage then
        for i=2,#rows do
            local r=rows[i]
            if i<=8 or nearer(r,rows[8]) then
                local j=math.min(i,8)
                if i>8 then rows[i]=rows[8] end
                while j>1 and nearer(r,rows[j-1]) do
                    rows[j]=rows[j-1];j=j-1
                end
                rows[j]=r
            end
        end
        rows.firstPage=true
    end
end
local function project(list,map,area,zones)
    local cache={list=list,map=map,area=area,zones=zones,rows={},byId={},localOnly=F.localOnly}
    local labels={}
    for _,p in ipairs(list) do
        local z=zones[p.area]
        if z and p.map==map and (not F.localOnly or area==p.area) and z.left~=z.right and z.top~=z.bottom then
            local x=(z.left-p.y)/(z.left-z.right)
            local y=(z.top-p.x)/(z.top-z.bottom)
            local label=labels[p.area] or call(GetMapNameByID,p.area) or read("ClientData","ZoneName",p.area) or (area==p.area and call(GetMapInfo)) or "Area "..p.area
            labels[p.area]=label
            local coords=("%.1f, %.1f   /   "):format(x*100,y*100)
            local r=entry(cache.rows,label.."   #"..p.id,"Open",coords.."Select to track")
            r.portal=p;r.x=x;r.y=y;r.localArea=p.area==area;r.coords=coords
            cache.byId[p.id]=r
        end
    end
    return cache
end
function F.portals()
    local list,map=read("Portals","Open")
    local area=call(GetCurrentMapAreaID)
    F.portalList=list;F.area=area
    local zones=ProjectEbonhold and ProjectEbonhold.PortalData
    if type(list)~="table" or not zones then
        portalCache=nil;F.origin=nil
        return "No portal snapshot yet. Select Refresh in an eligible zone."
    end
    local cache=portalCache
    if not cache or cache.list~=list or cache.map~=map or cache.area~=area or cache.zones~=zones or cache.localOnly~=F.localOnly then
        cache=project(list,map,area,zones)
        portalCache=cache
    end
    if cache.target~=F.target then
        local old,new=cache.byId[cache.target],cache.byId[F.target]
        if old then old.detail=old.coords.."Select to track" end
        if new then new.detail=new.coords.."Tracking" end
        cache.target=F.target
    end
    local pos=read("Ebonhold","PlayerPosition")
    local rows=cache.rows
    local valid=pos and pos.serverMap==map and pos.north and pos.west
    if not cache.ready or not F.origin or not pos or pos.north~=F.origin.north or pos.west~=F.origin.west or pos.serverMap~=F.origin.serverMap then
        for i=1,#rows do
            local r=rows[i]
            local p=r.portal
            r.dist=valid and math.sqrt((p.x-pos.north)^2+(p.y-pos.west)^2) or nil
        end
        rows.firstPage=nil;rows.sorted=nil;cache.ready=true
        F.origin=pos and {north=pos.north,west=pos.west,serverMap=pos.serverMap}
    end
    return #rows.." open   /   "..(F.localOnly and "current map" or "all areas").."   /   "..(F.stamp and "updated "..F.stamp or "cached snapshot"),rows
end
function F.diagnostics(rows)
    local s=UI.perf or (EchoLedgerArchive and EchoLedgerArchive().perfSample)
    local _,_,latency=call(GetNetStats)
    entry(rows,"Client",("%.0f FPS"):format(call(GetFramerate) or 0),"Home latency   "..(latency or "?").." ms")
    entry(rows,"EbonAPI profiler",F.tracked.." labels","Open EbonAPI performance analysis to inspect registered functions")
    if s then
        entry(rows,"Frames over 50 ms",s.slow,("%.1fs   /   %d frames"):format(s.seconds,s.frames))
        entry(rows,"Worst frame",("%.1f ms"):format(s.worst),"Includes time outside the addon")
        entry(rows,"HUD tick",("%.2f ms peak"):format(s.longest),("Mean %.3f ms   /   %d slow frames after a long tick"):format(s.total/math.max(1,s.frames),s.overlap))
        if s.initialKB and s.finalKB then entry(rows,"Ledger memory",("%+.0f KiB"):format(s.finalKB-s.initialKB),"Change over this sample, including uncollected data") end
    end
    return UI.perf and "Recording for up to 90 seconds" or "Run a capture during play. Compare equivalent sessions."
end
local function receive(data,op)
    local req=F.request
    if not req or op~=req.op or type(data)~="table" or GetTime()>req.untilTime then return end
    if op==1300 then
        if data.specIndex~=F.spec or type(data.ranks)~="table" then return end
        F.preview=data;F.notice=nil
    elseif call(GetContainerItemLink,req.bag,req.slot)~=req.link or F.bag~=req.bag or F.slot~=req.slot then
        F.notice="Item changed. Quote discarded."
    elseif op==516 then
        F.notice=data.none and "No upgrade available" or ("%s   /   %d of %d   %s"):format(data.label,data.held,data.needed,call(GetItemInfo,data.tokenId) or "token #"..data.tokenId)
    elseif data.cost and data.cost>=0 then
        local c=data.cost
        F.notice=("%s quote   /   %dg %ds %dc"):format(op==511 and "Extraction" or "Engraving",math.floor(c/10000),math.floor(c/100)%100,c%100)
    else F.notice="No quote available" end
    F.request=nil;dirty(op==1300 and "specs" or "anvil")
end
local provider,subscriptions,handle
local function event(key)
    if key=="SERVER_PORTALS" then portalCache=nil;F.stamp=date and date("%H:%M:%S");dirty("portals")
    elseif key=="SERVER_RUN_DATA" then dirty("survival")
    elseif key=="AFFIXES_CHANGED" then learnedRanks=nil;UI.affixChanged();dirty("anvil")
    else dirty("wishlist");dirty("farm") end
end
function F.connect()
    local api=EbonAPI
    if not api then return end
    if provider~=api then
        provider=api;subscriptions={};handle=nil;learnedRanks=nil;F.tracked=0
    end
    if not handle and api.NewAddon then
        handle=call(api.NewAddon,api,"EchoLedger",3,0)
        if handle then
            for key,fn in pairs({HUD=UI.tick,Plates=UI.drawPlates,Auras=shared.timerUpdate,Inventory=UI.refreshBags,Meter=shared.refresh}) do
                if call(handle.TrackFunction,handle,key,fn) then F.tracked=F.tracked+1 end
            end
        end
    end
    if api.On then
        for _,k in ipairs({"SERVER_PORTALS","SERVER_PERKS","SERVER_BUILD_ACTIVE","SERVER_RUN_DATA","AFFIXES_CHANGED"}) do
            if not subscriptions[k] then
                local ok,v=pcall(api.On,api,k,event)
                subscriptions[k]=ok and v~=false
            end
        end
    end
    for _,op in ipairs({511,514,516,1300}) do
        if not subscriptions[op] then subscriptions[op]=read("Decoders","subscribe",op,receive) end
    end
end
function F.query(op,action,...)
    if F.request and GetTime()<F.request.untilTime then F.notice="Waiting for the previous reply";return end
    if op and not (subscriptions and subscriptions[op]) then F.notice="Decoder unavailable";return end
    local r=F.selected
    if op and op~=1300 and (not r or r.link~=call(GetContainerItemLink,r.bag,r.slot)) then
        F.notice="Select the current item first";return
    end
    if op then
        F.request={op=op,untilTime=GetTime()+8,bag=F.bag,slot=F.slot,link=r and r.link}
    end
    F.notice=op and "Waiting for server..." or nil
    local result=read("Actions",action,...)
    if type(result)~="table" or not result.sent then F.request=nil;F.notice="Request unavailable or declined" end
end
function F.price(op)
    local r=F.selected
    if not r then F.notice="Select an item";return end
    if op==514 then
        if not r.affix or not r.affix.spellId then F.notice="No affix on this item";return end
        F.query(op,"QueryApplyCost",r.affix.spellId)
    else
        local bag,slot=read("Affixes","ServerPosition",r.bag,r.slot)
        if not bag or not slot then F.notice="Slot mapping unavailable";return end
        if op==511 and not r.affix then F.notice="No affix on this item";return end
        F.query(op,op==511 and "QueryExtractionCost" or "QueryLegendaryUpgrade",bag,slot)
    end
end
F.read=read
end)
