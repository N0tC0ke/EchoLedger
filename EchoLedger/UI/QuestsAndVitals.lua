EchoLedgerModule("QuestsAndVitals", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local number=shared.number
local rect=shared.rect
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
local cfg=shared.cfg
local base=shared.base
local active=shared.active
local timerUpdate=shared.timerUpdate

local function nearby(now)
    local c=UI.widgets.plates.cfg or shared.db.hud.plates
    UI.targetPlate=nil
    if C_NamePlate and C_NamePlate.GetNamePlates and (active(c) or shared.db.hud.nameplates.enabled) and now>=(UI.scanPlates or 0) then
        UI.scanPlates=now+.65
        local list=C_NamePlate.GetNamePlates() or {}
        for _,plate in ipairs(list) do
            local u=plate.namePlateUnitToken
            if u then shared.tokens[u]=true end
        end
        for i=1,math.min(60,#list+10) do
            local u="nameplate"..i
            if not shared.tokens[u] and UnitExists(u) then shared.tokens[u]=true end
        end
    end
    local collect=(c.nearby or c.attach) and not UI.saved and not UI.unlocked and active(c)
        and C_NamePlate and C_NamePlate.GetNamePlateForUnit
    UI.drawPlates(now,collect)
    local n=0
    if collect then
        for token,p in pairs(shared.tokens) do
            shared.tokens[token]=true
            local custom=UI.plateAnchor(p)
            if (custom and custom.selected) or (not custom and UnitIsUnit(token,"target")) then
                UI.targetPlate=p
            elseif n<12 and c.nearby and UnitCanAttack("player",token) then
                if not custom or custom.config.detail~=3 then
                    n=n+1
                    local f=shared.platePool[n]
                    if not f then
                        f=CreateFrame("Frame",nil,UIParent);f:EnableMouse(false);f.slots={}
                        f.empty=text(f,4,0,120);f.key="plates"
                        shared.platePool[n]=f
                    end
                    local guid=custom and custom.guid or UnitGUID(token)
                    local changed=f.cfg~=c or f.version~=UI.plateVersion
                    if changed then
                        f.cfg=c;f:SetScale(c.scale);f:SetAlpha(c.opacity/100)
                    end
                    -- UNIT_AURA invalidates this immediately. Retain a staggered
                    -- fallback for clients that omit off-target aura events.
                    if changed or f.token~=token or f.host~=custom or f.nativePlate~=p
                        or f.hostGUID~=guid or shared.auraDirty[token] or now>=f.nextScan then
                        f.token=token;f.version=UI.plateVersion;f.host=custom
                        f.nativePlate=p;f.hostGUID=guid
                        f.nextScan=now+.28+(n%4)*.045
                        shared.auraDirty[token]=nil
                        timerUpdate(f,now,false)
                    end
                end
            end
        end
    end
    for i=n+1,#shared.platePool do UI.clearPlateAuras(shared.platePool[i]) end
end
function EchoLedgerHudProc(name,count)
    if not shared.db or not shared.db.hud or shared.db.hud.alerts.hidden then return end
    local spell=name:gsub(" hit$",""):gsub(" cast$",""):gsub(" aura$",""):gsub(" ~$","")
    UI.proc={name=spell,icon=GetSpellTexture and GetSpellTexture(spell),count=count,untilTime=GetTime()+shared.db.hud.flashTime/10}
end
local replacement={player="Player",target="Target",focus="Focus and pet",pet="Focus and pet",
    progress="XP and rep",quests="Quests",map="Minimap",run="Torment"}
local function replacing(group)
    local h=shared.db.hud
    return group and h.replace and h.original[group]
end
local function displayCfg(key)
    local c=cfg(key)
    if key=="classHUD" or key=="petCommands" or key=="formCommands" then
        local on=c.mode==2 or c.mode==1 and shared.db.hud.replace
        return setmetatable({hidden=not on},{__index=c,__newindex=c})
    end
    local i=tonumber(key:match("^totem(%d)$"))
    if i and UI.usingRack() then return UI.rackConfig(i,c) end
    if key=="plates" and shared.db.hud.replace then
        return setmetatable({hidden=not c.clean,nearby=c.nearbyClean},{__index=c,__newindex=c})
    end
    local casting=key=="player" and replacing("Cast and power")
    if not (casting or replacing(replacement[key])) then return c end
    local overrides={hidden=false,combat=false}
    if casting then overrides.cast=true;overrides.power=true end
    return setmetatable(overrides,{__index=c,__newindex=c})
end
-- Keep menu actions tied to the clicked link even if chat scrolls underneath.
function UI.playerMenu(name,lineID)
    if not name or name=="" or name:find("[%s|:%[%]/]") then return end
    if not EasyMenu then
        if FriendsFrame_ShowDropdown then FriendsFrame_ShowDropdown(name,1,lineID) end
        return
    end
    if not UI.socialMenu then
        UI.socialMenu=CreateFrame("Frame","EchoLedgerPlayerMenu",UIParent,"UIDropDownMenuTemplate")
    end
    local items={{text=name,isTitle=true,notCheckable=true}}
    local function option(label,fn)
        items[#items+1]={text=label,notCheckable=true,func=fn}
    end
    if name~=UnitName("player") then
        if ChatFrame_SendTell then option(WHISPER or "Whisper",function() ChatFrame_SendTell(name) end) end
        if InviteUnit then option(INVITE or "Invite",function() InviteUnit(name) end) end
        if AddFriend then option(ADD_FRIEND or "Add friend",function() AddFriend(name) end) end
    end
    if FriendsFrame_ShowDropdown then
        option("More options",function() FriendsFrame_ShowDropdown(name,1,lineID) end)
    end
    option(CANCEL or "Cancel",function() CloseDropDownMenus() end)
    CloseDropDownMenus()
    EasyMenu(items,UI.socialMenu,"cursor",0,0,"MENU")
end
local unitButtons={}
local function unitControls(key,f)
    if locked() then UI.pending=true;return end
    if not RegisterStateDriver or not UnregisterStateDriver then return end
    local b=unitButtons[key]
    local preview=UI.saved or UI.unlocked
    if not preview and replacing(replacement[key]) and not b then
        b=CreateFrame("Button","EchoLedgerUnit_"..key,UIParent,"SecureActionButtonTemplate")
        UI.hudRoots[b]=key.." unit controls"
        b:SetFrameStrata("MEDIUM");b:SetClampedToScreen(true)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetAttribute("unit",key);b:SetAttribute("type1","target")
        local original=_G[key:sub(1,1):upper()..key:sub(2).."Frame"]
        if original and original.Click then
            b:SetAttribute("type2","click");b:SetAttribute("clickbutton2",original)
        elseif key=="target" or key=="focus" then
            b:SetScript("PostClick",function(_,mouse)
                if mouse=="RightButton" and UnitIsPlayer(key) then UI.playerMenu(UnitName(key)) end
            end)
        end
        b:SetScript("OnEnter",function(self)
            if UI.tips(key) and UnitExists(key) and GameTooltip.SetUnit then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetUnit(key)
            end
        end)
        b:SetScript("OnLeave",UI.clearHelp)
        unitButtons[key]=b
    end
    if not b then return end
    if b.driver then UnregisterStateDriver(b,"visibility");b.driver=nil end
    b:Hide()
    if not preview then
        b.active=replacing(replacement[key])
        if b.active then
            b.cfg=f.cfg;b:SetSize(f:GetWidth(),f.baseHeight);place(b)
            b:SetFrameLevel(f:GetFrameLevel()+4)
        end
    end
    if b.active then
        RegisterStateDriver(b,"visibility","["..(preview and "combat," or "").."@"..key..",exists] show; hide")
        b.driver=true
    end
end
local function cleanPanel(key)
    local f=base(key)
    f.lines={};f.bars={}
    if key=="progress" then
        for i=1,2 do
            local t=rect(f,5,4+(i-1)*21,1,19,.1,.4,.4)
            t:SetDrawLayer("BORDER");f.bars[i]=t
            f.lines[i]=text(f,7,4+(i-1)*21,280,"CENTER")
        end
    else
        f.band=rect(f,0,0,274,24,.075,.113,.164);f.band:SetDrawLayer("BORDER")
        for i=1,21 do f.lines[i]=text(f,8,i==1 and 3 or 9+(i-1)*19,254) end
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel",function(_,d)
            f.page=clamp((f.page or 1)-d,1,f.pages or 1);f.due=0
        end)
        f.next=button(f,4,1,52,function() f.page=(f.page or 1)%math.max(1,f.pages or 1)+1;f.due=0 end,true)
        f.log=button(f,62,1,45,function() if ToggleQuestLog then ToggleQuestLog() end end,true)
        caption(f.log,gold.."Log","Open quest log")
    end
end
local function panelFont(obj,c,size,outline)
    local font=c.typeface or c.font
    local path=font==1 and fontRoot.."consola.ttf" or font==2 and "Fonts\\FRIZQT__.TTF" or "Fonts\\ARIALN.TTF"
    local flags=outline and "OUTLINE" or ""
    if not obj:SetFont(UI.skinFont(path),size,flags) then obj:SetFont("Fonts\\FRIZQT__.TTF",size,flags) end
end
UI.plateFont=panelFont
-- Three recycled lines, updated only while a heal is visible.
do
local feed
local function animate(self,dt)
    self.clock=self.clock+dt
    if self.clock<.033 then return end
    self.clock=0
    local now=GetTime()
    local c=shared.db.hud.healFX
    local n=0
    for _,line in ipairs(self.lines) do
        if line.untilTime and now<line.untilTime and c.mode~=1 then
            local remaining=(line.untilTime-now)/line.life
            line:SetAlpha(math.min(1,remaining*3))
            local rise=c.motion and math.floor(12*(1-remaining)) or 0
            if line.rise~=rise or line.slot~=n then
                line.rise=rise;line.slot=n
                line:ClearAllPoints();line:SetPoint("BOTTOMLEFT",0,n*(c.size+8)+rise)
            end
            n=n+1
        else line.untilTime=nil;line:Hide() end
    end
    if n==0 then self:SetScript("OnUpdate",nil);self:Hide() end
end
function EchoLedgerHealNotice(guid,recipient,selfHeal,real,waste,critical,spell,preview)
    local c=shared.db and shared.db.hud and shared.db.hud.healFX
    if not c or c.mode==1 or (not preview and (UI.saved or c.mode==3 and not selfHeal or c.mode==4 and selfHeal)) then return end
    if real<c.minimum and not (c.over and waste>0 and real==0) then return end
    if not feed then
        feed=CreateFrame("Frame","EchoLedgerHealFeed",UIParent)
        feed:SetFrameStrata("HIGH");feed:EnableMouse(false);feed:SetClampedToScreen(true)
        feed.lines={};feed.clock=0
        for i=1,3 do
            local line=text(feed,0,0,220)
            UI.fonts[line]=nil
            feed.lines[i]=line;line:Hide()
        end
    end
    local player=UI.widgets.player
    feed:SetSize(250,(c.size+8)*3+14)
    feed:ClearAllPoints()
    if c.side==3 or not player or not player:IsShown() then
        feed:SetPoint("BOTTOM",UIParent,"CENTER",0,65)
    elseif c.side==2 then feed:SetPoint("BOTTOMRIGHT",player,"LEFT",-8,0)
    else feed:SetPoint("BOTTOMLEFT",player,"RIGHT",8,0) end
    local now=GetTime()
    local index=3
    for i,line in ipairs(feed.lines) do
        if c.merge>0 and line.untilTime and now<line.untilTime and line.guid==guid
            and line.spell==spell and now-line.since<=c.merge/10 then
            index=i;real=real+line.real;waste=waste+line.waste;critical=critical or line.critical
            break
        end
    end
    local line=table.remove(feed.lines,index);table.insert(feed.lines,1,line)
    line.guid=guid;line.spell=spell;line.real=real;line.waste=waste;line.critical=critical
    line.since=now;line.life=c.duration/10;line.untilTime=now+line.life;line.slot=nil
    local label=real>0 and palette[critical and c.crit or c.tint][2].."+"..number(real)..(critical and "!" or "").."|r" or ""
    if c.over and waste>0 then label=label..muted.."  "..number(waste).." OH|r" end
    if not selfHeal then label=label.."  "..(recipient or "Ally") end
    if c.spell and spell then label=label.."  "..muted..spell.."|r" end
    panelFont(line,shared.db.hud,c.size+(critical and 3 or 0),true)
    line:SetJustifyH(c.side==3 and "CENTER" or c.side==2 and "RIGHT" or "LEFT")
    line:SetSize(250,c.size+8)
    if line.SetWordWrap then line:SetWordWrap(false) end
    line:SetText(label);line:Show()
    feed:Show();feed:SetScript("OnUpdate",animate);animate(feed,.04)
end
end
local function drawProgress(f)
    local c=f.cfg
    local xp,max=UnitXP and UnitXP("player") or 0,UnitXPMax and UnitXPMax("player") or 0
    local name,rank,lo,hi,value
    if GetWatchedFactionInfo then name,rank,lo,hi,value=GetWatchedFactionInfo() end
    local rested=GetXPExhaustion and GetXPExhaustion() or 0
    if UI.sample or c.ghost then xp,max,name,lo,hi,value,rested=710,1000,"Reputation",0,3000,1840,210 end
    local rep=c.secondary<=2 and name and value and hi and lo and hi>lo
    local second=rep or ((c.secondary==1 or c.secondary==3) and rested>0)
    local rows=second and 2 or 1
    local pad,h=c.padding,c.rowHeight
    local w=c.width-2*pad
    f:SetSize(c.width,2*pad+rows*h+(rows-1)*c.gap)
    if shared.db.hud.surfaces.progress.preset==1 then
        if not UI.skinPanel(f,UI.minimal(c) and .12 or c.bg/100,"header") then f.bg:SetTexture(.025,.038,.06,UI.minimal(c) and .12 or c.bg/100) end
        for _,edge in ipairs(f.trim) do show(edge,c.border and shared.db.hud.edge and not UI.minimal(c)) end
    end
    if not f.rest then
        f.rest=rect(f,0,0,1,1,1,1,1);f.rest:SetDrawLayer("BORDER");f.ticks={}
        local b=CreateFrame("Button",nil,f);f.grip=b
        for x=0,2 do
            for y=0,2-x do
                local dot=rect(b,13-x*4,13-y*4,2,2,.56,.81,.9,.95)
                dot:SetDrawLayer("ARTWORK")
            end
        end
        b:SetSize(18,18);b:SetPoint("BOTTOMRIGHT");b:SetFrameLevel(f:GetFrameLevel()+9)
        b:SetScript("OnMouseDown",function(self,key)
            if key~="LeftButton" or locked() or not (UI.saved or UI.unlocked) then return end
            UI.remember()
            local x,y=GetCursorPosition()
            local cfg=f.cfg
            local scale=f:GetEffectiveScale()
            local width,height,count=cfg.width,cfg.rowHeight,f.rowCount
            pos(f);cfg.dock=false;f.dockX=nil;f.dockY=nil
            local left=cfg.x*UIParent:GetWidth()-width*cfg.scale/2
            self:SetScript("OnUpdate",function(button)
                if locked() or f.cfg~=cfg or not (UI.saved or UI.unlocked) then button:SetScript("OnUpdate",nil);return end
                local mx,my=GetCursorPosition()
                cfg.width=clamp(math.floor(width+(mx-x)/scale+.5),72,1800)
                cfg.rowHeight=clamp(math.floor(height+(y-my)/scale/count+.5),4,64)
                cfg.x=(left+cfg.width*cfg.scale/2)/UIParent:GetWidth()
                place(f);drawProgress(f)
            end)
        end)
        local function stop(self) self:SetScript("OnUpdate",nil) end
        b:SetScript("OnHide",stop)
        b:SetScript("OnMouseUp",function(self) stop(self);UI.sync() end)
    end
    f.rowCount=rows
    show(f.grip,UI.saved or UI.unlocked)
    local function fillRange(t,y,start,finish,tint,alpha)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",pad+w*(c.reverse and 1-finish or start),-y)
        t:SetSize(math.max(1,w*(finish-start)),h)
        paint(t,tint[3],tint[4],tint[5],alpha)
        show(t,finish>start)
    end
    local fmt=c.amount==2 and tostring or number
    local function row(i,title,n,total,color)
        local ratio=total>0 and clamp(n/total,0,1) or 0
        local y=pad+(i-1)*(h+c.gap)
        fillRange(f.bars[i],y,0,ratio,color,c.fillAlpha/100)
        if i==1 then
            local finish=c.restOverlay and max>0 and math.min(1,ratio+rested/max) or ratio
            fillRange(f.rest,y,ratio,finish,palette[c.restTint],c.fillAlpha/150)
        end
        local line=f.lines[i]
        line:ClearAllPoints();line:SetPoint("TOPLEFT",pad+3,-y);line:SetSize(w-6,h)
        panelFont(line,c,c.fontSize,c.outline)
        line:SetJustifyH(({"LEFT","CENTER","RIGHT"})[c.align])
        local pct=c.percent and total>0 and math.floor(100*ratio).."%" or ""
        local fields={title}
        if c.amount~=3 and total>0 then fields[#fields+1]=fmt(n).." / "..fmt(total) end
        if pct~="" then fields[#fields+1]=pct end
        if c.remaining and total>0 then fields[#fields+1]=fmt(total-n).." left" end
        local label=table.concat(fields,"   ")
        if #label*c.fontSize*.55>w-6 then label=pct~="" and pct or title end
        line:SetText(label);show(line,c.labels and h>=c.fontSize)
    end
    row(1,c.level and "Lv "..UnitLevel("player").."   XP" or "XP",xp,max,UI.tint(c.xpTint) or {0,0,.25,.3,.7})
    if rep then row(2,name,value-lo,hi-lo,UI.tint(c.repTint) or {0,0,.04,.5,.38})
    elseif second then row(2,"Rested +"..fmt(rested),rested,max,palette[c.restTint])
    else f.lines[2]:Hide();f.bars[2]:Hide() end
    for i=1,math.max(#f.ticks,c.ticks-1) do
        local t=f.ticks[i] or rect(f,0,0,1,h,0,0,0,.5);f.ticks[i]=t
        if i<c.ticks then
            t:SetDrawLayer("ARTWORK");t:ClearAllPoints();t:SetPoint("TOPLEFT",pad+w*i/c.ticks,-pad);t:SetHeight(h)
        end
        show(t,i<c.ticks)
    end
end
local function questLayout(f,c)
    f.questCache=nil
    for _,line in ipairs(f.lines) do panelFont(line,c,c.fontSize,c.outline) end
    f.amounts=f.amounts or {}
    for i=1,20 do
        if c.targets then
            local t=f.amounts[i] or text(f,0,0,60,"RIGHT")
            f.amounts[i]=t;panelFont(t,c,c.fontSize,c.outline)
        elseif f.amounts[i] then f.amounts[i]:Hide() end
    end
    if not UI.skinPanel(f,UI.minimal(c) and .12 or c.bg/100,"header") then f.bg:SetTexture(.025,.038,.06,UI.minimal(c) and .12 or c.bg/100) end
    for _,edge in ipairs(f.trim) do show(edge,c.border and shared.db.hud.edge and not UI.minimal(c)) end
end
-- Only tint the counter. Use the same graded text colors as the palette swatches.
function UI.questInk(c,n,total,fallback)
    if not c.gradient then
        local fixed=palette[c.countTint-1]
        return fixed and fixed[2] or fallback
    end
    n,total=tonumber(n),tonumber(total)
    if not n or not total or total<=0 then return fallback end
    local p=clamp(n/total,0,1)
    local a,b,t=c.lowTint,c.midTint,p*2
    if p>.5 then a,b,t=c.midTint,c.highTint,t-1 end
    local left,right=palette[a][2],palette[b][2]
    local function mix(i)
        local x=tonumber(left:sub(i,i+1),16)
        local y=tonumber(right:sub(i,i+1),16)
        return math.floor(x+(y-x)*t+.5)
    end
    return ("|cff%02x%02x%02x"):format(mix(5),mix(7),mix(9))
end
local function drawQuests(f)
    local c=f.cfg
    local rows,step=c.rows,c.targets and c.fontSize+2 or math.max(c.spacing,c.fontSize+3)
    local header=c.header and not c.targets and 25 or 0
    local objectives=c.targets or c.objectives
    local entries,visible={},0
    local function add(name,level,tasks,complete)
        if c.targets then
            visible=visible+1
            if #tasks==0 then tasks[1]={name,complete} end
            for _,task in ipairs(tasks) do
                local raw=task[1]:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
                local target,n,total=raw:match("^(.-)%s*:?%s*(%d+)%s*/%s*(%d+)%s*$")
                if not n then n,total,target=raw:match("^(%d+)%s*/%s*(%d+)%s+(.+)$") end
                target=(target or raw):gsub("%s+[Ss]lain$",""):gsub("%s+[Kk]illed$",""):gsub("%s+[Cc]ollected$","")
                local done=task[2] or (n and tonumber(n)>=tonumber(total))
                local color=palette[done and c.doneColor or c.taskColor][2]
                n,total=n or (done and "1" or "0"),total or "1"
                entries[#entries+1]={quest=name,label=color..(target~="" and target or name),
                    amount=UI.questInk(c,n,total,color)..n.."/"..total}
            end
            return
        end
        local room=rows-#entries%rows
        if c.group and #tasks<rows and #tasks+1>room then
            for j=1,room do entries[#entries+1]={label=""} end
        end
        visible=visible+1
        entries[#entries+1]={label=palette[c.titleColor][2]..(c.level and level and ("["..level.."] ") or "")..name}
        for _,task in ipairs(tasks) do
            local color=palette[task[2] and c.doneColor or c.taskColor][2]
            local label=task[1]
            if c.gradient or c.countTint>1 then
                label=label:gsub("(%d+)(%s*/%s*)(%d+)",function(n,sep,total)
                    return UI.questInk(c,n,total,color)..n..sep..total..color
                end)
            end
            entries[#entries+1]={quest=name,label=color..label,indent=c.indent}
        end
    end
    if UI.sample or c.ghost then
        local tasks={}
        if c.targets then tasks={{"Kolkar Stormer slain: 2/6",false},{"Linen Cloth: 5/8",false}}
        elseif c.objectives then
            if c.complete then tasks[1]={"Targets hit  5/5",true} end
            if c.gradient or c.countTint>1 then tasks[#tasks+1]={"Training dummies  2/6",false} end
            tasks[#tasks+1]={"Return to the trainer",false}
        end
        add("Training grounds",12,tasks)
    else
        -- Ebonhold keeps a separate multi-quest watch set. Re-resolve IDs
        -- every time because the log indices shift after turn-ins.
        local qt=ProjectEbonholdDB and ProjectEbonholdDB.questTracker
        local watched=qt and qt.watchedQuests or {}
        local native,indices={},{}
        for i=1,(GetNumQuestWatches and GetNumQuestWatches() or 0) do
            local index=GetQuestIndexForWatch(i)
            if index and index>0 and not native[index] then
                native[index]=true;indices[#indices+1]=index
            end
        end
        local count=GetNumQuestLogEntries and GetNumQuestLogEntries()
        for i=1,(count or #indices) do
            local id=count and i or indices[i]
            local name,level,_,_,header,_,finished,_,qid=GetQuestLogTitle(id)
            local complete=finished==true or (type(finished)=="number" and finished>0)
            if name and not header and (native[id] or watched[qid]) and (c.complete or not complete) then
                local tasks={}
                if not c.targets and c.objectives and complete then tasks[1]={"Ready for turn-in",true}
                elseif objectives and finished==-1 then tasks[1]={c.targets and name.." (failed)" or "Failed",false}
                elseif objectives then
                    for j=1,(GetNumQuestLeaderBoards(id) or 0) do
                        local task,_,done=GetQuestLogLeaderBoard(j,id)
                        if task and (c.complete or not done) then tasks[#tasks+1]={task,complete or done} end
                    end
                end
                add(name,level,tasks,complete)
            end
        end
    end
    if #entries==0 then entries[1]={label=muted.."No watched quests"} end
    f.emptyList=visible==0
    f.pages=math.ceil(#entries/rows);f.page=math.min(f.page or 1,f.pages)
    local offset=(f.page-1)*rows
    local last=f.questCache
    if last and last.page==f.page and last.pages==f.pages and last.visible==visible then
        local same=true
        for i=1,rows do
            local item,old=entries[offset+i],last.entries[offset+i]
            if item~=old and (not item or not old or item.quest~=old.quest or item.label~=old.label or item.amount~=old.amount or item.indent~=old.indent) then same=false;break end
        end
        if same then return end
    end
    f.questCache={offset=offset,rows=rows,entries=entries,visible=visible,page=f.page,pages=f.pages}
    f.lines[1]:SetText(shared.mint.."Quests  "..visible)
    show(f.lines[1],header>0)
    local used=0
    for i=1,20 do
        local item=i<=rows and entries[offset+i]
        local t=f.lines[i+1]
        local count=f.amounts[i]
        if count then show(count,item and item.amount) end
        show(t,item)
        if item then
            local x=8+(item.indent or 0)
            t:ClearAllPoints();t:SetPoint("TOPLEFT",x,-header-4-(i-1)*step)
            local reserve=0
            if item.amount then
                reserve=math.min(c.width*.55,math.ceil((#item.amount-10)*c.fontSize*.68)+10)
                count:ClearAllPoints();count:SetPoint("TOPRIGHT",-6,-4-(i-1)*step)
                count:SetSize(reserve,step);count:SetText(item.amount)
            end
            t:SetSize(c.width-x-7-reserve,step);t:SetText(item.label)
            if item.label~="" then used=i end
        end
    end
    caption(f.next,shared.mint..f.page.."/"..f.pages,"Next page","Scroll over the tracker to switch pages")
    f:SetHeight(header+8+step*used)
    show(f.log,header>0 and c.log);show(f.next,header>0 and f.pages>1)
    f.band:SetWidth(c.width);show(f.band,header>0 and not UI.minimal(c))
end
-- Keep saved free positions intact. Only the original untouched positions default to docking.
local function autoDock(key,c)
    if c.dock~=nil then return c.dock end
    if key=="progress" then return c.x==.5 and c.y==.57 end
    return key=="quests" and c.x==.875 and c.y==.245
end
local function screenRect(anchor)
    if not anchor or not anchor.GetLeft or not anchor:IsVisible() then return end
    local x,y=anchor:GetLeft(),anchor:GetBottom()
    if not x or not y then return end
    local scale=anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()
    return x*scale,(x+anchor:GetWidth())*scale,y*scale,(y+anchor:GetHeight())*scale
end
-- Independent compact player readout. Measure in UIParent units so a
-- different scale on the chat, totems or action bars does not change the gap.
function UI.fitLife(c)
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local left,top,bottom=sw,sh,0
    for i=1,3 do
        local f=UI.widgets["bar"..i]
        local l,r,b,t=screenRect(f)
        if l and not f.cfg.ghost and r-l>t-b and b<sh*.45 then
            left=math.min(left,l);top=math.min(top,sh-t);bottom=math.max(bottom,sh-b)
        end
    end
    if bottom<=top then return false end
    local _,chatRight=screenRect(EchoLedger_chat)
    local start=chatRight or math.max(0,left-180)
    local right,y=start,bottom
    for i=1,6 do
        local f=UI.widgets["totem"..i]
        local l,r,b,t=screenRect(f)
        if l and not f.cfg.ghost and r<=left and r>start and sh-b>=top and sh-t<=bottom then
            right=math.max(right,r);y=math.min(y,sh-t-14*f:GetScale())
        end
    end
    local gap=3
    local x
    if c.direction<=2 then
        local room=left-right-2*gap
        -- If the totems run flush to the hotbars, stop above the arrows.
        if room<14 and y<bottom then
            bottom=y-gap
            room=left-start-2*gap
            if bottom-top<48 then top=math.max(0,bottom-128) end
        end
        if room<14 or bottom<48 then return false end
        c.thickness=math.min(44,math.floor(room))
        c.length=clamp(math.floor(bottom-top),48,340)
        x=left-gap-c.thickness/2
        y=bottom-c.length
    else
        local room=left-start-2*gap
        if room<66 then return false end
        c.length=math.min(320,math.floor(room));c.thickness=c.power and 40 or 25
        x=left-gap-c.length/2;y=y-gap-c.thickness
    end
    c.scale=1;c.x=x/sw;c.y=math.max(0,y)/sh;c.hidden=false
    shared.db.hud.dockLinks.life=nil
    return true
end
function UI.buildLife()
    local f=base("life")
    for _,k in ipairs({"health","power","shield","edgeLight"}) do
        local t=rect(f,0,0,1,1,1,1,1)
        t:SetDrawLayer((k=="power" or k=="health") and "BORDER" or "ARTWORK")
        f[k]=t
    end
    f.marks={}
    for i=1,3 do
        local t=rect(f,0,0,1,1,.01,.025,.04,.68);t:SetDrawLayer("ARTWORK");f.marks[i]=t
    end
    f.hpText=text(f,0,0,1,"CENTER");f.mpText=text(f,0,0,1,"CENTER")
end
function UI.layoutLife(f,c)
    local vertical=c.direction<=2
    local reverse=c.direction==2 or c.direction==4
    local length=c.length-4
    local cross=c.thickness-4
    local power=c.power and (vertical and math.min(5,math.floor(cross*.23)) or math.floor(cross*.4)) or 0
    local hp=cross-(power>0 and power+1 or 0)
    f:SetSize(vertical and c.thickness or c.length,vertical and c.length or c.thickness)
    f.vertical=vertical;f.reverse=reverse;f.span=length;f.depth=hp
    local point=vertical and (reverse and "TOPLEFT" or "BOTTOMLEFT") or (reverse and "BOTTOMRIGHT" or "BOTTOMLEFT")
    local function anchor(t,offset,depth)
        t:ClearAllPoints()
        t:SetPoint(point,f,point,vertical and 2+offset or reverse and -2 or 2,
            vertical and (reverse and -2 or 2) or 2+offset)
        if vertical then t:SetWidth(depth) else t:SetHeight(depth) end
    end
    anchor(f.health,0,hp);anchor(f.power,hp+1,math.max(1,power));anchor(f.shield,0,2)
    f.shield:SetTexture(.42,.93,1,.98)
    f.edgeLight:ClearAllPoints()
    local edge=vertical and (reverse and "BOTTOM" or "TOP") or (reverse and "LEFT" or "RIGHT")
    f.edgeLight:SetPoint(edge,f.health,edge);f.edgeLight:SetSize(vertical and hp or 1,vertical and 1 or hp)
    f.edgeLight:SetTexture(.85,1,.96,.8)
    for i,t in ipairs(f.marks) do
        local n=math.floor(length*i/4)
        t:ClearAllPoints();t:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",vertical and 2 or 2+n,vertical and 2+n or 2)
        t:SetSize(vertical and hp or 1,vertical and 1 or hp);show(t,c.marks)
    end
    for i,t in ipairs({f.hpText,f.mpText}) do
        local h=i==1 and hp or power
        t:ClearAllPoints();t:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",2,vertical and 2 or i==1 and 2 or hp+3)
        t:SetSize(vertical and cross or length,vertical and length or math.max(1,h))
        UI.fonts[t]=nil;panelFont(t,c,vertical and clamp(math.floor(cross/2.6),9,12) or clamp(h-1,9,13),true)
        if t.SetWordWrap then t:SetWordWrap(false) end
    end
    f.lastHealth=nil
end
function UI.drawLife(f,now)
    local c=f.cfg
    if not active(c) then f:Hide();return end
    local demo=UI.sample or c.ghost
    local hp,maxHP=UnitHealth("player"),UnitHealthMax("player")
    local mp,maxMP=UnitPower("player"),UnitPowerMax("player")
    local shield=c.shield and UI.absorbAmount("player",UnitGUID("player"),DragonUI and DragonUI.UnitFrameLayersKit,now) or 0
    if demo then hp,maxHP,mp,maxMP,shield=3240,4800,72,100,c.shield and 540 or 0 end
    f:Show();UI.previewTag(f,demo)
    if f.lastHealth==hp and f.maxHealth==maxHP and f.lastPower==mp and f.maxPower==maxMP and f.shieldValue==shield then return end
    f.lastHealth=hp;f.maxHealth=maxHP;f.lastPower=mp;f.maxPower=maxMP;f.shieldValue=shield
    local ratio=maxHP>0 and clamp(hp/maxHP,0,1) or 0
    local function fillBar(t,value)
        show(t,value>0)
        if value>0 then
            local span=math.max(1,f.span*math.min(1,value))
            if f.vertical then t:SetHeight(span) else t:SetWidth(span) end
        end
    end
    local tint=palette[c.warning and ratio<=shared.db.hud.low/100 and 15 or c.color]
    local res=palette[c.resource]
    paint(f.health,tint[3]*.63,tint[4]*.63,tint[5]*.63,1)
    paint(f.power,res[3]*.72,res[4]*.72,res[5]*.72,1)
    fillBar(f.health,ratio);show(f.edgeLight,ratio>0)
    fillBar(f.power,c.power and maxMP>0 and mp/maxMP or 0)
    fillBar(f.shield,maxHP>0 and shield/maxHP or 0)
    local pct=math.floor(ratio*100+.5).."%"
    show(f.hpText,c.numbers and (f.vertical and c.thickness>=22 or not f.vertical and c.thickness>=24))
    if f.vertical and c.thickness<28 then pct=tostring(math.floor(ratio*100+.5)) end
    show(f.mpText,c.numbers and c.power and not f.vertical and c.thickness>=32 and maxMP>0)
    f.hpText:SetText((f.vertical or f.span<84) and pct or f.span<130 and number(hp).."  "..pct or hp.." / "..maxHP.."   "..pct)
    f.mpText:SetText(f.span<130 and number(mp) or mp.." / "..maxMP)
end
local function dockPanel(f)
    if UI.moving==f or not autoDock(f.key,f.cfg) then return end
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=f:GetScale()
    local w,h=f:GetWidth()*scale,f:GetHeight()*scale
    local x,y
    if f.key=="progress" then
        local left,_,bottom,top=screenRect(shared.stats)
        x=left or 10
        y=bottom and sh-bottom+8 or sh*.43
        if y+h>sh-10 and top then y=sh-top-h-8 end
        local ml,mr,mb,mt=screenRect(shared.meter)
        if ml and x<mr and x+w>ml and y+h>sh-mt and y<sh-mb then
            y=sh-mb+8
            if y+h>sh-10 then y=sh-mt-h-8 end
        end
    else
        local right=sw-88
        for _,id in ipairs({"MultiBarRightButton1","MultiBarLeftButton1"}) do
            local edge=screenRect(_G[id])
            if edge and edge>sw*.72 then right=math.min(right,edge-10) end
        end
        for i=4,5 do
            local bar=UI.widgets["bar"..i]
            if bar and not bar.cfg.hidden then
                local edge=screenRect(bar)
                if edge and edge>sw*.72 then right=math.min(right,edge-10) end
            end
        end
        x=right-w;y=sh*.245
        for _,id in ipairs({"Minimap","ProjectEbonholdPlayerRunFrame","ProjectEbonholdInstanceTracker","EchoLedger_map","EchoLedger_run"}) do
            local l,r,b,t=screenRect(_G[id])
            if l and x<r+8 and x+w>l-8 and y+h>sh-t-8 and y<sh-b+12 then
                if sh-b+14+h<sh-12 then y=sh-b+14 else x=l-w-12 end
            end
        end
    end
    x=clamp(x,6,math.max(6,sw-w-6));y=clamp(y,6,math.max(6,sh-h-6))
    if f.dockX~=x or f.dockY~=y then
        f:ClearAllPoints();f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",x/scale,-y/scale)
        f.dockX=x;f.dockY=y
    end
end

shared.nearby=nearby
shared.replacement=replacement
shared.replacing=replacing
shared.displayCfg=displayCfg
shared.unitButtons=unitButtons
shared.unitControls=unitControls
shared.cleanPanel=cleanPanel
shared.panelFont=panelFont
shared.drawProgress=drawProgress
shared.questLayout=questLayout
shared.drawQuests=drawQuests
shared.autoDock=autoDock
shared.screenRect=screenRect
shared.dockPanel=dockPanel
end)
