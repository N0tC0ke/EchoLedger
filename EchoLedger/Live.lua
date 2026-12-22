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
local function grants(state)
    if not state or not state.GetOwned or not state.GetLocked then return end
    local owned,locked=state.GetOwned(),state.GetLocked()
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
function EchoLedgerHUDValues()
    local stacks=stackCount
    local t=fight
    if not t then return 0,0,0,0,stacks end
    local seconds=math.max(.1,(t.stop or GetTime())-t.start)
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
-- Keep observed cast/buff events separate from inferred cooldown triggers.
local flowID=200237
local pending,lastFlow={},nil
local function tally(t,key)
    t[key]=(t[key] or 0)+1
end
local function procEvent(key)
    local log=archive()
    log.procTotals=log.procTotals or {}
    tally(log.procTotals,key)
    tally(fight.procs,key)
    fight.procCount=fight.procCount+1
    if EchoLedgerHudProc then EchoLedgerHudProc(key,fight.procs[key]) end
end
local function echoRow(id)
    local row=fight.echoes[id]
    if not row then row={id,0,0,0,0,0};fight.echoes[id]=row end
    return row
end
local function echoEvent(kind,source,target,player,id,name)
    if source~=player or not fight or fight.stop then return end
    local suffix
    if kind=="SPELL_CAST_SUCCESS" then suffix=" cast"
    elseif kind=="SPELL_AURA_APPLIED" or kind=="SPELL_AURA_REFRESH" then suffix=" aura"
    else return end
    local echo=ownedIds[id] and id or ownedNames[name]
    if echo then
        local row=echoRow(echo)
        local k=suffix==" cast" and 4 or 5
        row[k]=row[k]+1
        procEvent((name or tostring(echo))..suffix)
    end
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
                    procEvent("Temporal Flow ~")
                    local row=echoRow(flowID);row[7]=(row[7] or 0)+1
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
    local totals=EchoLedgerFights and EchoLedgerFights.procTotals or {}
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
    local totals=EchoLedgerFights and EchoLedgerFights.procTotals or {}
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
local function beginFight()
    fight={start=GetTime(),damage=0,hits=0,crits=0,procCount=0,healCount=0,takenCount=0,echoes={},skills={},owned=ownedIds}
    -- Taken, blocked, resisted, absorbed, dodged, parried, missed, effective
    -- healing, overheal, received, tank time, sample time, status+1, %, raw, tanking.
    fight.roles={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}
    fight.support={};fight.procs={}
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
local function support(kind,name,value,extra)
    if kind=="H" then fight.healCount=fight.healCount+1 else fight.takenCount=fight.takenCount+1 end
    local k=kind..name
    local row=fight.support[k] or {kind..encodeLabel(name),0,0,0}
    row[2]=row[2]+value;row[3]=row[3]+1;row[4]=row[4]+(extra or 0)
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
    local log=archive()
    log.sequence=math.max(log.sequence,#log)+1
    log.procHistory=log.procHistory or {}
    log.procHistory[log.sequence]=fight.procs
    local _,class=UnitClass("player")
    local ids={}
    for id,n in pairs(fight.owned) do ids[#ids+1]=id.."."..n end
    log[#log+1]=table.concat({log.profile,time(),log.sequence,class,UnitLevel("player"),table.concat(ids,","),summary()},":")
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
local echoEvents={SPELL_CAST_SUCCESS=true,SPELL_AURA_APPLIED=true,SPELL_AURA_REFRESH=true}
local function combat(_,kind,source,_,_,target,targetName,_,id,name,school,amount,over,six,swingCrit,block,absorb,crit)
    if kind=="UNIT_DIED" or kind=="UNIT_DESTROYED" then
        if target then
            summons[target]=nil
            if EchoLedgerTargetDied then EchoLedgerTargetDied(target) end
        end
        return
    end
    if echoEvents[kind] then
        if fight and not fight.stop and source then echoEvent(kind,source,target,UnitGUID("player"),id,name) end
        return
    end
    if kind=="SPELL_ENERGIZE" then
        if potency[id] and fight and not fight.stop and source and source==target and source==UnitGUID("player") then
            procEvent("Combat Potency")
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
        local r=fight.roles
        if mine then
            r[8]=r[8]+real;r[9]=r[9]+waste
            support("H",name or "Heal",real,waste)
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
        support("T",name or "Incoming",taken)
        return
    end
    if not mine then return end
    if summoned then rememberSummon(source,GetTime()) end
    if kind=="SPELL_SUMMON" and target then rememberSummon(target,GetTime());return end
    if not hit then return end
    if target==source or target==player then return end
    local echo=not companion and not swing and (ownedIds[id] and id or ownedNames[name])
    if not fight or fight.stop then beginFight() end
    if kind=="SPELL_DAMAGE" and not companion and not echo and counterHits[id] then
        procEvent(counterHits[id])
    end
    if swing then amount,over,crit=id,name,swingCrit end
    local damage=math.max(0,(amount or 0)-math.max(0,over or 0))
    if damage>0 then lastHitTime,lastHitAmount,lastHitCrit=GetTime(),damage,crit end
    fight.damage=fight.damage+damage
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
        entry[2]=entry[2]+damage
        entry[3]=entry[3]+1
        if crit then entry[4]=entry[4]+1 end
        if kind=="SPELL_PERIODIC_DAMAGE" then entry[5]=entry[5]+1 end
    end
    if echo then
        local row=echoRow(echo)
        row[2]=row[2]+damage
        row[3]=row[3]+1
        if kind=="SPELL_PERIODIC_DAMAGE" then row[6]=row[6]+1
        else procEvent((name or tostring(echo)).." hit") end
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
    "COMBAT_LOG_EVENT_UNFILTERED"}) do driver:RegisterEvent(event) end
pcall(driver.RegisterEvent,driver,"ACTIVE_TALENT_GROUP_CHANGED")
driver:SetScript("OnEvent",function(_,event,...)
    if event=="PLAYER_ENTERING_WORLD" then
        watch();ready=true;nextRead=clock
    elseif event=="PLAYER_LEAVING_WORLD" then
        finishFight()
        ready=false;fight=nil;summons={};pending={};lastFlow=nil;pruneAt=0
        snapshot=nil;ownedIds,ownedNames,stackCount={},{},0
        lastHitTime,lastHitAmount,lastHitCrit=nil,nil,nil
    elseif not ready then return
    elseif event=="UNIT_SPELLCAST_SUCCEEDED" then queueSpell(...)
    elseif event=="COMBAT_LOG_EVENT_UNFILTERED" then combat(...)
    elseif event=="PLAYER_REGEN_DISABLED" then
        if not fight or fight.stop then beginFight() end
    elseif event=="PLAYER_REGEN_ENABLED" then
        finishFight();nextRead=clock
    else nextRead=math.min(nextRead,clock+.18) end
end)
driver:SetScript("OnUpdate",function(_,dt)
    if not ready then return end
    clock=clock+dt
    if #pending>0 then checkCooldowns(GetTime()) end
    if clock>=nextRead then
        nextRead=clock+1
        if fight and not fight.stop and not UnitAffectingCombat("player") and GetTime()-fight.start>1 then finishFight() end
        pcall(grants,EbonAPI and EbonAPI.State)
    end
    if clock>=nextRogue then
        local rogue=select(2,UnitClass("player"))=="ROGUE"
        nextRogue=clock+(rogue and .12 or 1)
        if rogue then EchoLedgerRipcurrentUpdate() end
    end
    if fight and not fight.stop and (not fight.sample or GetTime()-fight.sample>=.1) then threat() end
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
    local totals=archive().procTotals or {}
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

