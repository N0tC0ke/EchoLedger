local function startCombat()
-- Native combat, Echo state and the Rogue card advisor.
local driver=CreateFrame("Frame")
local ready,clock,nextRead,nextRogue=false,0,0,0

-- Subscribe before the first grants arrive. Offers never change the granted list.
local function watch()
    local state=EbonAPI and EbonAPI.State
    if state and state.WatchEchoes then pcall(state.WatchEchoes) end
end
watch()
local ownedIds,ownedNames,stackCount={},{},0
-- Compare values, since EbonAPI can edit either list in place. Never retain
-- the provider's tables or mutate a snapshot held by an active fight.
local snapshot
local function unchanged(perks,values)
    if type(perks)~="table" or #perks*2~=#values then return false end
    for i=1,#perks do
        local p=perks[i]
        if tonumber(p.spellId)~=values[i*2-1] or tonumber(p.stack)~=values[i*2] then return false end
    end
    return true
end
local function grants(state,packet)
    local owned,locked
    if packet then
        owned,locked={perks=packet.owned},{perks=packet.locked}
    else
        if not state or not state.GetOwned or not state.GetLocked then return end
        owned,locked=state.GetOwned(),state.GetLocked()
    end
    if not owned or not locked then return end
    if snapshot and clock<snapshot.expires and unchanged(owned.perks,snapshot.owned)
        and unchanged(locked.perks,snapshot.locked) then
        -- A missing server spell should not invalidate every other cached name.
        local resolved=false
        if snapshot.missing and GetSpellInfo then
            for _,id in ipairs(snapshot.missing) do
                if GetSpellInfo(id) then resolved=true;break end
            end
        end
        if not resolved then return snapshot.count end
    end
    -- Publish a complete snapshot atomically. Active fights retain their
    -- original ownership table even if the player picks another Echo.
    local seen,names,count,stacks={},{},0,0
    local nextSnapshot={owned={},locked={},expires=clock+60}
    local function collect(list,values)
        if type(list.perks)~="table" then return false end
        for _,perk in ipairs(list.perks) do
            local id,n=tonumber(perk.spellId),tonumber(perk.stack)
            if not id or not n or id<1 or id%1~=0 or n<0 or n%1~=0 then return false end
            values[#values+1]=id;values[#values+1]=n
            if n>0 then
                if not seen[id] then
                    count=count+1
                    local name=GetSpellInfo and GetSpellInfo(id)
                    if name then names[name]=id
                    else
                        local missing=nextSnapshot.missing or {}
                        missing[#missing+1]=id;nextSnapshot.missing=missing
                    end
                end
                local before=seen[id] or 0
                if n>before then stacks=stacks+n-before;seen[id]=n end
            end
        end
        return true
    end
    if not collect(owned,nextSnapshot.owned) or not collect(locked,nextSnapshot.locked) then return end
    nextSnapshot.count=count;snapshot=nextSnapshot
    ownedIds,ownedNames,stackCount=seen,names,stacks
    return count
end
-- Wrath combat events have eight leading arguments before the spell payload.
local grantProvider,nextSync
local function syncGrants()
    local api=EbonAPI
    if not api then return end
    if grantProvider~=api and type(api.On)=="function" then
        watch()
        local ok,result=pcall(api.On,api,"SERVER_PERKS",function(_,packet)
            if api==EbonAPI and type(packet)=="table" then
                local valid,count=pcall(grants,nil,packet)
                if not valid or not count then nextSync=nil end
            end
        end)
        if ok and result~=false then grantProvider=api end
    end
    if grantProvider==api and snapshot and nextSync and clock<nextSync then
        local missing=snapshot.missing
        if not missing or not GetSpellInfo then return end
        local resolved=false
        for i=1,#missing do
            if GetSpellInfo(missing[i]) then resolved=true;break end
        end
        if not resolved then return end
    end
    nextSync=clock+60
    pcall(grants,api.State)
end
-- Encode spell names so localized text cannot split archived fight records.
local fight,summons=nil,{}
-- Some temporary summons despawn without a death event. Only keep recent
-- combat sources. The current pet is also recognized by UnitGUID("pet").
local pruneAt=0
local function rememberSummon(guid,now)
    if now>=pruneAt then
        for id,last in pairs(summons) do
            if now-last>600 then summons[id]=nil end
        end
        pruneAt=now+60
    end
    summons[guid]=now
end
function EchoLedgerCurrentFight() return fight end
local lastHitTime,lastHitAmount,lastHitCrit
function EchoLedgerHUDHit() return lastHitTime,lastHitAmount,lastHitCrit end
-- Read-only HUD data. Never restart a fight or reset the meter from a preset.
-- Divide by measured combat time even for very short fights. At time zero
-- there is no rate sample yet, so division yields zero for every metric.
function EchoLedgerRateSeconds(seconds)
    return seconds>0 and seconds or math.huge
end
function EchoLedgerHUDValues()
    local stacks=stackCount
    local t=fight
    if not t then return 0,0,0,0,stacks end
    local seconds=EchoLedgerRateSeconds((t.stop or GetTime())-t.start)
    local echoes=0
    for _,e in pairs(t.echoes) do echoes=echoes+e[2] end
    return t.damage/seconds,t.roles[8]/seconds,t.roles[1]/seconds,echoes/seconds,stacks
end
local function encodeLabel(name)
    return (name:sub(1,96):gsub(".",function(c)return string.format("%02x",string.byte(c)) end))
end
local function archive()
    if type(EchoLedgerFights)~="table" then EchoLedgerFights={} end
    local log=EchoLedgerFights
    if not log.profile then log.profile=tostring(time()).."-"..math.random(100000,999999) end
    if type(log.sequence)~="number" then log.sequence=#log end
    return log
end
EchoLedgerArchive=archive
-- Never attach session combat data to the character SavedVariables table.
local session,sessionOwner
local function combatLog()
    local log=EchoLedgerFights or archive()
    if type(log.meter)=="table" and log.meter.saveCombat==true then return archive() end
    if sessionOwner~=log then
        sessionOwner=log
        session={sequence=0,meter={}}
    end
    return session
end
EchoLedgerCombatLog=combatLog

-- Older fights remain independently addressable. Only repeated source labels
-- and proc maps change representation. Preserve indices, sequence and totals.
local compactHistory,nextCompact
do
    local recent,limit=64,512
    local owner,lookup
    local function unpackRow(log,row)
        if not row:find("@",1,true) then return row end
        return (row:gsub("~([SPHT])@(%d+),",function(kind,n)
            return "~"..kind..assert(log.sourceLabels[tonumber(n)])..","
        end))
    end
    local function unpackProcs(data)
        if type(data)~="string" then return data end
        local t,pos={},1
        while pos<=#data do
            local first,last,len,count=data:find("(%d+),(%d+):",pos)
            assert(first==pos and last+tonumber(len)<=#data)
            pos=last+1
            t[data:sub(pos,pos+len-1)]=tonumber(count)
            pos=pos+len
        end
        return t
    end
    function EchoLedgerArchivedFight(index)
        local log=archive()
        local row=log[index]
        if type(row)~="string" then return end
        local seq=tonumber(row:match("^[^:]+:%d+:(%d+):"))
        return unpackRow(log,row),unpackProcs(log.procHistory and log.procHistory[seq])
    end
    local function compact(log,index)
        local row=log[index]
        if type(row)~="string" or #row>32768 or row:find("@",1,true) then return end
        local seq=tonumber(row:match("^[^:]+:%d+:(%d+):%u+:%d+:[%d.,]*:0,"))
        if not seq then return end
        local labels=log.sourceLabels or {}
        log.sourceLabels=labels
        if owner~=labels then
            owner,lookup=labels,{}
            for i,label in ipairs(labels) do lookup[label]=i end
        end
        local function token(kind,label)
            local id=lookup[label]
            if not id then
                if #labels>=limit or #label<8 or #label>256 then return end
                id=#labels+1;labels[id]=label;lookup[label]=id
            end
            return "~"..kind.."@"..id..","
        end
        local packed=row:gsub("~([SPHT])([%w_.%-]+),",token)
        local history=log.procHistory
        local counts=history and history[seq]
        local encoded
        if type(counts)=="table" then
            local parts={}
            for name,count in pairs(counts) do
                if type(name)~="string" or type(count)~="number" or count<0 or count%1~=0 then return end
                parts[#parts+1]=#name..","..count..":"..name
            end
            encoded=table.concat(parts)
            local copy=unpackProcs(encoded)
            for name,count in pairs(counts) do if copy[name]~=count then return end end
        end
        -- Verify a lossless round trip before committing either change.
        if unpackRow(log,packed)~=row then return end
        log[index]=packed
        if encoded then history[seq]=encoded end
    end
    nextCompact=0
    compactHistory=function()
        local log=EchoLedgerFights
        if type(log)~="table" or #log<=recent or (fight and not fight.stop) then return end
        local index=(tonumber(log.compactedThrough) or 0)+1
        if index>#log-recent or (InCombatLockdown and InCombatLockdown()) then return end
        for i=index,math.min(index+3,#log-recent) do
            local ok=pcall(compact,log,i)
            if not ok then log.compactionErrors=(log.compactionErrors or 0)+1 end
            log.compactedThrough=i
        end
    end
end
-- Keep observed cast/buff events separate from inferred cooldown triggers.
local flowID=200237
local pending,lastFlow={},nil
local function tally(t,key)
    t[key]=(t[key] or 0)+1
end
-- Store deltas, never combat events. Double the time step after 60 columns.
local function graphPoint(metric,value)
    if value<=0 then return end
    local g=fight.report.graph
    local t=GetTime()-fight.start
    while t>60*g.step do
        for k=1,4 do
            local series=g[k]
            for i=1,30 do series[i]=(series[2*i-1] or 0)+(series[2*i] or 0) end
            for i=31,60 do series[i]=nil end
        end
        g.step=g.step*2
    end
    local i=math.max(1,math.ceil(t/g.step))
    g[metric][i]=(g[metric][i] or 0)+value
end
local function procEvent(key,id)
    if id then
        fight.procIds=fight.procIds or {}
        fight.procIds[key]=id
    end
    local log=combatLog()
    log.procTotals=log.procTotals or {}
    tally(log.procTotals,key)
    tally(fight.procs,key)
    fight.procCount=fight.procCount+1;graphPoint(4,1)
    if EchoLedgerHudProc then EchoLedgerHudProc(key,fight.procs[key]) end
end
local function echoRow(id)
    local row=fight.echoes[id]
    if not row then row={id,0,0,0,0,0};fight.echoes[id]=row end
    return row
end
-- CLEU supplies no causal spell ID. Keep a short, bounded history and
-- accept a candidate only if the matching target has one distinct skill.
local function candidate(target,name,pet,id)
    if not target or not name or not next(ownedIds) then return end
    local recent=fight.recentSkills or {}
    fight.recentSkills=recent
    local i=(recent.cursor or 0)%24+1
    recent.cursor=i
    local entry=recent[i] or {}
    recent[i]=entry
    entry.spellId=id
    entry.at=GetTime();entry.target=target;entry.name=pet and ("Pet / "..name) or name
end
local function origin(target,now)
    local recent=fight.recentSkills
    if not recent or not target then return end
    local name,id
    for i=1,#recent do
        local v=recent[i]
        if now-v.at<=.18 and v.target==target then
            if name and name~=v.name then return end
            name,id=v.name,v.spellId
        end
    end
    return name,id
end
local function linkSkill(row,name,signal,damage,id)
    if not name then return end
    local links=row.links or {}
    row.links=links
    local v=links[name]
    if not v then
        if (row.linkCount or 0)>=64 then return end
        row.linkCount=(row.linkCount or 0)+1
        v={damage=0};links[name]=v
    end
    v.spellId=id or v.spellId
    if signal then v[signal]=(v[signal] or 0)+1 end
    v.damage=v.damage+(damage or 0)
end
local function echoOrigin(row,target,signal,damage)
    if not target then return end
    local now=GetTime()
    local state=row.targets and row.targets[target]
    if signal=="remove" then
        if state then row.targets[target]=nil;row.targetCount=row.targetCount-1 end
        return
    end
    local name,id
    if signal=="tick" then
        -- Never link a tick to an unrelated new hit just before it.
        if state and state.auraAt and now-state.auraAt<=30 then name,id=state.aura,state.auraId end
        linkSkill(row,name,nil,damage,id)
        return
    end
    if signal~="casts" and state and state.castAt and now-state.castAt<=.35 then
        name,id=state.cast,state.castId
    elseif signal=="direct" and state and state.auraAt and now-state.auraAt<=.18 then
        name,id=state.aura,state.auraId
    else name,id=origin(target,now) end
    if signal=="casts" or signal=="auras" then
        if not state then
            if (row.targetCount or 0)>=32 then row.targets=nil;row.targetCount=0 end
            row.targets=row.targets or {};state={};row.targets[target]=state
            row.targetCount=(row.targetCount or 0)+1
        end
        if signal=="casts" then state.cast=name;state.castId=id;state.castAt=now
        else state.aura=name;state.auraId=id;state.auraAt=now end
    end
    linkSkill(row,name,signal,damage,id)
end
local function echoEvent(kind,source,target,player,id,name)
    if source~=player or not fight or fight.stop then return end
    local echo=ownedIds[id] and id or ownedNames[name]
    if not echo then
        if kind=="SPELL_CAST_SUCCESS" then candidate(target,name,nil,id) end
        return
    end
    if kind=="SPELL_AURA_REMOVED" then
        if fight.echoes[echo] then echoOrigin(fight.echoes[echo],target,"remove") end
        return
    end
    local suffix
    if kind=="SPELL_CAST_SUCCESS" then suffix=" cast"
    elseif kind=="SPELL_AURA_APPLIED" or kind=="SPELL_AURA_REFRESH" then suffix=" aura"
    else return end
    local row=echoRow(echo)
    local k=suffix==" cast" and 4 or 5
    row[k]=row[k]+1
    echoOrigin(row,target,k==4 and "casts" or "auras")
    procEvent((name or tostring(echo))..suffix,echo)
end
local function queueSpell(unit,name)
    if unit~="player" or not ownedIds[flowID] or not name or not GetSpellCooldown then return end
    pending[#pending+1]={name=name,at=GetTime()}
end
local function checkCooldowns(now,final)
    -- Cooldowns can be stale on UNIT_SPELLCAST_SUCCEEDED. Allow the client
    -- to update, then require a fresh start and a duration beyond the GCD.
    local i=1
    while i<=#pending do
        local c=pending[i]
        local age=now-c.at
        if not final and (age<.15 or c.retry and now<c.retry and age<.45) then break end
        local ok,start,duration,enabled=pcall(GetSpellCooldown,c.name)
        if ok and start and duration and enabled~=0 and duration>1.5 and
            start>=c.at-.5 and start<=c.at+.5 then
            if (not lastFlow or c.at-lastFlow>=1) then
                lastFlow=c.at
                if fight and not fight.stop and c.at>=fight.start-.5 then
                    procEvent("Temporal Flow ~",flowID)
                    local row=echoRow(flowID);row[7]=(row[7] or 0)+1
                    linkSkill(row,c.name,"flow")
                end
            end
        elseif not final and age<.45 then
            -- Cap stale GCD polling independently of the player's frame rate.
            c.retry=now+.05
            break
        end
        table.remove(pending,i)
    end
end
function EchoLedgerProcRows()
    local rows={}
    local counts=fight and fight.procs or {}
    local totals=combatLog().procTotals or {}
    local function add(k,n)
        rows[#rows+1]={name=k,count=n,total=totals[k] or 0}
    end
    for k,n in pairs(counts)do add(k,n)end
    if ownedIds[flowID] and not counts["Temporal Flow ~"] then add("Temporal Flow ~",0)end
    table.sort(rows,function(a,b)
        if a.name==b.name then return false end
        if a.name=="Temporal Flow ~" then return true end
        if b.name=="Temporal Flow ~" then return false end
        if a.count~=b.count then return a.count>b.count end
        return a.name<b.name
    end)
    return rows
end
SLASH_ECHOLEDGERPROCS1="/echoprocs"
SlashCmdList.ECHOLEDGERPROCS=function(arg)
    local totals=combatLog().procTotals or {}
    local counts=fight and fight.procs or {}
    DEFAULT_CHAT_FRAME:AddMessage("Echo events • fight / character total • ~ estimated")
    local keys={}
    for k in pairs(totals)do keys[#keys+1]=k end
    if ownedIds[flowID] and not totals["Temporal Flow ~"] then keys[#keys+1]="Temporal Flow ~" end
    table.sort(keys)
    for _,k in ipairs(keys)do
        DEFAULT_CHAT_FRAME:AddMessage(k.."   "..(counts[k] or 0).." / "..(totals[k] or 0))
    end
    if #keys==0 then DEFAULT_CHAT_FRAME:AddMessage("No tracked events yet.") end
end
-- Reports are separate from the durable raw combat log. Keep the hot path
-- constant-time and retain just the five leading skills per finished stage.
local function stageSnapshot(f,r,s,now)
    s.seconds=math.max(0,now-r.since)
    s.damage=f.damage-r.damage;s.heal=f.roles[8]-r.heal;s.taken=f.roles[1]-r.taken
    s.procs=f.procCount-r.procs;s.hits=f.hits-r.hits;s.crits=f.crits-r.crits
    s.tank=(f.roles[11]-r.tank)/1000
end
local function sealStage(f,r,now)
    local s=r.active
    if not s then return end
    stageSnapshot(f,r,s,now)
    s.top={}
    for name,value in pairs(r.sources) do
        if value>0 then
            local j=#s.top+1
            while j>1 and s.top[j-1].value<value do j=j-1 end
            if j<=5 then
                table.insert(s.top,j,{name=name,value=value})
                s.top[6]=nil
            end
        end
    end
    r.active=nil
end
local function newStage(f,r,now)
    sealStage(f,r,now)
    r.since=#r.list==0 and f.start or now
    r.damage=f.damage;r.heal=f.roles[8];r.taken=f.roles[1]
    r.procs=f.procCount;r.hits=f.hits;r.crits=f.crits;r.tank=f.roles[11]
    r.seen={};r.sources={};r.remaining=0;r.boss=nil;r.ended=nil
    r.active={enemies=0,kills=0}
    r.list[#r.list+1]=r.active
end
local function contact(guid,name)
    if not guid or not fight or fight.stop then return end
    local r=fight.report
    local now=GetTime()
    local known=r.seen[guid]
    if known==2 or r.dead[guid] then return end
    local boss=guid==r.boss
    if not boss and (not known or now>=(r.check or 0)) then
        r.check=now+.5
        boss=(EchoLedgerIsBoss and EchoLedgerIsBoss(name)) or
            (UnitClassification and UnitGUID("target")==guid and UnitClassification("target")=="worldboss")
            or (UnitGUID("boss1")==guid)
    end
    local s=r.active
    -- A target swap by itself is not a pull. Keep adds together with a
    -- living boss, and wait for a new GUID after a clear or a quiet gap.
    if s.enemies>0 and #r.list<32 and
        ((boss and not r.boss) or (not known and (r.ended or (not r.boss and now-r.last>=4)))) then
        newStage(fight,r,now);s=r.active;known=nil
    end
    r.last=now
    if not known and s.enemies<256 then
        r.seen[guid]=1;r.remaining=r.remaining+1;s.enemies=s.enemies+1
        s.name=s.name or name
    end
    if boss and not r.boss then
        r.boss=guid;s.boss=true;s.name=name or "Boss"
    end
end
local function death(guid)
    local r=fight and not fight.stop and fight.report
    if not r or r.seen[guid]~=1 then return end
    r.seen[guid]=2;r.remaining=r.remaining-1
    if r.deaths<256 then r.dead[guid]=true;r.deaths=r.deaths+1 end
    local s=r.active;s.kills=s.kills+1
    if r.boss==guid then s.defeated=true end
    if r.remaining==0 or s.defeated then r.ended=true end
end
function EchoLedgerLiveReport()
    if not fight or fight.stop then return end
    local r=fight.report
    stageSnapshot(fight,r,r.active,GetTime())
    return r
end
-- Resolve the roster on changes, never by scanning units per combat event.
local partyOwners,partySummons,partyCount={},{},0
local function partyRoster()
    partyOwners={}
    if GetNumRaidMembers and GetNumRaidMembers()>0 then partySummons={};partyCount=0;return end
    for i=1,math.min(4,GetNumPartyMembers and GetNumPartyMembers() or 0) do
        local guid=UnitGUID("party"..i)
        if guid and guid~=UnitGUID("player") then
            partyOwners[guid]=guid
            local pet=UnitGUID("partypet"..i)
            if pet and pet~=guid then partyOwners[pet]=guid end
        end
    end
    if partyCount==0 then return end
    local now=GetTime()
    for guid,entry in pairs(partySummons) do
        if not partyOwners[entry.owner] or entry.expires<now then
            partySummons[guid]=nil;partyCount=partyCount-1
        end
    end
end
function EchoLedgerPartyDPS(unit)
    if not fight or not fight.party then return end
    local guid=UnitGUID(unit)
    if not guid then return end
    local damage=unit=="player" and fight.damage or fight.party[guid]
    if not damage then return end
    local duration=(fight.stop or GetTime())-fight.start
    return damage/EchoLedgerRateSeconds(duration),damage,fight.stop~=nil
end
local function beginFight()
    fight={start=GetTime(),damage=0,hits=0,crits=0,procCount=0,healCount=0,takenCount=0,echoes={},skills={},owned=ownedIds}
    -- Taken, blocked, resisted, absorbed, dodged, parried, missed, effective
    -- healing, overheal, received, tank time, sample time, status+1, %, raw, tanking.
    fight.roles={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}
    fight.support={};fight.procs={}
    fight.report={list={},dead={},deaths=0,graph={step=1,{},{},{},{}}}
    if GetNumPartyMembers and GetNumPartyMembers()>0 then partyRoster() end
    fight.party={}
    for _,owner in pairs(partyOwners) do fight.party[owner]=0 end
    newStage(fight,fight.report,fight.start)
end
local function threat()
    if not fight or fight.stop then return end
    local now=GetTime()
    local r=fight.roles
    if fight.sample and r[13]>0 then
        local ms=math.floor(math.min(.5,now-fight.sample)*1000+.5)
        r[12]=r[12]+ms
        if r[16]==1 then r[11]=r[11]+ms end
    end
    fight.sample=now
    r[13],r[14],r[15],r[16]=0,0,0,0
    if not UnitDetailedThreatSituation then return end
    local ok,tank,status,pct,_,raw=pcall(UnitDetailedThreatSituation,"player","target")
    if ok and type(status)=="number" and type(pct)=="number" then
        r[13]=status+1;r[14]=math.max(0,math.floor(pct*10+.5))
        r[15]=math.max(0,math.floor(raw or 0));r[16]=tank and 1 or 0
    end
end
local function support(kind,name,value,extra,id)
    if kind=="H" then fight.healCount=fight.healCount+1 else fight.takenCount=fight.takenCount+1 end
    local k=kind..name
    local row=fight.support[k] or {kind..encodeLabel(name),0,0,0}
    row[2]=row[2]+value;row[3]=row[3]+1;row[4]=row[4]+(extra or 0)
    row.spellId=id or row.spellId
    fight.support[k]=row
end
local function summary()
    local duration=math.floor(((fight.stop or GetTime())-fight.start)*1000+.5)
    local rows={table.concat({fight.stop and 0 or 1,duration,fight.damage,fight.hits,fight.crits},",")}
    for _,entry in pairs(fight.echoes) do rows[#rows+1]=table.concat(entry,",") end
    for _,entry in pairs(fight.skills) do rows[#rows+1]=table.concat(entry,",") end
    rows[#rows+1]="R"..table.concat(fight.roles,",")
    for _,entry in pairs(fight.support) do rows[#rows+1]=table.concat(entry,",") end
    return table.concat(rows,"~")
end
local function finishFight()
    if not fight or fight.stop then return end
    threat()
    checkCooldowns(GetTime(),true)
    fight.stop=GetTime()
    local log=combatLog()
    log.sequence=math.max(log.sequence,#log)+1
    if log==EchoLedgerFights then
        log.procHistory=log.procHistory or {}
        log.procHistory[log.sequence]=fight.procs
        local _,class=UnitClass("player")
        local ids={}
        for id,n in pairs(fight.owned) do ids[#ids+1]=id.."."..n end
        log[#log+1]=table.concat({log.profile,time(),log.sequence,class,UnitLevel("player"),table.concat(ids,","),summary()},":")
    end
    local r=fight.report
    sealStage(fight,r,fight.stop)
    if fight.hits>0 or fight.healCount>0 or fight.takenCount>0 then
        log.reports=log.reports or {}
        table.insert(log.reports,1,{list=r.list,graph=r.graph,sequence=log.sequence,stamp=time()})
        log.reports[31]=nil
    end
    fight.report=nil;fight.recentSkills=nil
    for _,row in pairs(fight.echoes) do row.targets=nil end
    if EchoLedgerRecordMeter then EchoLedgerRecordMeter(fight) end
end
-- Triggered spells from Ebonhold's Spell.dbc. Count confirmed hits or
-- resource gains, never the talent aura or an inferred dodge conversion.
local counterHits={[104872]="Counter-strike",[51675]="Unfair Advantage",
    [51677]="Unfair Advantage",[104875]="Echo of Steel"}
local potency={[35542]=true,[35545]=true,[35546]=true,[35547]=true,[35548]=true}
-- Filter before querying player/pet GUIDs in busy zones.
local damageEvents={SWING_DAMAGE=true,SPELL_DAMAGE=true,SPELL_PERIODIC_DAMAGE=true,
    RANGE_DAMAGE=true,DAMAGE_SHIELD=true,DAMAGE_SPLIT=true}
local missEvents={SWING_MISSED=true,SPELL_MISSED=true,RANGE_MISSED=true,SPELL_PERIODIC_MISSED=true}
local echoEvents={SPELL_CAST_SUCCESS=true,SPELL_AURA_APPLIED=true,SPELL_AURA_REFRESH=true,SPELL_AURA_REMOVED=true}
-- Named fields leave the compact numeric fight archive format intact.
local function addSchool(row,damage,mask)
    if damage<=0 or type(mask)~="number" or mask<1 or mask>127 or mask%1~=0 then return end
    local totals=row.schools or {}
    totals[mask]=(totals[mask] or 0)+damage
    row.schools=totals
end
local function combat(_,kind,source,sourceName,_,target,targetName,_,id,name,school,amount,over,six,swingCrit,block,absorb,crit)
    if kind=="UNIT_DIED" or kind=="UNIT_DESTROYED" then
        if target then
            death(target)
            summons[target]=nil
            if partySummons[target] then partySummons[target]=nil;partyCount=partyCount-1 end
            if EchoLedgerTargetDied then EchoLedgerTargetDied(target,targetName) end
        end
        return
    end
    if echoEvents[kind] then
        if fight and not fight.stop and source then echoEvent(kind,source,target,UnitGUID("player"),id,name) end
        return
    end
    if kind=="SPELL_ENERGIZE" then
        if potency[id] and fight and not fight.stop and source and source==target and source==UnitGUID("player") then
            procEvent("Combat Potency",id)
        end
        return
    end
    local hit,missed=damageEvents[kind],missEvents[kind]
    local heal=kind=="SPELL_HEAL" or kind=="SPELL_PERIODIC_HEAL"
    if not (hit or missed or heal or kind=="ENVIRONMENTAL_DAMAGE" or kind=="SPELL_SUMMON") then return end
    local player=UnitGUID("player")
    if not player or ((missed or kind=="ENVIRONMENTAL_DAMAGE") and target~=player) then return end
    local companion=source~=player
    local summoned=source and summons[source]
    if summoned and GetTime()-summoned>600 then summons[source]=nil;summoned=nil end
    local mine=source and (not companion or summoned or source==UnitGUID("pet"))
    local swing=kind=="SWING_DAMAGE"
    if kind=="SPELL_SUMMON" and target then
        if mine then
            if partySummons[target] then partySummons[target]=nil;partyCount=partyCount-1 end
        elseif partyOwners[source] then summons[target]=nil end
    end
    if not mine and source and (hit or kind=="SPELL_SUMMON") then
        local summon=partySummons[source]
        local owner=partyOwners[source] or summon and summon.expires>=GetTime() and summon.owner
        if owner and target and target~=source and target~=player and not partyOwners[target] then
            if kind=="SPELL_SUMMON" then
                if partyCount>=64 then partyRoster() end
                if partyCount<64 and not partySummons[target] then
                    partySummons[target]={owner=owner,expires=GetTime()+600};partyCount=partyCount+1
                end
            elseif fight and not fight.stop and not partySummons[target] then
                local raw,excess=amount,over
                if swing then raw,excess=id,name end
                local n=math.max(0,(raw or 0)-math.max(0,excess or 0))
                fight.party[owner]=(fight.party[owner] or 0)+n
            end
        end
    end
    if heal then
        if not mine and target~=player then return end
        local waste=math.max(0,over or 0)
        local real=math.max(0,(amount or 0)-waste)
        if EchoLedgerHealNotice then
            local critical=swingCrit==true or (swingCrit==nil and six==true)
            pcall(EchoLedgerHealNotice,target,targetName,target==player,real,waste,critical,name)
        end
        -- Healers can reload in combat and miss PLAYER_REGEN_DISABLED.
        -- Open on a real in-combat heal, never on a town buff or overheal.
        if not fight or fight.stop then
            if real<=0 or not UnitAffectingCombat("player") then return end
            beginFight()
        end
        if mine and not fight.report.boss and real>0 and UnitName and UnitCanAttack
            and UnitCanAttack("player","target") and UnitAffectingCombat("target") then
            local enemy=UnitName("target")
            if (EchoLedgerIsBoss and EchoLedgerIsBoss(enemy)) or (UnitClassification and UnitClassification("target")=="worldboss") then
                contact(UnitGUID("target"),enemy)
            end
        end
        local r=fight.roles
        if mine then
            r[8]=r[8]+real;r[9]=r[9]+waste
            graphPoint(2,real);support("H",name or "Heal",real,waste,id)
            if real>0 and not ownedIds[id] and not ownedNames[name] then candidate(target,name,companion,id) end
        end
        if target==player then r[10]=r[10]+real end
        return
    end
    if target==player then
        if not hit and not missed and kind~="ENVIRONMENTAL_DAMAGE" then return end
        if not fight or fight.stop then
            if not UnitAffectingCombat("player") then return end
            beginFight()
        end
        if not mine and kind~="ENVIRONMENTAL_DAMAGE" then contact(source,sourceName) end
        local r=fight.roles
        if missed then
            local why=kind=="SWING_MISSED" and id or amount
            local n=tonumber(kind=="SWING_MISSED" and name or over) or 0
            if why=="DODGE" then r[5]=r[5]+1
            elseif why=="PARRY" then r[6]=r[6]+1
            elseif why=="MISS" then r[7]=r[7]+1
            elseif why=="ABSORB" then r[4]=r[4]+n
            elseif why=="BLOCK" then r[2]=r[2]+n
            elseif why=="RESIST" then r[3]=r[3]+n end
            return
        end
        local resist=swingCrit
        if swing then
            amount,over,resist,block,absorb,name=id,name,amount,over,six,"Melee"
        elseif kind=="ENVIRONMENTAL_DAMAGE" then
            amount,over,resist,block,absorb,name=name,school,over,six,swingCrit,id
        end
        local taken=math.max(0,(amount or 0)-math.max(0,over or 0))
        r[1]=r[1]+taken;r[2]=r[2]+(block or 0)
        r[3]=r[3]+math.max(0,resist or 0);r[4]=r[4]+(absorb or 0)
        graphPoint(3,taken);support("T",name or "Incoming",taken,nil,not swing and kind~="ENVIRONMENTAL_DAMAGE" and id or nil)
        return
    end
    if not mine then return end
    if summoned then rememberSummon(source,GetTime()) end
    if kind=="SPELL_SUMMON" and target then rememberSummon(target,GetTime());return end
    if not hit then return end
    if target==source or target==player then return end
    local echo=not companion and not swing and (ownedIds[id] and id or ownedNames[name])
    if not fight or fight.stop then beginFight() end
    contact(target,targetName)
    if kind=="SPELL_DAMAGE" and not companion and not echo and counterHits[id] then
        procEvent(counterHits[id],id)
    end
    -- Spell damage has a separate impact school after overkill. Swing
    -- events already carry the impact mask in the third payload field.
    local mask=school
    if swing then
        amount,over,crit=id,name,swingCrit
        if not mask or mask==0 then mask=1 end
    elseif type(six)=="number" and six>0 and six<=127 then mask=six end
    local damage=math.max(0,(amount or 0)-math.max(0,over or 0))
    if damage>0 then lastHitTime,lastHitAmount,lastHitCrit=GetTime(),damage,crit end
    local sources=fight.report.sources
    local skill=swing and "Auto attack" or name or "Unknown"
    sources[skill]=(sources[skill] or 0)+damage
    fight.damage=fight.damage+damage;graphPoint(1,damage)
    fight.hits=fight.hits+1
    if crit then fight.crits=fight.crits+1 end
    if not echo then
        local label=swing and "Auto attack" or name or ("Spell "..tostring(id))
        local key=(companion and "P" or "S")..label
        local entry=fight.skills[key]
        if not entry then
            local icon=swing and "inv_sword_04" or (GetSpellInfo and select(3,GetSpellInfo(id)))
            local keyIcon=type(icon)=="string" and icon:match("([%w_%-]+)$") or ""
            entry={(companion and "P" or "S")..encodeLabel(label).."."..keyIcon:lower(),0,0,0,0}
            fight.skills[key]=entry
        end
        if not swing then entry.spellId=id end
        if damage>0 then candidate(target,label,companion,entry.spellId) end
        addSchool(entry,damage,mask)
        entry[2]=entry[2]+damage
        entry[3]=entry[3]+1
        if crit then entry[4]=entry[4]+1 end
        if kind=="SPELL_PERIODIC_DAMAGE" then entry[5]=entry[5]+1 end
    end
    if echo then
        local row=echoRow(echo)
        echoOrigin(row,target,kind=="SPELL_PERIODIC_DAMAGE" and "tick" or "direct",damage)
        addSchool(row,damage,mask)
        row[2]=row[2]+damage
        row[3]=row[3]+1
        if kind=="SPELL_PERIODIC_DAMAGE" then row[6]=row[6]+1
        else procEvent((name or tostring(echo)).." hit",echo) end
    end
end
-- Use the same active-spec read as ProjectEbonhold's talent window.
-- A missing read must not turn into zero points.
local function freeTalents(group)
    if type(GetUnspentTalentPoints)~="function" then return nil end
    local ok,n=pcall(GetUnspentTalentPoints,false,false,group)
    if ok and type(n)=="number" and n>=0 and n%1==0 then return n end
end
local function classState()
    local ct=ProjectEbonhold and ProjectEbonhold.ClassTree
    if not ct or not ct.loaded or type(ct.owned)~="table" then return end
    local id=ct.OwnClassId()
    if not id then return end
    return ct.Level(id),ct.owned
end
local function status()
    local state=EbonAPI and EbonAPI.State
    local load=state and state.GetLoadout and state.GetLoadout()
    local ash=state and state.GetAsh and state.GetAsh()
    local pools=state and state.GetPools and state.GetPools()
    local valid,level=pcall(classState)
    local talents,_,_,group=pcall(EchoLedgerReadTalents)
    local points=freeTalents(talents and group or (GetActiveTalentGroup and GetActiveTalentGroup() or 1))
    local function value(v)
        return type(v)=="number" and v>=0 and string.format("%.0f",v) or "-"
    end
    local function amount(k)
        return value(pools and pools[k] and pools[k].spendable)
    end
    DEFAULT_CHAT_FRAME:AddMessage("Available • Talents "..value(points).." • Ash "..value(ash and ash.spendable)
        .." • Shards "..amount("shard").." • Essence "..amount("essence").." • Artisan "..amount("artisan")
        .." • Class level "..value(valid and level))
    local ok,count=pcall(grants,state)
    local passive=load and load.id~=nil and type(load.nodes)=="table"
    DEFAULT_CHAT_FRAME:AddMessage("Echo Ledger • "..(passive and "server passives ready" or "passives unconfirmed")
        .." • "..(talents and "talents ready" or "talents unconfirmed")
        .." • "..(ok and count and count.." Echo entries" or "waiting for Echoes"))
end
SLASH_ECHOLEDGERLIVE1="/echolive"
SlashCmdList.ECHOLEDGERLIVE=function()
    local ok,err=pcall(status)
    if not ok then DEFAULT_CHAT_FRAME:AddMessage("Echo Ledger • "..tostring(err)) end
end

for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","PLAYER_TALENT_UPDATE",
    "PLAYER_LEVEL_UP","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UNIT_SPELLCAST_SUCCEEDED",
    "PARTY_MEMBERS_CHANGED","RAID_ROSTER_UPDATE","UNIT_PET","COMBAT_LOG_EVENT_UNFILTERED"}) do driver:RegisterEvent(event) end
pcall(driver.RegisterEvent,driver,"ACTIVE_TALENT_GROUP_CHANGED")
-- One reusable accumulator. Do not retain combat payloads or individual samples.
local cost={count=0,total=0,max=0}
EchoLedgerEventCost=cost
function EchoLedgerTimedHandler(fn,label)
    return function(frame,event,...)
        if not debugprofilestop then return fn(frame,event,...) end
        local start=debugprofilestop()
        fn(frame,event,...)
        local ms=debugprofilestop()-start
        if ms<0 then return end
        cost.total=cost.total+ms;cost.count=cost.count+1
        if ms>cost.max then cost.max=ms;cost.name=label or event end
    end
end
driver:SetScript("OnEvent",EchoLedgerTimedHandler(function(_,event,...)
    if event=="PLAYER_ENTERING_WORLD" then
        partyRoster();watch();ready=true;nextRead=clock;nextSync=nil
    elseif event=="PLAYER_LEAVING_WORLD" then
        finishFight()
        partySummons={};partyCount=0;partyOwners={}
        ready=false;fight=nil;summons={};pending={};lastFlow=nil;pruneAt=0
        snapshot=nil;ownedIds,ownedNames,stackCount={},{},0
        lastHitTime,lastHitAmount,lastHitCrit=nil,nil,nil
    elseif not ready then return
    elseif event=="PARTY_MEMBERS_CHANGED" or event=="RAID_ROSTER_UPDATE" or event=="UNIT_PET" then
        partyRoster()
    elseif event=="UNIT_SPELLCAST_SUCCEEDED" then queueSpell(...)
    elseif event=="COMBAT_LOG_EVENT_UNFILTERED" then combat(...)
    elseif event=="PLAYER_REGEN_DISABLED" then
        if not fight or fight.stop then beginFight() end
    elseif event=="PLAYER_REGEN_ENABLED" then
        finishFight();nextRead=clock
    else nextRead=math.min(nextRead,clock+.18) end
end))
local function liveTick(_,dt)
    if not ready then return end
    if #pending>0 then checkCooldowns(GetTime()) end
    if clock>=nextRead then
        nextRead=clock+1
        if fight and not fight.stop and not UnitAffectingCombat("player") and GetTime()-fight.start>1 then finishFight() end
        syncGrants()
    end
    if clock>=nextRogue then
        local rogue=select(2,UnitClass("player"))=="ROGUE"
        nextRogue=clock+(rogue and .12 or 1)
        if rogue then EchoLedgerRipcurrentUpdate() end
    end
    if fight and not fight.stop and (not fight.sample or GetTime()-fight.sample>=.1) then threat() end
end
local measuredTick=EchoLedgerTimedHandler(liveTick,"Combat update")
driver:SetScript("OnUpdate",function(frame,dt)
    if not ready then return end
    clock=clock+dt
    if clock>=nextCompact then
        nextCompact=clock+.12
        compactHistory()
    end
    if #pending==0 and clock<nextRead and clock<nextRogue and
        (not fight or fight.stop or fight.sample and GetTime()-fight.sample<.1) then return end
    measuredTick(frame,dt)
end)

-- Ripcurrent. Score the visible cards without handling clicks or modifying the game's pool.
do
local route={
{201,2,"Improved Sinister Strike","Combat"},{221,5,"Ambidextrous Strike","Combat"},
{187,3,"Deflection","Combat"},{301,1,"Counter-strike","Combat"},
{204,2,"Endurance","Combat"},{181,2,"Blade Rhythm","Combat"},
{186,3,"Lightning Reflexes","Combat"},{206,2,"Reinforced","Combat"},
{223,1,"Blade Flurry","Combat"},{241,3,"Danger Sense","Subtlety"},
{2244,5,"Relentless Strikes","Subtlety"},{1700,1,"Soldier of Shadow","Subtlety"},
{262,1,"Within the Shadow","Subtlety"},{303,1,"Ghostly Strike","Subtlety"},
{3916,5,"Improved Blade Flurry","Combat"},{1706,2,"Blade Twisting","Combat"},
{1703,2,"Weapon Expertise","Combat"},{1707,2,"Nerves of Steel","Combat"},
{205,1,"Adrenaline Rush","Combat"},{1705,2,"Vitality","Combat"},
{1825,5,"Combat Potency","Combat"},{2073,2,"Unfair Advantage","Combat"},
{2074,2,"Savage Combat","Combat"},{1709,1,"Surprise Attacks","Combat"},
{247,2,"Elusiveness","Subtlety"},{1123,2,"Serrated Blades","Subtlety"},
{246,3,"Setup","Subtlety"},{245,2,"Initiative","Subtlety"},
{284,1,"Preparation","Subtlety"},{1705,3,"Vitality","Combat"},
{181,5,"Blade Rhythm","Combat"},{1827,1,"Improved Slice and Dice","Combat"},
{2076,1,"Killing Spree","Combat"}}
local function readRanks()
    local ok,class,t,group=pcall(EchoLedgerReadTalents)
    if ok and class=="ROGUE" then return t,group end
end
local function message(s) DEFAULT_CHAT_FRAME:AddMessage("|cff76ebceRipcurrent|r  "..s) end
local function nextRanks()
    local t,group=readRanks()
    if not t then message("Open Talents, apply or cancel pending changes, then retry.");return end
    local ok,n=pcall(GetUnspentTalentPoints,false,false,group or 1)
    message("Available points  "..(ok and tostring(n or "?") or "?").."    •    Next ranks in order")
    local count=0
    for _,step in ipairs(route) do
        local id,rank=step[1],step[2]
        if (t[id] or 0)<rank then
            local start=(t[id] or 0)+1
            message(step[4].."   "..step[3].."   "..(start==rank and tostring(rank) or start.."–"..rank).."/"..EchoLedgerTalents[id][4])
            count=count+1
            if count==3 then return end
        end
    end
    if count==0 then message("All planned ranks learned.") end
end
-- Per-spell priorities. A talent-dependent card retains some future value.
local priority={
 [1033074]={79,301,98},[1033042]={78,301,97},[1033054]={86,204,94},
 [1033076]={82,301,92},[1036037]={43,303,96},[1033036]={88,1825,96},
 [1033038]={76},[1033072]={74},[1033028]={75},[1033032]={79},
 [1033018]={52,223,93},[1033004]={48,223,89},[1033006]={49,223,87},
 [200303]={51,223,84},[1033026]={30,205,88},[1033014]={24,205,73},
 [1033010]={18,2076,82},[1033012]={19,2076,85},
 [1033058]={38,1706,88},[200452]={80},[200493]={88},[200455]={75},[200496]={82},
 [200460]={80},[200501]={87},[200465]={78},[200506]={88},
 [200031]={55,206,64},[200531]={63,206,72},[200537]={72,206,83},[1033078]={30,205,75},
 [200016]={66},[200463]={73},[200504]={82},[200443]={81},[200690]={95},
 [200427]={48,187,62},[200534]={57,187,71},[200540]={72,187,87},[200776]={80,187,96},
 [200001]={76},[200004]={69},[200009]={75},[200017]={60},[200018]={71},[200035]={61},
 [200674]={9},[200732]={10},[200884]={15},[200005]={12},
 [201028]={68},[201029]={77},[201030]={88},
 [201208]={37,223,65},[201209]={43,223,74},[201210]={54,223,84},
}
local function score(card,t,draw,nodes)
    local id=tonumber(card._spellId)
    local perk=card._perkData or {}
    local data=ProjectEbonhold and ProjectEbonhold.PerkDatabase
    local def=data and data[id] or {}
    local held=ownedIds[id] or 0
    local cap=tonumber(card._maxStacks or perk.maxStack or def.maxStack)
    if cap and cap>0 and held>=cap then return 0 end
    local spec=card.specBadge and card.specBadge.specName
    local weight=0
    for _,family in ipairs(def.families or {}) do
        spec=spec or family:match("^Rogue %- (.+)$")
        if family=="Melee DPS" then weight=math.max(weight,19)
        elseif family=="Survivability" then weight=math.max(weight,18)
        elseif family=="Tank" then weight=math.max(weight,9) end
    end
    local q=tonumber(perk.quality or def.quality) or 0
    local value=26+weight+math.min(3,q)*7
    if spec=="Combat" then value=value+7 elseif spec then value=value-14 end
    local rule=priority[id]
    if rule then value=rule[2] and t[rule[2]] and rule[3] or rule[1] end
    if id>=1033000 and id<=1033002 then value=(t[223] and 76 or 45)+(id-1033000)*6 end
    if id>=1033020 and id<=1033022 then value=(t[205] and 70 or 30)+(id-1033020)*5 end
    if (id==1033042 and ownedIds[1033074]) or (id==1033074 and ownedIds[1033042]) then value=value+6 end
    if id==1033076 and ownedIds[1033054] then value=value+5 end
    if id==1033054 and (ownedIds[1033076] or t[284]) then value=value+4 end
    if id==1033036 and t[221] then value=value+2 end
    if id==1033018 and t[3916] then value=value+2 end
    -- Keep observed combat signals small relative to talent prerequisites.
    local totals=combatLog().procTotals or {}
    if (id==1033042 or id==1033074) and t[301] and (totals["Counter-strike"] or 0)>=5 then value=value+2 end
    if id==1033036 and (totals["Combat Potency"] or 0)>=5 then value=value+2 end
    if id==1033036 or (id>=201028 and id<=201030) then
        for node=31345,31349 do if (nodes[node] or 0)>0 then value=value+1 end end
    end
    if id==200776 or id==200427 or id==200534 or id==200540 then
        for _,node in ipairs({287,117,2000}) do if (nodes[node] or 0)>0 then value=value+1 end end
    end
    if draw and draw.chosen==0 and spec and not perk.isGuaranteed then
        if spec=="Combat" then return 100 end
        value=math.min(value,34)
    end
    return math.max(1,math.min(99,value-math.min(held,4)*2))
end
local badges={}
local function hide()
    for _,b in pairs(badges) do b:Hide() end
end
local function badge(card)
    local parent=card.visual or card
    local b=badges[card]
    if b then return b end
    b=CreateFrame("Frame",nil,parent)
    badges[card]=b
    b:EnableMouse(false);b:SetAllPoints(parent)
    b:SetFrameLevel(parent:GetFrameLevel()+15)
    b.edges={}
    for i,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local line=b:CreateTexture(nil,"OVERLAY")
        line:SetTexture(.23,1,.43,1)
        if i<=2 then
            line:SetPoint(edge.."LEFT");line:SetPoint(edge.."RIGHT");line:SetHeight(3)
        else
            line:SetPoint("TOP"..edge);line:SetPoint("BOTTOM"..edge);line:SetWidth(3)
        end
        b.edges[i]=line
    end
    b.bg=b:CreateTexture(nil,"BACKGROUND")
    b.bg:SetSize(48,24);b.bg:SetPoint("TOPLEFT",7,-7)
    b.text=b:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    b.text:SetPoint("CENTER",b.bg,"CENTER")
    return b
end
local cached,refreshAt,nodes=nil,0,{}
local function learnedNodes()
    local result={}
    local state=EbonAPI and EbonAPI.State
    local ok,load=pcall(state and state.GetLoadout)
    if ok and load and type(load.nodes)=="table" then
        for id,rank in pairs(load.nodes) do result[id]=tonumber(rank) or 0 end
    end
    local valid,_,owned=pcall(classState)
    if valid and type(owned)=="table" then
        for id,yes in pairs(owned) do if yes then result[id]=1 end end
    end
    return result
end
local function update()
    local pe=EbonAPI and EbonAPI.Ebonhold
    local panel=pe and pe.PerkFrame and pe.PerkFrame() or ProjectEbonholdPerkFrame
    if not panel or panel.perksHidden or not panel:IsShown()
        or (panel.IsVisible and not panel:IsVisible()) or archive().ripcurrentOff then hide();return end
    local active={}
    for _,card in ipairs({panel:GetChildren()}) do
        if card.inUse and tonumber(card._spellId) and card:IsVisible() then active[#active+1]=card end
    end
    if #active==0 then hide();return end
    if not cached or clock>=refreshAt then
        cached=readRanks() or {}
        nodes=learnedNodes()
        refreshAt=clock+1
    end
    local t=cached
    local draw=ProjectEbonhold and ProjectEbonhold.Perks and ProjectEbonhold.Perks.currentSpecDraw
    local best,values=0,{}
    for _,card in ipairs(active) do
        local v=score(card,t,draw,nodes)
        best=math.max(best,v);values[card]=v
    end
    for card,b in pairs(badges) do if not values[card] then b:Hide() end end
    for _,card in ipairs(active) do
        local b,v=badge(card),values[card]
        local top=v==best and v>0
        if b.value~=v or b.top~=top then
            b.value=v;b.top=top
            b.text:SetText(v==0 and "MAX" or (top and "|cff8affaa" or "|cffffffff")..v.."|r")
            if top then b.bg:SetTexture(.02,.23,.12,.98) else b.bg:SetTexture(.03,.05,.09,.96) end
            for _,line in ipairs(b.edges) do if top then line:Show() else line:Hide() end end
        end
        b:Show()
    end
end
local lastError
function EchoLedgerRipcurrentUpdate()
    if select(2,UnitClass("player"))~="ROGUE" then return end
    local ok,err=pcall(update)
    if not ok then
        hide()
        if err~=lastError then lastError=err;message("Card display unavailable. "..tostring(err)) end
    end
end
SLASH_RIPCURRENT1="/ripcurrent"
SlashCmdList.RIPCURRENT=function(arg)
    if select(2,UnitClass("player"))~="ROGUE" then message("Rogue build only.");return end
    if arg=="off" or arg=="on" then
        archive().ripcurrentOff=arg=="off"
        if arg=="off" then hide() end
        message("Card scores "..arg)
    else nextRanks() end
end
end


end
if EchoLedgerOnReady then EchoLedgerOnReady(startCombat) else startCombat() end
