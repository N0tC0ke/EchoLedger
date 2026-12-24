EchoLedgerModule("Reports", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local number=shared.number
local pct=shared.pct
local timeLabel=shared.timeLabel
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local rates=shared.rates
local show=shared.show
local colors=shared.chatColors
local inputState=shared.inputState
local beginMessage=shared.beginMessage

do
local function initReport()
local report,lastDraft
local function draft(line)
    if UI.saved or UI.unlocked then say("Lock the HUD before drafting a report.");return end
    local e=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if not e or not e:IsShown() then
        local box=shared.input and shared.input.box or ChatFrame1EditBox
        local old=box and box:GetText()
        if old and old~="" and old~=lastDraft then say("Chat already has a draft. Open it to continue.");return end
        if shared.input then beginMessage()
        elseif ChatFrame_OpenChat then ChatFrame_OpenChat("",ChatFrame1) end
        e=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() or shared.input and shared.input.box or ChatFrame1EditBox
    end
    if not e or not e:IsShown() then say("Open chat first, then click the report.");return end
    local old=e:GetText()
    if old and old~="" and old~=lastDraft then say("Chat already has a draft. Clear it to paste a report.");return end
    line=line:gsub("[|%c]"," ")
    if #line>240 then line=line:sub(1,240):gsub("[\192-\255][\128-\191]*$","") end
    e:SetFocus();e:SetText(line);lastDraft=line
    if e.SetCursorPosition then e:SetCursorPosition(#line) end
    if shared.input then inputState() end
end
local keys={"damage","heal","taken","procs"}
local titles={"Damage","Healing","Taken","Procs"}
local function stageName(s)
    if s.boss then return (s.defeated and "Kill" or "Boss").."  "..s.name end
    if s.enemies==0 then return "Support" end
    return (s.enemies>1 and "Pack" or "Mob").."  "..(s.name or "Unknown")..(s.enemies>1 and " +"..(s.enemies-1) or "")
end
local function per(s,k)
    return number(s[k]*(k=="procs" and 60 or 1)/EchoLedgerRateSeconds(s.seconds))
end
local function message(title,s)
    local line="EchoLedger • "..title.." • "..timeLabel(s.seconds).." • "..number(s.damage).." dmg / "..per(s,"damage").." DPS • "..per(s,"heal").." HPS • "..number(s.taken).." taken • "..s.procs.." procs"
    if s.top and s.top[1] then line=line.." • "..s.top[1].name.." "..number(s.top[1].value) end
    return line
end
local graphColors={{.24,.71,.99},{.23,.86,.61},{1,.44,.33},{.72,.51,1}}
local function plot(f,r,list,sum)
    local g=r and type(r.graph)=="table" and r.graph
    local mode,k=f.mode,keys[f.mode]
    local step=g and tonumber(g.step)
    if not step or step<1 or type(g[mode])~="table" then g=nil end
    f.canSwitch=g~=nil
    local timeline=g and not f.byStage
    while timeline and sum.seconds>step*60 do step=step*2 end
    local n=timeline and math.max(1,math.ceil(sum.seconds/step)) or #list
    local scale=mode==4 and 60 or 1
    local avg=sum[k]*scale/EchoLedgerRateSeconds(sum.seconds)
    local peak,at=0,0
    local x=0
    for i,b in ipairs(f.bins) do
        if i<=n then
            local s=list[i]
            local start=timeline and (i-1)*step or x
            local duration=timeline and math.min(step,math.max(0,sum.seconds-start)) or s.seconds
            local amount=0
            if timeline then
                local factor=step/tonumber(g.step)
                for j=(i-1)*factor+1,math.min(60,i*factor) do amount=amount+(tonumber(g[mode][j]) or 0) end
            else amount=s[k] end
            -- Equalize full buckets. A short encounter uses the same denominator as the meter.
            local rate=amount*scale/EchoLedgerRateSeconds(timeline and math.min(step,sum.seconds) or duration)
            x=start+duration
            b.rate=rate;b.amount=amount;b.start=start;b.finish=x
            b.stage=not timeline and s or nil
            if rate>peak then peak=rate;at=i end
        else b:Hide() end
    end
    local c=graphColors[mode]
    local top=math.max(1,peak,avg)
    for i=1,n do
        local b=f.bins[i]
        local left=math.floor((i-1)*551/n)
        local width=math.floor(i*551/n)-left
        b:ClearAllPoints();b:SetPoint("TOPLEFT",16+left,-152)
        b:SetSize(width,80)
        b.fill:SetSize(math.max(1,width-2),math.max(1,76*b.rate/top))
        if b.stage and b.stage.boss then b.fill:SetTexture(.91,.64,.23,.95)
        else b.fill:SetTexture(c[1],c[2],c[3],i==at and 1 or .69) end
        show(b.fill,b.amount>0);b:Show()
    end
    f.mean:ClearAllPoints();f.mean:SetPoint("TOPLEFT",f,"TOPLEFT",16,-232+76*avg/top)
    show(f.mean,avg>0)
    caption(f.switch,timeline and "By stage" or g and "Timeline" or "Stages")
    f.switch:SetAlpha(g and 1 or .45)
    f.chartTitle:SetText((timeline and shared.mint..step.."s bins" or gold.."Stages").."|r   Peak "..number(peak).." "..rates[mode].."   "..muted.."Avg "..number(avg))
    f.startLabel:SetText(muted..(timeline and "0:00" or n>0 and "Stage 1" or ""))
    f.endLabel:SetText(muted..(timeline and timeLabel(sum.seconds) or n>1 and "Stage "..n or ""))
    f.midLabel:SetText(muted..(timeline and "Hover for totals   /   Click to draft" or n>0 and "Click a stage to draft" or "No fight recorded"))
end
local function graphWidgets(f)
    f.chartTitle=text(f,16,124,438)
    f.switch=button(f,465,121,102,function() if f.canSwitch then f.byStage=not f.byStage;f.redraw() end end)
    fill(f.switch,.09,.16,.22)
    rect(f,16,152,551,80,.031,.058,.092)
    for j=0,3 do rect(f,16,152+20*j,551,1,.12,.19,.25,.6) end
    f.bins={}
    for i=1,60 do
        local b=CreateFrame("Button",nil,f);f.bins[i]=b
        b:EnableMouse(true)
        b.fill=rect(b,0,0,1,1,1,1,1)
        b.fill:ClearAllPoints();b.fill:SetPoint("BOTTOMLEFT",1,0)
        if b.SetHighlightTexture then b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","ADD") end
        if b.GetHighlightTexture and b:GetHighlightTexture() then b:GetHighlightTexture():SetVertexColor(.12,.22,.28,.45) end
        b:SetScript("OnClick",function(self)
            if self.stage then draft(message(stageName(self.stage),self.stage))
            else
                draft("EchoLedger • "..timeLabel(self.start).." - "..timeLabel(self.finish).." • "..titles[f.mode].." "..number(self.amount).." • "..number(self.rate).." "..rates[f.mode])
            end
        end)
        b:SetScript("OnEnter",function(self)
            if not UI.tips("meter") then return end
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(self.stage and stageName(self.stage) or timeLabel(self.start).." - "..timeLabel(self.finish))
            GameTooltip:AddLine(titles[f.mode].."  "..number(self.amount).."    "..number(self.rate).." "..rates[f.mode],.56,.86,1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",UI.clearHelp);b:SetScript("OnHide",UI.clearHelp)
    end
    local line=CreateFrame("Frame",nil,f);line:SetSize(551,1);line:SetFrameLevel(f:GetFrameLevel()+3)
    line:EnableMouse(false);fill(line,.92,.97,1,.8);f.mean=line
    f.startLabel=text(f,16,234,100)
    f.midLabel=text(f,143,234,297,"CENTER")
    f.endLabel=text(f,466,234,101,"RIGHT")
end
local function draw()
    local f=report
    local history=EchoLedgerCombatLog().reports or {}
    local live=EchoLedgerLiveReport and EchoLedgerLiveReport()
    local index=0
    if f.selected then
        for i,v in ipairs(history) do if v==f.selected then index=i;break end end
        if index==0 then f.selected=nil end
    end
    if index==0 and not live then index=1 end
    local r=index==0 and live or history[index]
    f.index=index
    local list=r and r.list or {}
    local k=keys[f.mode]
    local sum={damage=0,heal=0,taken=0,procs=0,seconds=0,kills=0,tank=0}
    local peak,boss=0,nil
    for _,s in ipairs(list) do
        for key in pairs(sum) do sum[key]=sum[key]+s[key] end
        peak=math.max(peak,s[k])
        if s.boss then boss=s.name end
    end
    local title=boss or (#list==1 and list[1].name) or "Combat"
    local when=r and r.stamp and date and date("%d %b  %H:%M",r.stamp) or ""
    f.title:SetText((index==0 and shared.mint.."LIVE" or gold.."#"..(r and r.sequence or "-")).."|r  "..title)
    f.when:SetText(muted..when)
    f.storage:SetText((UI.saved or shared.db).saveCombat and gold.."Saved" or shared.mint.."Session")
    f.status:SetText(r and (timeLabel(sum.seconds).."   /   "..#list.." stages   /   "..sum.kills.." kills   /   "..timeLabel(sum.tank).." tanking")
        or muted.."New reports appear after your next fight.")
    for i,b in ipairs(f.metrics) do
        local key=keys[i]
        b.name:SetText((i==f.mode and shared.mint or muted)..titles[i])
        b.stat:SetText(number(sum[key]).."  "..per(sum,key).." "..rates[i])
        if i==f.mode then b.line:Show() else b.line:Hide() end
    end
    plot(f,r,list,sum)
    f.offset=math.min(math.max(0,#list-6),math.max(0,f.offset or 0))
    local first=math.max(1,#list-5-f.offset)
    f.range:SetText(#list>0 and (first.."-"..math.min(#list,first+5).." / "..#list) or "")
    f.unit:SetText(rates[f.mode])
    local last=list[#list]
    local top=f.mode==1 and last and last.top
    for i,b in ipairs(f.rows) do
        local j=first+i-1
        local s=list[j]
        b.stage=s
        if s then
            local label=stageName(s)
            b.name:SetText((s.boss and gold or shared.mint)..j.."|r  "..label)
            b.duration:SetText(timeLabel(s.seconds))
            b.amount:SetText(number(s[k]));b.rate:SetText(per(s,k))
            local c=colors[f.mode]
            if s.boss then b.bar:SetTexture(.78,.45,.12,.8) else b.bar:SetTexture(c[1],c[2],c[3],.8) end
            b.bar:SetWidth(math.max(1,551*s[k]/math.max(1,peak)))
            if s[k]==0 then b.bar:Hide() else b.bar:Show() end
            b.line=message(label,s);b:Show()
        elseif top and top[j-#list] then
            local a=top[j-#list]
            local share=pct(a.value*100/math.max(1,last.damage))
            b.name:SetText(muted.."  #"..#list.."  |r"..a.name)
            b.duration:SetText(share);b.amount:SetText(number(a.value))
            b.rate:SetText(number(a.value/EchoLedgerRateSeconds(last.seconds)))
            b.bar:SetTexture(.13,.36,.39,.66)
            b.bar:SetWidth(math.max(1,551*a.value/math.max(1,last.damage)));b.bar:Show()
            b.line="EchoLedger • "..stageName(last).." • "..a.name.." • "..number(a.value).." damage ("..share..")"
            b:Show()
        else b.line=nil;b:Hide() end
    end
    f.full.line=r and message(title.." ("..#list.." stages)",sum) or nil
    f.full:SetAlpha(r and 1 or .4)
    f.older:SetAlpha(index<#history and 1 or .4)
    f.newer:SetAlpha(index>(live and 0 or 1) and 1 or .4)
end
local function nav(delta)
    local history=EchoLedgerCombatLog().reports or {}
    local i=report.index+delta
    if i==0 and EchoLedgerLiveReport and EchoLedgerLiveReport() then report.selected=nil
    elseif history[i] then report.selected=history[i] else return end
    report.offset=0;draw()
end
local function paste(self) if self.line then draft(self.line) end end
local function inspect(b)
    UI.hover(b,true)
    local s=b.stage
    if not s or not UI.tips("meter") then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(stageName(s))
    GameTooltip:AddLine(s.kills.." killed   /   "..s.hits.." hits   /   "..s.crits.." crits",.65,.84,1)
    GameTooltip:AddLine(number(s.heal).." healed   /   "..number(s.taken).." taken",.55,1,.8)
    if s.top and GameTooltip.AddDoubleLine then
        for _,a in ipairs(s.top) do GameTooltip:AddDoubleLine(a.name,number(a.value),1,1,1,1,.8,.42) end
    end
    GameTooltip:Show()
end
function UI.openReport()
    if not report then
        local f=CreateFrame("Frame","EchoLedgerCombatReport",UIParent)
        report=f;f.mode=1;f.redraw=draw;f:SetSize(583,535);f:SetScale(math.min(1,UIParent:GetHeight()/550,UIParent:GetWidth()/600));f:SetPoint("CENTER");f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function(self) self:StartMoving() end)
        f:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerCombatReport") end
        fill(f,.015,.029,.048,.99);rect(f,0,0,583,2,.22,.85,.73)
        f.title=text(f,16,13,253,"LEFT","GameFontNormal");f.when=text(f,270,13,114,"RIGHT")
        f.older=button(f,395,10,75,function() nav(1) end);caption(f.older,"< Older")
        f.newer=button(f,471,10,71,function() nav(-1) end);caption(f.newer,"Newer >")
        caption(button(f,545,10,28,function() f:Hide() end),"X")
        f.status=text(f,16,38,471);f.storage=text(f,490,38,75,"RIGHT")
        f.metrics={}
        for i=1,4 do
            local b=button(f,16+(i-1)*139,65,134,function() f.mode=i;draw() end)
            b:SetHeight(50);fill(b,.046,.09,.133)
            b.name=text(b,6,5,122);b.stat=text(b,6,24,124,"LEFT","GameFontNormal")
            b.line=rect(b,0,48,134,2,.27,.87,.75);f.metrics[i]=b
        end
        graphWidgets(f)
        text(f,22,261,94):SetText(muted.."STAGES")
        f.range=text(f,116,261,150)
        text(f,265,261,80,"RIGHT"):SetText(muted.."Time / %")
        text(f,352,261,105,"RIGHT"):SetText(muted.."Total")
        f.unit=text(f,470,261,88,"RIGHT")
        f.rows={}
        for i=1,6 do
            local b=button(f,16,282+(i-1)*33,551,paste);b:SetHeight(29)
            fill(b,.044,.074,.11)
            b.bar=rect(b,0,0,1,29,1,1,1);b.bar:SetDrawLayer("BORDER")
            b.name=text(b,6,5,255);b.duration=text(b,269,5,60,"RIGHT")
            b.amount=text(b,336,5,105,"RIGHT");b.rate=text(b,454,5,88,"RIGHT","GameFontNormal")
            b:SetScript("OnEnter",inspect);f.rows[i]=b
        end
        f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) f.offset=f.offset+d;draw() end)
        text(f,16,495,375):SetText(muted.."Click a stage to draft it. Enter sends.")
        f.full=button(f,404,490,163,paste);f.full:SetHeight(28);fill(f.full,.055,.26,.26)
        caption(f.full,shared.mint.."Draft full fight")
        f:SetScript("OnUpdate",function(self,dt)
            self.clock=(self.clock or 0)+dt
            if self.clock>=.5 then
                self.clock=0
                local seq=EchoLedgerCombatLog().sequence
                local fight=EchoLedgerCurrentFight()
                local store=EchoLedgerCombatLog()
                if self.source~=store then self.selected=nil;self.offset=0 end
                if self.seq~=seq or self.fight~=fight or self.index==0 or self.source~=store then
                    self.source=store
                    self.seq=seq;self.fight=fight;draw()
                end
            end
        end)
    end
    report.source=EchoLedgerCombatLog()
    report.selected=nil;report.offset=0;report:Show();draw()
end
end
initReport()
end

end)
