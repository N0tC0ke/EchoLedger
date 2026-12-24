EchoLedgerModule("Diagnostics", function(UI,shared)
local say=shared.say

-- Customization end
-- Compare each frame interval with our preceding layout tick. No per-frame
-- samples are retained, and addon memory is queried only at the endpoints.
do
local function memory()
    if InCombatLockdown and InCombatLockdown() or UnitAffectingCombat and UnitAffectingCombat("player") then return end
    if not UpdateAddOnMemoryUsage or not GetAddOnMemoryUsage then return end
    if not pcall(UpdateAddOnMemoryUsage) then return end
    local ok,kb=pcall(GetAddOnMemoryUsage,"EchoLedger")
    if ok and type(kb)=="number" then return math.floor(kb+.5) end
end
-- Keep summaries independent from the rolling buckets. Never scan addon
-- memory during a slowdown. Manual samples refresh Ledger's memory count.
local function fpsLimit(name)
    if not GetCVar then return end
    local ok,v=pcall(GetCVar,name)
    if ok then return tonumber(v) end
end
local function checkpoint(s,why)
    local log=EchoLedgerArchive()
    local key=why=="manual" and "lagReports" or "lagEvents"
    local list=log[key] or {}
    log[key]=list
    local row={at=time and time(),reason=why,elapsed=s.elapsed,session=s.started,
        fps=s.fps,near30=s.near30,limit=fpsLimit("maxFPS"),background=fpsLimit("maxFPSBk"),
        combat=UnitAffectingCombat and UnitAffectingCombat("player") and true or false,
        frames=0,seconds=0,over25=0,heavy=0,worst=0,peak=0,regular=0}
    for _,b in ipairs(s.buckets) do
        row.frames=row.frames+b.frames;row.seconds=row.seconds+b.seconds
        row.over25=row.over25+b.over25;row.heavy=row.heavy+b.hudHeavy
        row.regular=row.regular+(b.regular or 0)
        if b.worst>row.worst then row.worst=b.worst;row.before=b.before;row.work=b.work end
        if (b.eventPeak or 0)>(row.eventPeak or 0) then
            row.eventPeak=b.eventPeak;row.eventName=b.eventName;row.eventCount=b.eventCount
        end
        row.peak=math.max(row.peak,b.peak)
        if b.low then row.low=math.min(row.low or b.low,b.low) end
        if b.ping then row.ping=math.max(row.ping or 0,b.ping) end
    end
    local trend=log.memoryTrend
    local last=trend and trend[#trend]
    if last and last.at and row.at and last.at<=row.at and row.at-last.at<=60 then
        row.sampleAge=row.at-last.at;row.sampleKB=last.ledger;row.addonsKB=last.total
    end
    if why=="manual" then row.ledgerKB=memory() end
    if #list>=12 then table.remove(list,1) end
    list[#list+1]=row
    return row
end
-- A bounded history catches isolated stalls outside the timed combat test.
-- Only counters are saved. The full UI and the renderer run outside this timer.
function UI.stallTick(dt,cost)
    local s=UI.stalls
    if not s then
        s={buckets={},index=0,started=time and time(),elapsed=0,regular=0,near30=0};UI.stalls=s
        local log=EchoLedgerArchive()
        if log.recentFrames and log.recentFrames.index>0 then log.previousFrames=log.recentFrames end
        log.recentFrames=s
        return
    end
    local b=s.buckets[s.index]
    if not b or b.seconds>=10 then
        s.index=s.index%12+1
        b={seconds=0,frames=0,slow=0,worst=0,peak=0,overlap=0,over12=0,over17=0,over25=0,hudHeavy=0}
        if time then b.started=time() end
        s.buckets[s.index]=b
    end
    -- Measure work between layout ticks separately. The client can dispatch
    -- events on either side of OnUpdate, so this is correlation only.
    local events=EchoLedgerEventCost
    if events and events.count>0 then
        if events.total>(b.eventPeak or 0) then
            b.eventPeak=events.total;b.eventName=events.name;b.eventCount=events.count
        end
        if dt>=.025 and events.total>(b.slowEventPeak or 0) then
            b.slowEventPeak=events.total;b.slowEventName=events.name
        end
        events.count,events.total,events.max,events.name=0,0,0,nil
    end
    b.seconds=b.seconds+dt;b.frames=b.frames+1
    s.elapsed=s.elapsed+dt
    if dt>=.0315 and dt<=.0355 then
        b.regular=(b.regular or 0)+1;s.regular=s.regular+1
    end
    if dt>=.012 then
        b.over12=b.over12+1
        if dt>=1/60 then b.over17=b.over17+1 end
        if dt>=.025 then b.over25=b.over25+1 end
        if (s.last or 0)>2 then b.hudHeavy=b.hudHeavy+1 end
    end
    s.span=(s.span or 0)+dt;s.count=(s.count or 0)+1
    if s.span>=1 then
        local fps=s.count/s.span
        -- Record sustained drops even when no individual frame exceeds 100 ms.
        s.fps=fps
        local base=s.typicalFPS or fps
        s.dipSeconds=fps<base*.6 and (s.dipSeconds or 0)+1 or 0
        if s.baseline and s.dipSeconds==3 and s.elapsed>=(s.nextSpike or 0) then
            local row=checkpoint(s,"fpsDrop")
            row.baselineFPS=base;row.currentPing=s.ping;row.phase=b.peakWork
            s.nextSpike=s.elapsed+20
        end
        s.typicalFPS=base+(fps-base)*.05
        s.near30=fps>=28 and fps<=32 and s.regular>=s.count*.8 and s.near30+1 or 0
        s.regular=0
        if s.elapsed>=20 and not s.baseline then
            s.baseline=true;checkpoint(s,"baseline")
        elseif s.near30==1 and s.elapsed>=5 and s.elapsed>=(s.nextEvent or 0) then
            checkpoint(s,"steady30");s.nextEvent=s.elapsed+15
        end
        if not b.low or fps<b.low then b.low=fps end
        if GetNetStats then
            local ok,_,_,home,world=pcall(GetNetStats)
            local latency=ok and (tonumber(world) or tonumber(home))
            if latency and latency>0 then
                s.ping=latency
                b.ping=math.max(b.ping or 0,latency)
                b.minPing=math.min(b.minPing or latency,latency)
            end
        end
        s.span=0;s.count=0
    end
    if s.baseline and s.elapsed>=(s.nextSpike or 0) and
        (dt>=.1 or (s.last or 0)>=12 or (s.ping or 0)>=250) then
        local row=checkpoint(s,dt>=.1 and "freeze" or (s.last or 0)>=12 and "hud" or "latency")
        row.interval=dt*1000;row.tick=s.last;row.phase=s.work;row.currentPing=s.ping
        if type(gcinfo)=="function" then local ok,kb=pcall(gcinfo);if ok then row.luaKB=kb end end
        s.nextSpike=s.elapsed+20
    end
    if dt>.05 then
        b.slow=b.slow+1
        if (s.last or 0)>5 then b.overlap=b.overlap+1 end
    end
    if dt*1000>b.worst then
        b.worst=dt*1000;b.before=s.last;b.work=s.work
    end
    s.last=cost
    s.work=UI.tickPart
    if s.last and s.last>b.peak then b.peak=s.last;b.peakWork=s.work end
end
function UI.stallReport(previous)
    local s=UI.stalls
    if previous then s=EchoLedgerArchive().previousFrames end
    if not s or s.index==0 then say("Waiting for frames.");return end
    local slow,seconds,overlap,peak,worst=0,0,0,0,s.buckets[s.index]
    local frames,n12,n17,n25,heavy,low,ping,base=0,0,0,0,0
    local phase,eventName,eventPeak
    for _,b in ipairs(s.buckets) do
        if (b.slowEventPeak or 0)>(eventPeak or 0) then eventPeak=b.slowEventPeak;eventName=b.slowEventName end
        slow=slow+b.slow;seconds=seconds+b.seconds;overlap=overlap+b.overlap
        frames=frames+b.frames
        n12=n12+(b.over12 or 0);n17=n17+(b.over17 or 0);n25=n25+(b.over25 or 0)
        heavy=heavy+(b.hudHeavy or 0)
        if b.low then low=math.min(low or b.low,b.low) end
        if b.ping then ping=math.max(ping or b.ping,b.ping);base=math.min(base or b.minPing,b.minPing) end
        if b.worst>worst.worst then worst=b end
        if b.peak>peak then peak=b.peak;phase=b.peakWork end
    end
    if seconds<=0 then return end
    if not previous then
        local row=checkpoint(s,"manual")
        say(("Saved   last second %s FPS   32-35 ms frames %d   caps %s / %s (background)"):format(
            row.fps and ("%.0f"):format(row.fps) or "-",row.regular,row.limit or "?",row.background or "?"))
    end
    local network=ping and ("   Ping %d-%d ms"):format(base,ping) or ""
    say(("%.0fs   %.0f FPS avg%s   worst %.1fms%s"):format(seconds,frames/seconds,low and ("   %.0f FPS low (1s)"):format(low) or "",worst.worst,network))
    if eventPeak then say(("Slow frames   peak event batch %.2fms   longest handler %s"):format(eventPeak,eventName or "?")) end
    if worst.over12 then
        say(("Frames at least 12ms: %d   16.7ms: %d   25ms: %d   over 50ms: %d"):format(n12,n17,n25,slow))
        if worst.before then say(("%d of %d frames at least 12ms followed HUD work above 2ms."):format(heavy,n12)) end
    end
    if worst.before then
        say(("Before worst frame  %s %.2fms   HUD peak  %s %.2fms   %d frames over 50ms after HUD work above 5ms"):format(worst.work or "HUD",worst.before,phase or "HUD",peak,overlap))
    else say("HUD timing unavailable for this frame.") end
end
function UI.startPerf(auto)
    if not debugprofilestop then
        if not auto then say("The client has no addon timer.") end
        return
    end
    UI.perf={initialKB=memory(),seconds=0,frames=0,slow=0,worst=0,longest=0,total=0,previous=0,overlap=0}
    if not auto then say("Measuring for 90 seconds. /ledger perf again ends early.") end
end
function UI.endPerf()
    local s=UI.perf
    UI.perf=nil
    if s.frames==0 then say("No frames sampled yet.");return end
    s.finalKB=memory()
    s.report=("Over %.0fs   %d frames above 50ms   worst %.1fms   HUD avg %.2fms / peak %.2fms   %d slow frames after a HUD tick above 5ms"):format(
        s.seconds,s.slow,s.worst,s.total/s.frames,s.longest,s.overlap)
    if s.initialKB and s.finalKB then s.report=s.report..("   Ledger %d to %d KiB"):format(s.initialKB,s.finalKB) end
    EchoLedgerArchive().perfSample=s
    say(s.report)
end
function UI.frameTime(s,dt,cost)

    if s.warm then
        s.seconds=s.seconds+dt;s.frames=s.frames+1;s.total=s.total+cost
        s.worst=math.max(s.worst,dt*1000);s.longest=math.max(s.longest,cost)
        if dt>.05 then
            s.slow=s.slow+1
            if s.previous>5 then s.overlap=s.overlap+1 end
        end
    end
    s.warm=true;s.previous=cost
    if s.seconds>=90 then UI.endPerf() end
end
end

end)
