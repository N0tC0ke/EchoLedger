EchoLedgerModule("Groups", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local number=shared.number
local timeLabel=shared.timeLabel
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local pos=shared.pos
local place=shared.place
local resources=shared.resources
local generic=shared.generic
local setLabel=shared.setLabel
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local frame=shared.frame
local trim=shared.trim
local base=shared.base
local slot=shared.slot
local clockText=shared.clockText
local panelFont=shared.panelFont

do
local function counts()
    local n=GetNumRaidMembers and GetNumRaidMembers() or 0
    local p=GetNumPartyMembers and GetNumPartyMembers() or 0
    return n==0 and p>0 and p+1 or 0,n
end
local function token(key,i)
    if key=="raid" then return "raid"..i end
    return i==1 and "player" or "party"..(i-1)
end
local function enabled(c)
    return c.mode==2 or (c.mode==1 and shared.db.hud.replace)
end
-- Finder reads client state only. Queue changes stay in the native UI.
do
    local panel
    local function readAPI(fn,...)
        if type(fn)~="function" then return nil end
        local ok,a,b,c,d,e,g,h,i,j,k,l,m,n=pcall(fn,...)
        if ok then return a,b,c,d,e,g,h,i,j,k,l,m,n end
    end
    function UI.nativeFinder()
        if locked() then UI.toggleDungeons();return end
        if LFDParentFrame and LFDParentFrame:IsShown() then return end
        if ToggleLFDParentFrame and pcall(ToggleLFDParentFrame) then return end
        if LFDMicroButton and LFDMicroButton.Click and pcall(LFDMicroButton.Click,LFDMicroButton) then return end
        if LFDParentFrame and ShowUIPanel and pcall(ShowUIPanel,LFDParentFrame) then return end
        say("Dungeon finder unavailable. Try the game's Dungeon Finder key.")
    end
    function UI.dungeonClick(mouse)
        if mouse=="RightButton" then UI.toggleDungeons()
        else UI.nativeFinder() end
    end
    local modes={queued="Queued",proposal="Group found",rolecheck="Role check",listed="Listed",
        lfgparty="Dungeon group",abandonedInDungeon="In dungeon"}
    local function status(f)
        local exit=UI.canExitDungeon()
        show(f.leaveDungeon,exit);show(f.solo,not exit);show(f.partyMode,not exit)
        local mode=readAPI(GetLFGMode)
        local _,tank,heal,damage=readAPI(GetLFGRoles)
        local roles=(tank and "Tank " or "")..(heal and "Heal " or "")..(damage and "DPS" or "")
        local raid=readAPI(GetNumRaidMembers) or 0
        local size=raid>0 and raid or (readAPI(GetNumPartyMembers) or 0)+1
        local title=modes[mode] or mode or (GetLFGMode and "Not queued" or "Queue unknown")
        local name,kind,_,difficulty=readAPI(GetInstanceInfo)
        local info=(kind=="party" or kind=="raid") and ((name or "Instance").."  "..(difficulty or ""))
            or (roles~="" and "Roles  "..roles or "Choose roles in the game finder")
        if mode=="queued" then
            local ok,_,t,h,d,_,where,avg,_,_,_,wait,start=readAPI(GetLFGQueueStats)
            if ok then
                if type(start)=="number" then title=title.."  "..timeLabel(math.max(0,GetTime()-start)) end
                local eta=type(wait)=="number" and wait>=0 and wait or avg
                if type(eta)=="number" and eta>=0 then title=title.."   Est. "..timeLabel(eta) end
                if t and h and d then info=("Needed   %s tank   %s heal   %s DPS"):format(t,h,d)
                elseif where and where~="" then info=where end
            end
        elseif mode=="proposal" then info="Respond in the game's ready dialog"
        elseif mode=="rolecheck" then info="Confirm your role in the game finder" end
        f.status:SetText(shared.mint..title)
        f.group:SetText(gold..(raid>0 and "Raid " or "Party ")..size)
        f.info:SetText(info)
        f.roles:SetText(muted..roles)
    end
    local function catalog(f)
        local list=readAPI(GetLFDChoiceOrder,{})
        if type(list)~="table" or #list==0 then list=LFDDungeonList or {} end
        local seen,rows={},{}
        local function add(id,random)
            if type(id)~="number" or id<=0 or seen[id] then return end
            local name,_,lo,hi,_,_,_,_,_,_,difficulty,_,desc=readAPI(GetLFGDungeonInfo,id)
            if not name or name=="" then return end
            seen[id]=true
            local level=tonumber(lo) or 0
            local cap=tonumber(hi) or 0
            local range=level>0 and ("Lv "..level..(cap>level and "-"..cap or cap==level and "" or "+")) or ""
            local label=random and "Random" or difficulty==2 and "Heroic" or "Dungeon"
            rows[#rows+1]={id=id,name=name,low=level,high=cap,range=range,label=label,desc=desc}
        end
        for i=1,readAPI(GetNumRandomDungeons) or 0 do add((readAPI(GetLFGRandomDungeonInfo,i)),true) end
        for _,id in ipairs(list) do add(id) end
        f.catalog=rows
    end
    local function locks()
        local rows={}
        for i=1,readAPI(GetNumSavedInstances) or 0 do
            local name,_,reset,difficulty,locked,extended,_,raid,maxPlayers,diff=readAPI(GetSavedInstanceInfo,i)
            if name and (locked or extended or locked==nil) then
                local sec=tonumber(reset) or 0
                rows[#rows+1]={name=name,low=sec,label=raid and "Raid" or "Dungeon",desc=diff or "",
                    range=sec>0 and ("%dh %02dm"):format(math.floor(sec/3600),math.floor(sec/60)%60) or "Expired"}
            end
        end
        return rows
    end
    local tabs={"Browse","Favorites","Lockouts"}
    local function renderList(f)
        local query=(f.search:GetText() or ""):lower()
        local saved=f.tab==3
        local level=readAPI(UnitLevel,"player") or 0
        local rows={}
        for _,v in ipairs(saved and locks() or f.catalog) do
            local fits=level<=0 or (level>=v.low and (v.high<=0 or level<=v.high))
            if (saved or ((not f.level or fits) and (f.tab==1 or f.pins[v.id])))
                and (v.name.." "..v.label):lower():find(query,1,true) then rows[#rows+1]=v end
        end
        table.sort(rows,function(a,b)
            if not saved and f.cfg.pins and f.pins[a.id]~=f.pins[b.id] then return f.pins[a.id]==true end
            if a.low~=b.low then return a.low<b.low end
            if a.name~=b.name then return a.name<b.name end
            return (a.id or 0)<(b.id or 0)
        end)
        f.pages=math.max(1,math.ceil(#rows/#f.rows))
        f.page=clamp(f.page,1,f.pages)
        f.count:SetText(("%d / %d   (%d)"):format(f.page,f.pages,#rows))
        f.empty:SetText(query~="" and "No matches" or saved and "No lockouts reported" or f.tab==2 and "Click a dungeon to save it here" or
            #f.catalog==0 and "Open Game finder, then refresh" or "Try turning off My level")
        show(f.empty,#rows==0)
        for i,b in ipairs(f.tabs) do caption(b,(i==f.tab and shared.mint or muted)..tabs[i],tabs[i]);show(b.line,i==f.tab) end
        caption(f.filter,saved and "Reset in" or f.level and shared.mint.."My level" or "All levels",saved and "Time until reset" or "Toggle level range filter")
        for i,b in ipairs(f.rows) do
            local v=rows[(f.page-1)*#f.rows+i]
            b.entry=v;show(b,v~=nil)
            if v then
                local starred=v.id and f.pins[v.id]
                b.tag:SetText(saved and muted.."ID" or starred and gold.."*" or muted.."+")
                b.name:SetText(v.name);b.kind:SetText(muted..v.label);b.range:SetText(gold..v.range)
                local hint=v.desc or ""
                if v.id then
                    local card=readAPI(EbonAPI and EbonAPI.ClientData and EbonAPI.ClientData.Dungeon,v.id)
                    local door=card and card.doors and card.doors[1]
                    if door and tonumber(door.x) and tonumber(door.y) then
                        local scale=tonumber(door.x)<=1 and tonumber(door.y)<=1 and 100 or 1
                        hint=hint..("\nEntrance   %s  %.1f, %.1f"):format(door.file or "",door.x*scale,door.y*scale)
                    end
                    hint=hint..(starred and "\nClick to remove from favorites" or "\nClick to favorite").."\nRight-click to open the game finder"
                end
                caption(b,"",v.name,hint)
            end
        end
    end
    local function build()
        local f=frame("EchoLedgerDungeons")
        f:Hide();f:SetFrameStrata("HIGH");f:EnableMouse(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function() f:StartMoving() end)
        f:SetScript("OnDragStop",function()
            f:StopMovingOrSizing();pos(f)
            if not locked() then UI.dockDrop(f,f.cfg);place(f);UI.followDocks() end
        end)
        UI.chromeFill(f,"panel");UI.chromeBand(f,0,"header");rect(f,0,27,404,1,.28,.8,.71)
        text(f,9,5,72,nil,"GameFontNormal"):SetText(shared.mint.."DUNGEONS")
        f.group=text(f,82,5,65)
        f.status=text(f,12,35,290);f.roles=text(f,286,35,106,"RIGHT");f.info=text(f,12,56,380)
        local function btn(parent,x,y,w,label,fn,tip)
            local b=button(parent,x,y,w,fn);UI.chromeFill(b,"control");caption(b,label,tip or label);return b
        end
        local function finderMode(mode)
            if locked() then say("Change finder mode after combat.");return end
            local state=readAPI(GetLFGMode)
            if state and state~="" and state~="none" then say("Finish or leave the active finder session first.");return end
            if mode==1 and ((readAPI(GetNumPartyMembers) or 0)>0 or (readAPI(GetNumRaidMembers) or 0)>0) then
                say("Leave your group before choosing Solo.");return
            end
            local action=EbonAPI and EbonAPI.Actions and EbonAPI.Actions.SetFinderMode
            local result=readAPI(action,mode)
            if type(result)=="table" and result.sent then
                say((mode==1 and "Solo" or "Group").." requested. Check the mode before joining.")
            else
                say("Mode change unavailable. Select it in the game finder.")
            end
            UI.nativeFinder()
        end
        f.leaveDungeon=btn(f,148,3,108,"|cffffb5a4Leave Dungeon|r",UI.exitDungeon,"Teleport out and stay in the group")
        f.solo=btn(f,148,3,49,shared.mint.."Solo",function() finderMode(1) end,"Request solo mode and open the finder")
        f.partyMode=btn(f,200,3,56,"Group",function() finderMode(0) end,"Restore group mode and open the finder")
        f.finder=btn(f,259,3,70,gold.."Finder",UI.nativeFinder,"Choose roles, difficulty and queue in the game")
        btn(f,367,3,30,"X",function() f:Hide() end,"Close")
        local body=CreateFrame("Frame",nil,f);f.body=body
        body:SetPoint("TOPLEFT",0,-83);body:SetSize(404,302)
        function f:collapse(small)
            self:SetSize(404,small and 82 or 385);show(body,not small)
            caption(self.mini,small and "+" or "-",small and "Expand" or "Keep status visible")
            if small then self.search:ClearFocus() end
        end
        f.mini=btn(f,332,3,31,"-",function() f:collapse(body:IsShown()) end)
        local function refresh()
            if f.tab==3 then readAPI(RequestRaidInfo) else catalog(f) end
            renderList(f)
        end
        f.tabs={}
        for i,label in ipairs(tabs) do
            local b=btn(body,10+(i-1)*129,0,126,label,function() f.tab=i;f.page=1;f.search:SetText("");refresh() end)
            b.line=rect(b,0,21,126,2,.28,.8,.71);b.line:SetDrawLayer("ARTWORK")
            f.tabs[i]=b
        end
        local q=CreateFrame("EditBox",nil,body);f.search=q
        q:SetPoint("TOPLEFT",10,-31);q:SetSize(255,22);q:SetAutoFocus(false);q:SetMaxLetters(42)
        q:SetFontObject(GameFontHighlight);q:SetTextInsets(7,6,0,0);UI.chromeFill(q,"field")
        local hint=text(q,7,2,235);hint:SetText(muted.."Search by name or type")
        q:SetScript("OnTextChanged",function() show(hint,(q:GetText() or "")=="");f.page=1;renderList(f) end)
        q:SetScript("OnEscapePressed",function() q:SetText("");q:ClearFocus() end)
        q:SetScript("OnEnterPressed",function() q:ClearFocus() end)
        f:SetScript("OnHide",function() q:ClearFocus() end)
        f.filter=btn(body,269,31,125,"",function() if f.tab~=3 then f.level=not f.level;f.page=1;renderList(f) end end)
        f.empty=text(body,10,140,384,"CENTER");f.rows={}
        for i=1,8 do
            local b=btn(body,10,60+(i-1)*25,384,"",function(self,mouse)
                local v=self.entry
                if not v or not v.id then return end
                if mouse=="RightButton" then UI.nativeFinder();return end
                f.pins[v.id]=not f.pins[v.id] or nil;renderList(f)
            end)
            b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b.tag=text(b,3,2,21,"CENTER");b.name=text(b,28,2,194);b.kind=text(b,225,2,68)
            b.range=text(b,294,2,83,"RIGHT");f.rows[i]=b
        end
        local function page(d) f.page=f.page+d;renderList(f) end
        body:EnableMouseWheel(true);body:SetScript("OnMouseWheel",function(_,d) page(d>0 and -1 or 1) end)
        btn(body,10,267,30,"<",function() page(-1) end,"Previous page")
        f.count=text(body,42,269,107,"CENTER")
        btn(body,151,267,30,">",function() page(1) end,"Next page")
        btn(body,191,267,92,"Refresh",refresh)
        btn(body,287,267,107,"Party & raid",function() f:Hide();UI.groupOpen=false;UI.toggleGroup() end)
        f:SetScript("OnUpdate",function(_,dt)
            f.elapsed=f.elapsed+dt
            if f.elapsed<1 then return end
            f.elapsed=0;status(f)
            if body:IsShown() and f.tab==3 then renderList(f) end
        end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerDungeons") end
        return f
    end
    function UI.toggleDungeons(force)
        if not force and panel and panel:IsShown() then panel:Hide();return end
        if UI.saved then say("Apply or cancel your layout first.");return end
        panel=panel or build()
        local f=panel
        f.cfg=shared.db.hud.dungeons
        shared.db.dungeonFavorites=shared.db.dungeonFavorites or {}
        f.pins=shared.db.dungeonFavorites
        f.elapsed=0;f.tab=1;f.page=1;f.level=f.cfg.level
        catalog(f);f.search:SetText("");f:collapse(not force and f.cfg.compact)
        place(f);status(f);renderList(f);f:Show();UI.followDocks()
    end
end
function UI.toggleGroup()
    UI.groupOpen=not UI.groupOpen
    UI.drawGroup(UI.widgets.group)
end
local function command(f,x,y,w,label,fn,tip)
    local b=button(f,x,y,w,function(_,mouse)
        if UI.saved or UI.unlocked then return end
        fn(mouse)
    end)
    UI.chromeFill(b,"control");caption(b,label,tip or label)
    table.insert(f.controls,b)
    return b
end
local function friendList(f)
    local list={}
    if GetNumFriends and GetFriendInfo then
        for i=1,GetNumFriends() do
            local name,level,class,zone,online=GetFriendInfo(i)
            if name then list[#list+1]={name=name,level=level,class=class,online=online and true or false} end
        end
    end
    table.sort(list,function(a,b)
        if a.online~=b.online then return a.online end
        return a.name<b.name
    end)
    f.friends=list
end
local function grouped(name)
    local p,r=counts()
    for i=1,p+r do
        if UnitName(token(r>0 and "raid" or "party",i))==name then return true end
    end
end
local function invite(f,b)
    if not b.friend or not b.friend.online or not InviteUnit or grouped(b.friend.name) then return end
    local name=b.friend.name
    if (f.sent[name] or 0)>GetTime() then return end
    InviteUnit(name);f.sent[name]=GetTime()+8;f.friendsPainted=nil;UI.drawGroup(f)
end
local function leaveGroup()
    if type(LeaveParty)~="function" then say("Leave group is unavailable.");return end
    LeaveParty()
    UI.groupOpen=false;UI.widgets.group:Hide()
end
local function manager(f)
    f:SetFrameStrata("HIGH");f.controls={};f.page=1
    f.title=text(f,10,6,94,"LEFT","GameFontNormal")
    command(f,266,4,26,"X",UI.toggleGroup,"Close group menu")
    command(f,8,32,140,"Invite target",function()
        if not (InviteUnit and UnitExists("target") and UnitIsPlayer("target")) or UnitIsUnit("target","player") then say("Target another player first.");return end
        InviteUnit(UnitName("target"))
    end)
    command(f,152,32,140,"Ready check",function()
        local p,r=counts()
        if DoReadyCheck and ((p>0 and IsPartyLeader and IsPartyLeader()) or (r>0 and ((IsRaidLeader and IsRaidLeader()) or (IsRaidOfficer and IsRaidOfficer())))) then DoReadyCheck()
        else say("Only a group leader or raid assistant can start a ready check.") end
    end)
    command(f,8,58,140,"Raid manager",function() ToggleFriendsFrame(5) end)
    command(f,152,58,140,"Convert to raid",function()
        local p=counts()
        if p>0 and IsPartyLeader and IsPartyLeader() and ConvertToRaid then ConvertToRaid()
        else say("You must lead a party to convert it.") end
    end)
    f.roster={}
    for i=1,5 do
        local b
        b=command(f,8,85+(i-1)*24,284,"",function() if f.showFriends then invite(f,b) elseif b.member then UI.playerMenu(b.member) end end,"Member options or invite friend")
        f.roster[i]=b
    end
    f.hint=text(f,10,123,280,"CENTER")
    f.hint:SetText(muted.."Target a player to invite them.")
    command(f,8,209,35,"<",function() f.page=math.max(1,f.page-1);UI.drawGroup(f) end,"Previous members")
    f.pages=text(f,46,211,65,"CENTER")
    command(f,114,209,35,">",function() f.page=f.page+1;UI.drawGroup(f) end,"Next members")
    command(f,153,209,64,"Frames",function() UI.openGroups() end,"Frame settings")
    f.sent={}
    f.friendTab=command(f,169,4,92,"Friends",function()
        f.showFriends=not f.showFriends;f.page=1;f.friends=nil
        if f.showFriends and ShowFriends then ShowFriends() end
        UI.drawGroup(f)
    end,"Switch between group and friends")
    f.dungeons=command(f,220,209,72,"Dungeons",function(mouse)
        UI.toggleGroup();UI.dungeonClick(mouse)
    end,"Game finder   /   Right-click for Ledger and Solo")
    f.dungeons:RegisterForClicks("LeftButtonUp","RightButtonUp")
    f.leave=command(f,108,4,55,"Leave",function()
        local p,r=counts()
        if p+r==0 or not UI.groupOpen or not f:IsShown() then return end
        leaveGroup()
    end,"Leave the current party or raid")
    f.leave.keepColor=true;caption(f.leave,"|cffff9085Leave|r","Leave the current party or raid")
    f.leave:Hide()
end
function UI.buildGroups()
    for _,key in ipairs({"party","raid","group"}) do
        local f=base(key);f.groupPanel=true
        if key=="group" then manager(f)
        else
            f.cells={}
            -- Keep secure targets fixed at their full grid coordinates. Only
            -- the painted background contracts as members leave during combat.
            f.skin=CreateFrame("Frame",nil,f);f.skin:SetPoint("TOPLEFT");f.skin:EnableMouse(false)
            f.bg:Hide();f.skin.bg=fill(f.skin,.03,.047,.072,.95)
            if key=="party" then
                local b=button(f,0,0,58,function(self)
                    if UI.saved or UI.unlocked or not f:IsShown() or not self:IsShown() then return end
                    -- A party can become a raid between the last paint and mouse-up.
                    if counts()>0 then leaveGroup() end
                end)
                f.leave=b;b.keepColor=true
                fill(b,.16,.052,.065,.97)
                caption(b,"|cffff9085Leave|r","Leave party")
                b:Hide()
            end
            for i=1,key=="party" and 5 or 40 do
                local row=CreateFrame("Frame",nil,f);f.cells[i]=row
                row:SetFrameLevel(f.skin:GetFrameLevel()+1)
                row.unit=token(key,i);row:EnableMouse(false)
                fill(row,.045,.072,.10,.95)
                row.hp=rect(row,0,0,1,1,0,0,0);row.hp:SetDrawLayer("BORDER")
                row.mp=rect(row,0,0,1,1,0,0,0);row.mp:SetDrawLayer("BORDER")
                row.mark=rect(row,0,0,3,1,1,.8,.24);row.mark:SetDrawLayer("ARTWORK")
                row.name=text(row,5,0,50);row.value=text(row,0,0,45,"RIGHT")
                if key=="party" then
                    row.dpsBox=CreateFrame("Frame",nil,row)
                    local d=row.dpsBox
                    d:EnableMouse(false);fill(d,.028,.052,.082,.97)
                    d.bar=rect(d,0,0,1,3,.19,.81,.76)
                    d.bar:ClearAllPoints();d.bar:SetPoint("BOTTOMLEFT")
                    d.value=text(d,0,0,50,"CENTER")
                    d.label=text(d,0,0,50,"CENTER")
                    row.powerText=text(row,5,0,50)
                    row.effects={};row.powerBack=rect(row,0,0,1,1,.025,.04,.07,.95)
                end
            end
        end
    end
end
local function partyLayout(row,c,w,h)
    local side=math.min(c.auraSize,h-2)
    local rows=math.min(2,math.floor(h/(side+2)))
    local columns=math.min(math.ceil(c.auraCount/rows),math.max(0,math.floor((w-106)/(side+2))))
    local count=(c.benefits or c.harmful) and math.min(c.auraCount,columns*rows) or 0
    row.limit=count;row.nextAura=0;row.auraUnit=nil
    row.span=w-(count>0 and columns*(side+2)+2 or 0)
    for i=1,math.max(#row.effects,count) do
        local b=row.effects[i]
        if not b then
            b=slot(row,i);row.effects[i]=b
            b.line=rect(b,0,0,1,2,1,1,1);b.line:SetDrawLayer("OVERLAY")
            b.line:ClearAllPoints();b.line:SetPoint("BOTTOMLEFT")
            b.time:ClearAllPoints();b.time:SetPoint("BOTTOM",0,1)
            b.note:ClearAllPoints();b.note:SetPoint("TOPRIGHT",0,1)
            if b.icon.SetTexCoord then b.icon:SetTexCoord(.07,.93,.07,.93) end
        end
        b:Hide();b.title=nil
        if i<=count then
            local x=(i-1)%columns
            local y=math.floor((i-1)/columns)
            b:SetSize(side,side);b:ClearAllPoints()
            b:SetPoint("TOPLEFT",row.span+3+x*(side+2),-1-y*(side+2))
            b.line:SetWidth(side)
            for _,label in ipairs({b.time,b.note}) do
                local sz=math.min(11,math.floor(side*.55))
                label:SetSize(side,sz+2);panelFont(label,c,sz,true)
            end
        end
    end
    local depth=c.power and math.min(c.resourceHeight,h-13) or 0
    row.mp:SetHeight(math.max(1,depth-1))
    row.powerBack:ClearAllPoints();row.powerBack:SetPoint("BOTTOMLEFT")
    row.powerBack:SetSize(row.span,math.max(1,depth));show(row.powerBack,c.power)
    row.powerText:ClearAllPoints();row.powerText:SetPoint("BOTTOMLEFT",5,0)
    row.powerText:SetSize(row.span-9,math.max(1,depth))
    panelFont(row.powerText,c,math.min(c.fontSize,math.max(9,depth-2)),true)
    return h-depth
end
local function partyEffects(row,c,demo,status,now)
    if row.limit==0 then return end
    local u=row.unit
    local guid=demo and "preview" or UnitGUID(u)
    if row.nextAura>now and row.auraUnit==guid and row.auraStatus==status then return end
    row.nextAura=now+.35;row.auraUnit=guid;row.auraStatus=status
    local used=0
    if not status then
        for pass=1,2 do
            local bad=pass==1
            local read=bad and UnitDebuff or UnitBuff
            if (bad and c.harmful or not bad and c.benefits) and (demo or read) then
                for index=1,row.limit-used do
                    local name,icon,n,ends,id,rank
                    if demo then
                        if bad and index>1 then break end
                        id=bad and 8050 or index==1 and 324 or 21562
                        name,rank,icon=GetSpellInfo(id)
                        name=name or "Preview";n=index==1 and not bad and 3 or 1;ends=now+6*index
                    else
                        local kind,duration,owner,steal,consolidate
                        name,rank,icon,n,kind,duration,ends,owner,steal,consolidate,id=read(u,index)
                    end
                    if not name then break end
                    used=used+1
                    local b=row.effects[used]
                    if b.title~=name or b.art~=icon or b.bad~=bad or b.id~=id then
                        b.title=name;b.bad=bad;b.art=icon;b.id=id
                        b.icon:SetTexture(UI.auraArt(icon,id,name))
                        b.line:SetTexture(bad and 1 or .18,bad and .24 or .92,bad and .22 or .68,1)
                        b:Show()
                    end
                    local stacks=n and n>1 and tostring(n) or ""
                    local timer=c.auraTimers and ends and ends>now and clockText(ends-now) or ""
                    if b:GetWidth()<20 and stacks~="" then timer="" end
                    if b.stackText~=stacks then b.note:SetText(stacks);b.stackText=stacks end
                    if b.timeText~=timer then b.time:SetText(timer);b.timeText=timer end
                end
            end
        end
    end
    for i=used+1,#row.effects do
        local b=row.effects[i]
        if b.title then b:Hide();b.title=nil end
    end
end
local function hit(row,parent,key)
    local u=row.unit
    local b=CreateFrame("Button",nil,parent,"SecureActionButtonTemplate")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetAttribute("unit",u);b:SetAttribute("type1","target")
    b:SetScript("PostClick",function(_,mouse)
        if mouse=="RightButton" and UnitExists(u) then UI.playerMenu(UnitName(u)) end
    end)
    b:SetScript("OnEnter",function(self)
        if UI.tips(key) and UnitExists(u) and GameTooltip.SetUnit then
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetUnit(u)
            if row.effects then
                if row.dpsBox:IsShown() and row.dpsBox.total then
                    local d=row.dpsBox
                    GameTooltip:AddLine((d.last and "Last fight" or "Current fight").."   "..number(d.total).." damage   "..number(d.rate).." DPS",.46,.92,.85)
                end
                for _,b in ipairs(row.effects) do
                    if b.title then GameTooltip:AddLine((b.bad and "|cffff756e" or "|cff65ebbd")..b.title.."|r") end
                end
                GameTooltip:Show()
            end
        end
    end)
    b:SetScript("OnLeave",UI.clearHelp)
    return b
end
function UI.groupLayout(f,c)
    if f.key=="group" then
        f:SetSize(300,238)
        for _,b in ipairs(f.controls) do b:EnableMouse(not (UI.saved or UI.unlocked)) end
        return
    end
    local w,h,g,n=c.width,c.height,c.gap,c.columns
    f.dpsExtra=f.key=="party" and c.dps and c.dpsWidth+2 or 0
    local stride=w+f.dpsExtra
    local span=(stride+g)*n-g
    local depth=math.ceil(#f.cells/n)*(h+g)-g
    f:SetSize(span,depth)
    f.skin.cfg=c;f.skin:SetSize(span,depth);f.paintedCount=nil
    local base=UI.chromeColor("panel")
    local br,bg,bb=UI.grade(shared.db.hud,base[1],base[2],base[3])
    f.skin.bg:SetTexture(br,bg,bb,UI.minimal(c) and .14 or shared.db.hud.opacity/100)
    trim(f.skin)
    local editMode=UI.saved or UI.unlocked
    if f.leave then
        local b=f.leave
        b:ClearAllPoints()
        -- Keep the button outside the member hit boxes, even at the screen edge.
        if c.y*UIParent:GetHeight()<26*c.scale then
            b:SetPoint("TOPRIGHT",f.skin,"BOTTOMRIGHT",0,-3)
        else b:SetPoint("BOTTOMRIGHT",f.skin,"TOPRIGHT",0,3) end
        b:EnableMouse(not editMode)
        show(b,c.leaveButton)
    end
    local secure=not locked() and RegisterStateDriver and UnregisterStateDriver
    if locked() then UI.pending=true end
    if secure and not editMode then
        f.activeHits=enabled(c)
        if f.activeHits then
            f.anchor=f.anchor or frame(nil)
            f.anchor.cfg=c;f.anchor:SetSize(span,depth);place(f.anchor)
            f.anchor:SetFrameLevel(f:GetFrameLevel()+5)
        end
    end
    for i,row in ipairs(f.cells) do
        local x,y=(i-1)%n*(stride+g),math.floor((i-1)/n)*(h+g)
        if row.dpsBox then
            local d=row.dpsBox
            d:SetSize(c.dpsWidth,h);d:ClearAllPoints();d:SetPoint("TOPLEFT",row,"TOPRIGHT",2,0)
            d.value:SetSize(c.dpsWidth,h>=35 and h-15 or h-3)
            d.label:ClearAllPoints();d.label:SetPoint("BOTTOM",0,3);d.label:SetSize(c.dpsWidth,13)
            panelFont(d.value,c,math.min(14,c.fontSize),true);panelFont(d.label,c,10,false)
            show(d.label,h>=35);show(d,c.dps)
        end
        row:ClearAllPoints();row:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y);row:SetSize(w,h)
        local bar=h-(c.power and 4 or 0)
        row.span=w
        row.mark:SetHeight(h)
        row.mp:ClearAllPoints();row.mp:SetPoint("BOTTOMLEFT");row.mp:SetHeight(3)
        if row.effects then bar=partyLayout(row,c,w,h) end
        row.hp:SetHeight(bar)
        local num=c.values==3 and 0 or math.min(row.span*.57,math.ceil(c.fontSize*(c.current and c.values==1 and 6.1 or 4.4)))
        row.value:ClearAllPoints();row.value:SetPoint("TOPRIGHT",row.span-w-4,0)
        row.value:SetSize(math.max(1,num),bar);row.name:SetSize(row.span-num-10,bar)
        panelFont(row.value,c,c.fontSize,true);panelFont(row.name,c,c.fontSize,true)
        if secure then
            if row.hit and row.hit.driver then UnregisterStateDriver(row.hit,"visibility");row.hit.driver=nil end
            if f.activeHits then
                local b=row.hit or hit(row,f.anchor,f.key);row.hit=b
                if not editMode then
                    b:ClearAllPoints();b:SetPoint("TOPLEFT",f.anchor,"TOPLEFT",x,-y);b:SetSize(stride,h)
                end
                b:Hide()
                RegisterStateDriver(b,"visibility","["..(editMode and "combat," or "").."group:"..f.key..",@"..row.unit..",exists] show; hide")
                b.driver=true
            elseif row.hit then row.hit:Hide() end
        end
    end
end
local samples={"Raven","Kestrel","Flint","Ember","Frost"}
local classes={"SHAMAN","ROGUE","WARRIOR","MAGE","PRIEST"}
local function paint(row,c,i,demo,raid)
    local u=row.unit
    local j=(i-1)%5+1
    local name=demo and samples[j] or UnitName(u) or "..."
    local hp=demo and (950-i*137%860) or UnitHealth(u) or 0
    local max=demo and 1000 or UnitHealthMax(u) or 0
    local pct=clamp(hp/math.max(1,max),0,1)
    local status,tag,cls
    if demo then cls=classes[j];tag=i==1 and "*" or (raid and math.ceil(i/5).." " or "")
    else
        local _,class=UnitClass(u);cls=class
        if UnitIsConnected and not UnitIsConnected(u) then status="Offline"
        elseif UnitIsDeadOrGhost and UnitIsDeadOrGhost(u) then status="Dead" end
        if raid and GetRaidRosterInfo then
            local _,rank,sub=GetRaidRosterInfo(i)
            tag=(rank==2 and "*" or rank==1 and "+" or "")..(sub or "?").." "
        elseif UnitIsPartyLeader and UnitIsPartyLeader(u) then tag="*" end
    end
    local tint=c.classColor and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if status then UI.paint(row.hp,.18,.19,.22,.85)
    elseif pct*100<=c.low then UI.paint(row.hp,.76,.12,.12,.95)
    elseif tint then UI.paint(row.hp,tint.r*.68,tint.g*.68,tint.b*.68,.95)
    else UI.paint(row.hp,.04,.44,.33,.96) end
    row.hp:SetWidth(math.max(1,row.span*(status and 1 or pct)))
    row.name:SetText((c.tags and tag or "")..name)
    local current=number(hp)
    local percent=math.floor(pct*100+.5).."%"
    row.value:SetText(status or (c.values==2 and current or c.current and row.span>=140 and current.." "..percent or percent))
    show(row.value,c.values~=3 or status)
    if c.values==3 then row.name:SetWidth(row.span-10-(status and 55 or 0));row.value:SetWidth(55) end
    show(row.mark,c.target and (demo and i==2 or not demo and UnitIsUnit and UnitIsUnit(u,"target")))
    local mp=c.power and not status and (demo and 100 or UnitPowerMax(u)) or 0
    show(row.mp,mp>0)
    if not raid then
        show(row.powerText,c.resourceText and mp>0)
        partyEffects(row,c,demo,status,GetTime())
    end
    if mp>0 then
        local kind=demo and (j==2 and 3 or j==3 and 1 or 0) or UnitPowerType(u)
        local value=demo and 85-j*8 or UnitPower(u) or 0
        row.mp:SetWidth(math.max(1,row.span*clamp(value/mp,0,1)))
        if not raid then
            local res=resources[kind] or generic
            UI.paint(row.mp,res[2],res[3],res[4],1)
            if c.resourceText then
                local label=value.." / "..mp
                row.powerText:SetText((row.span>=(#label+#res[1]+2)*c.fontSize*.62 and res[1].."  " or "")..label)
            end
        elseif kind==3 then UI.paint(row.mp,1,.82,.16,1)
        elseif kind==1 then UI.paint(row.mp,.95,.25,.16,1)
        else UI.paint(row.mp,.17,.57,1,1) end
    end
end
function UI.drawGroup(f)
    local c,key=f.cfg,f.key
    local p,r=counts()
    local preview=UI.saved and (UI.groupPreview==key or ((UI.peek or UI.sample) and not UI.groupPreviewActive))
    if key=="group" then
        if not (preview or UI.groupOpen and not (UI.saved and UI.groupPreviewActive)) then f:Hide();return end
        show(f.leave,p+r>0 and not preview)
        local friends=f.showFriends and not preview
        if friends and not f.friends then friendList(f) end
        if friends and f.friendsPainted==f.friends and f.page==f.lastFriendPage and p+r==f.lastGroupSize
            and f:IsShown() and GetTime()<f.refreshFriends then return end
        f.friendsPainted=friends and f.friends or nil
        if friends then f.lastFriendPage=f.page;f.lastGroupSize=p+r;f.refreshFriends=GetTime()+.6 end
        f.friendTab.label:SetText(friends and "Roster" or "Friends")
        local demo=preview and p+r==0
        local n=friends and #f.friends or demo and 5 or p+r
        f.title:SetText(friends and shared.mint.."Friends "..n or shared.mint..(r>0 and "Raid" or n>0 and "Party" or "Solo").." "..n.."/"..(r>0 and 40 or 5))
        f.hint:SetText(muted..(friends and "No friends on this character." or "Target a player to invite them."))
        local pages=math.max(1,math.ceil(n/5))
        f.page=math.min(f.page,pages);f.pages:SetText(f.page.." / "..pages)
        show(f.hint,n==0)
        for i,b in ipairs(f.roster) do
            local k=(f.page-1)*5+i
            b.friend=friends and f.friends[k] or nil
            show(b,k<=n)
            if b.friend then
                local a=b.friend
                local state=not a.online and muted.."Offline" or grouped(a.name) and muted.."In group"
                    or (f.sent[a.name] or 0)>GetTime() and gold.."Sent" or shared.mint.."Invite +"
                b.member=nil
                b.label:SetText(a.name.."  "..muted..(a.online and (a.level or "").." "..(a.class or "") or "").."  "..state)
            elseif k<=n then
                local u=token(r>0 and "raid" or "party",k)
                b.member=demo and samples[i] or UnitName(u)
                b.label:SetText((b.member or "...").."   "..muted..(demo and "Preview" or math.floor(100*UnitHealth(u)/math.max(1,UnitHealthMax(u))).."%"))
            end
        end
        UI.previewTag(f,demo or not UI.groupOpen);f:Show();return
    end
    local count=key=="raid" and r or p
    if UI.saved and UI.groupPreviewActive and not preview then f:Hide();return end
    if not preview and (not enabled(c) or count==0) then f:Hide();return end
    local demo=preview and (count==0 or UI.sample)
    if demo then count=#f.cells end
    if f.paintedCount~=count then
        f.skin:SetSize(math.min(count,c.columns)*(c.width+(f.dpsExtra or 0)+c.gap)-c.gap,math.ceil(count/c.columns)*(c.height+c.gap)-c.gap)
        f.paintedCount=count
    end
    UI.previewTag(f,demo or not enabled(c))
    if key=="party" and c.dps then
        local peak=0
        for i=1,count do
            local row=f.cells[i]
            local d=row.dpsBox
            local rate,total,last
            if demo then rate=1160-i*156;total=rate*37
            elseif EchoLedgerPartyDPS then rate,total,last=EchoLedgerPartyDPS(row.unit) end
            if last and not c.dpsLast then rate=nil;total=nil end
            d.rate=rate;d.total=total;d.last=last
            peak=math.max(peak,rate or 0)
        end
        for i=1,count do
            local d=f.cells[i].dpsBox
            local rate=d.rate
            setLabel(d.value,rate and number(rate) or muted.."-")
            setLabel(d.label,demo and gold.."Sample" or rate and d.last and muted.."Last DPS" or shared.mint.."DPS")
            show(d.bar,rate and rate>0)
            if rate and rate>0 then
                d.bar:SetWidth(math.max(1,c.dpsWidth*rate/peak))
                if rate==peak then d.bar:SetTexture(.98,.73,.32,1) else d.bar:SetTexture(.19,.81,.76,1) end
            end
        end
    end
    for i,row in ipairs(f.cells) do
        show(row,i<=count)
        if i<=count then paint(row,c,i,demo,key=="raid") end
    end
    f:Show()
end
end

end)
