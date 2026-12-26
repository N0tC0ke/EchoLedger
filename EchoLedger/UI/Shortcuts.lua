EchoLedgerModule("Shortcuts", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local copy=shared.copy
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked

local shortcuts={
    {"CharacterMicroButton","Character","INV_Chest_Chain_05"},
    {"SpellbookMicroButton","Spellbook","INV_Misc_Book_09"},
    {"TalentMicroButton","Talents","Ability_Marksmanship"},
    {"AchievementMicroButton","Achievements","Achievement_General"},
    {"QuestLogMicroButton","Quests","INV_Misc_Note_06"},
    {"SocialsMicroButton","Social","INV_Misc_GroupLooking"},
    {"EchoJournalMicroButton","Echo journal","Spell_Arcane_Arcane01"},
    {"LFDMicroButton","Group finder","INV_Misc_Eye_01"},
    {"ToolbeltMicroButton","Toolbelt","INV_Misc_Wrench_01"},
    {"MainMenuMicroButton","Game menu","INV_Gizmo_02"},
    {"HelpMicroButton","Help","INV_Misc_QuestionMark"},
    {"MainMenuBarBackpackButton","Inventory","INV_Misc_Bag_08"},
    {"EchoLedgerGroupShortcut","Party & Raid","INV_BannerPVP_01"},
    {"EchoLedgerAstralShortcut","Astral","Spell_Arcane_PortalDalaran"}
}
UI.shortcuts=shortcuts
for i,s in ipairs(shortcuts) do table.insert(UI.lookTargets,{"menu"..i,s[2],"Menu"}) end
-- Each override inherits the remaining menu settings, even after a preset change.
function UI.tileOptions(c,i)
    return setmetatable({},{
        __index=function(_,k)
            local opt=c.items[i]
            if opt and opt[k]~=nil then return opt[k] end
            return c[k]
        end,
        __newindex=function(_,k,v)
            c.items[i]=c.items[i] or {};c.items[i][k]=v
        end
    })
end
function UI.readTileStyle(h,i)
    local opt=UI.tileOptions(h.shortcuts,i)
    local v={source=i,look=copy(h.surfaces["menu"..i]),fields={}}
    for _,k in ipairs({"style","size","scale","width","textHeight","labelSize","accent","textColor",
        "colored","opacity","typeface","outline","stripe","crop"}) do v.fields[k]=opt[k] end
    return v
end
function UI.writeTileStyle(h,i,v)
    local opt=UI.tileOptions(h.shortcuts,i)
    for k,value in pairs(v.fields) do opt[k]=value end
    h.surfaces["menu"..i]=copy(v.look)
end
local tiles={}
local captions={"Character","Spells","Talents","Feats","Quests","Social","Echoes","Dungeons","Tools","Menu","Help","Bags","Party","Astral"}
local function nativeCharacter()
    if ToggleCharacter then ToggleCharacter("PaperDollFrame")
    elseif CharacterFrame then
        if CharacterFrame:IsShown() then HideUIPanel(CharacterFrame) else ShowUIPanel(CharacterFrame) end
    end
end
-- Keep the native paper doll intact for equipment sets, skills and other
-- client-specific tabs. The custom sheet owns only its own frames.
function UI.textTint(index,fallback)
    local p=palette[(index or 1)-1]
    return p and p[2] or fallback
end
function UI.sheetStyle(f,c)
    local bg=({{.017,.031,.052},{.062,.026,.097},{.016,.068,.064},{.035,.035,.038},{.085,.045,.02},{.02,.067,.095},{.095,.019,.036}})[c.skin]
    local tone=palette[c.accent-1] or palette[shared.db.hud.accent]
    UI.motionHost(f,"windows",f.bg)
    if not UI.skinPanel(f,c.opacity/100) then f.bg:SetTexture(bg[1],bg[2],bg[3],c.opacity/100) end
    f.edge:SetTexture(tone[3],tone[4],tone[5]);f.edge:SetWidth(c.width)
    if not f.sizing then
        f:SetSize(c.width,c.height)
        f:SetScale(math.min(c.scale/100,(UIParent:GetWidth()-20)/c.width,(UIParent:GetHeight()-20)/c.height))
    end
    return tone
end
function UI.sheetResize(f,key,w,h,paint)
    f:SetResizable(true)
    if f.SetMinResize then f:SetMinResize(w,h) end
    if f.SetMaxResize then f:SetMaxResize(1100,860) end
    local function save()
        local c=shared.db.hud[key]
        c.width=clamp(math.floor(f:GetWidth()+.5),w,1100)
        c.height=clamp(math.floor(f:GetHeight()+.5),h,860)
    end
    UI.resizeEdges(f,function(dir)
        if key=="spellbook" and locked() then return end
        UI.remember();f.sizing=dir;f:StartSizing(dir)
    end,function()
        if key=="spellbook" and locked() then return end
        f:StopMovingOrSizing();save();f.sizing=nil;paint(true)
    end)
    f:SetScript("OnSizeChanged",function()
        if f.sizing and not (key=="spellbook" and locked()) then
            local now=GetTime()
            if now>=(f.resizeAt or 0) then f.resizeAt=now+.04;save();paint(true) end
        end
    end)
end
-- Model scenes and secure spell cells can draw over sibling windows at HIGH strata.
function UI.switchSheet(keepJournal)
    if EchoLedgerRecords then EchoLedgerRecords:Hide() end
    if not keepJournal and CollectionsJournal and CollectionsJournal:IsShown() and shared.db.hud.collections.enabled and not locked() then
        if HideUIPanel then HideUIPanel(CollectionsJournal) else CollectionsJournal:Hide() end
    end
    if EchoLedgerCharacterSheet and EchoLedgerCharacterSheet:IsShown() then EchoLedgerCharacterSheet:Hide() end
    if EchoLedgerSpellbook and EchoLedgerSpellbook:IsShown() and not locked() then EchoLedgerSpellbook:Hide() end
    UI.hideTrees()
end
function UI.initRecords()
    local f,draw,load,choose
    local tabs={"Skills","Achievements","Statistics"}
    local function original(tab)
        if f then f:Hide() end
        if tab==1 then
            if ToggleCharacter then ToggleCharacter("SkillFrame") end
        elseif ToggleAchievementFrame then ToggleAchievementFrame()
        elseif AchievementMicroButton then AchievementMicroButton:Click() end
    end
    local function control(parent,name,x,y,w,fn)
        local b=button(parent,x,y,w,fn);b.bg=UI.chromeFill(b,"control");caption(b,name)
        return b
    end
    local function add(g,name,value,done,ratio,desc,icon)
        if not name then return end
        local rows=g.rows
        rows[#rows+1]={name=name,value=value,done=done,ratio=ratio,desc=desc,icon=icon}
    end
    local function group(name,index)
        local groups=f.groups
        groups[#groups+1]={name=name,index=index,rows={}}
    end
    local function achievement(g,id,name,points,done,month,day,year,desc,flags,icon)
        if not id then return end
        if f.tab==3 then
            add(g,name,GetStatistic(id) or "-",false,nil,desc,icon)
        else
            local date=done and month and day and year and (month.."/"..day.."/"..year) or ""
            add(g,name,(points or 0).." pts",done,done and 1 or 0,(done and "Earned "..date.."   " or "")..(desc or ""),icon)
        end
    end
    local function skills()
        for i=1,GetNumSkillLines() do
            local name,header,expanded,rank,_,mod,max,_,_,_,_,_,desc=GetSkillLineInfo(i)
            if header then
                group((expanded and "" or "+ ")..(name or "Skills"),not expanded and i or nil)
            elseif name then
                if #f.groups==0 then group("Skills") end
                local ranked=max and max>1
                local value=ranked and (rank.." / "..max) or "Learned"
                if mod and mod>0 then value=value.." +"..mod end
                add(f.groups[#f.groups],name,value,ranked and rank>=max,ranked and rank/max or nil,desc)
            end
        end
    end
    local function categories()
        local stats=f.tab==3
        if not stats and GetLatestCompletedAchievements then
            group("Recent")
            for _,id in ipairs({GetLatestCompletedAchievements()}) do achievement(f.groups[#f.groups],GetAchievementInfo(id)) end
        end
        local ids=stats and GetStatisticsCategoryList() or GetCategoryList()
        for _,id in ipairs(ids or {}) do
            local name=GetCategoryInfo(id)
            local total,earned=GetCategoryNumAchievements(id)
            if name and total and total>0 then
                group(name)
                local g=f.groups[#f.groups];g.id=id;g.total=total;g.earned=not stats and earned or nil
            end
        end
    end
    draw=function()
        local g=f.groups[f.group]
        if g and g.id and not g.loaded then
            -- Only read the selected category. Never enumerate all achievements per frame.
            for i=1,g.total do achievement(g,GetAchievementInfo(g.id,i)) end
            g.loaded=true
        end
        local items={}
        local q=(f.search:GetText() or ""):lower()
        for _,r in ipairs(g and g.rows or {}) do
            if (not f.only or r.done) and (q=="" or r.name:lower():find(q,1,true)) then items[#items+1]=r end
        end
        local pages=math.max(1,math.ceil(#items/9))
        f.page=clamp(f.page,1,pages)
        f.subtitle:SetText(g and shared.mint..g.name..(g.earned and muted.."   "..g.earned.." / "..g.total.." earned" or "") or muted.."No data available")
        f.count:SetText(muted..#items.." entries    "..f.page.." / "..pages)
        for i,b in ipairs(f.tabs) do
            caption(b,(i==f.tab and shared.mint or muted)..tabs[i]);show(b.line,i==f.tab)
        end
        show(f.filter,f.tab==2);caption(f.filter,f.only and shared.mint.."Earned" or "All")
        f.offset=clamp(f.offset,0,math.max(0,#f.groups-14))
        for i,b in ipairs(f.rail) do
            local k=i+f.offset;local row=f.groups[k];show(b,row)
            if row then
                b.index=k;caption(b,(k==f.group and shared.mint or muted)..row.name)
                UI.chrome(b.bg,k==f.group and "selected" or "control")
            end
        end
        for i,b in ipairs(f.rows) do
            local r=items[(f.page-1)*9+i];b.item=r;show(b,r)
            if r then
                local color=r.done and gold or "|cffe0efff"
                b.name:SetText(color..r.name);b.value:SetText((r.done and gold or shared.mint)..r.value)
                b.desc:SetText(muted..(r.desc or ""))
                show(b.bar,r.ratio and r.ratio>0)
                if r.ratio then
                    b.bar:SetWidth(math.max(1,540*math.min(1,r.ratio)))
                    b.bar:SetTexture(r.done and 1 or .24,r.done and .74 or .86,.52,1)
                end
                b.icon:SetTexture(r.icon or (f.tab==1 and "Interface\\Icons\\INV_Misc_Book_09" or "Interface\\Icons\\Achievement_General"))
            end
        end
    end
    load=function(tab,keep)
        f.groups={};f.tab=tab
        if not keep then f.offset=0;f.page=1;f.group=1;f.only=false;f.search:SetText("") end
        if tab==1 then skills() else categories() end
        f.group=clamp(f.group,1,math.max(1,#f.groups))
        f.points:SetText(tab==1 and shared.mint.."Training" or gold..(GetTotalAchievementPoints and GetTotalAchievementPoints() or "-").." pts")
        draw()
    end
    choose=function(tab)
        if tab==1 and not (GetNumSkillLines and GetSkillLineInfo) or
            tab~=1 and not (GetCategoryInfo and GetCategoryNumAchievements and GetAchievementInfo and GetCategoryList) or
            tab==3 and not (GetStatisticsCategoryList and GetStatistic) then original(tab);return end
        load(tab);f:Show()
    end
    local function create()
        f=CreateFrame("Frame","EchoLedgerRecords",UIParent);f:Hide()
        f:SetFrameStrata("DIALOG");f:SetSize(790,526);f:SetPoint("CENTER");f:SetClampedToScreen(true)
        f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function(self) self:StartMoving() end)
        f:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        UI.chromeFill(f,"panel");UI.chromeBand(f,0,"accent")
        f.tabs={};f.rail={};f.rows={}
        for i,name in ipairs(tabs) do
            local b=control(f,name,12+(i-1)*132,11,128,function() choose(i) end)
            b.line=rect(b,0,21,128,2,.34,.92,.78);f.tabs[i]=b
        end
        f.points=text(f,420,14,120)
        control(f,"Original",654,11,88,function() original(f.tab) end)
        control(f,"X",748,11,28,function() f:Hide() end)
        f.subtitle=text(f,227,49,330);f.count=text(f,380,495,240,"CENTER")
        f.filter=control(f,"All",682,46,94,function() f.only=not f.only;f.page=1;draw() end)
        local search=CreateFrame("EditBox",nil,f);f.search=search;search:SetAutoFocus(false)
        search:SetPoint("TOPLEFT",12,-45);search:SetSize(198,25);search:SetFontObject(GameFontHighlightSmall)
        UI.chromeFill(search,"field")
        local hint=text(f,19,49,188);hint:SetText(muted.."Filter this category")
        search:SetScript("OnTextChanged",function(self)
            show(hint,(self:GetText() or "")=="");f.page=1;if f.groups then draw() end
        end)
        search:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
        search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        f:SetScript("OnHide",function() search:ClearFocus() end)
        for i=1,14 do
            f.rail[i]=control(f,"",12,80+(i-1)*29,198,function(self)
                f.group=self.index;f.page=1;f.search:SetText("")
                local line=f.groups[f.group].index
                if line and ExpandSkillHeader then ExpandSkillHeader(line);load(1,true) else draw() end
            end)
        end
        for i=1,9 do
            local b=CreateFrame("Frame",nil,f);f.rows[i]=b
            b:SetPoint("TOPLEFT",225,-78-(i-1)*46);b:SetSize(551,43);UI.chromeFill(b,"row")
            b.icon=rect(b,5,4,34,34,1,1,1);b.icon:SetDrawLayer("ARTWORK")
            b.name=text(b,49,3,358);b.desc=text(b,49,21,496);b.value=text(b,403,4,139,"RIGHT")
            b.bar=rect(b,5,40,1,2,.3,.85,.82);b.bar:SetDrawLayer("ARTWORK")
            b:EnableMouse(true)
            b:SetScript("OnEnter",function(self)
                local r=self.item
                if not r then return end
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(r.name)
                GameTooltip:AddLine(r.value,.4,1,.86)
                if r.desc then GameTooltip:AddLine(r.desc,.9,.94,1,true) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave",UI.clearHelp)
        end
        control(f,"Up",12,493,96,function() f.offset=f.offset-14;draw() end)
        control(f,"Down",114,493,96,function() f.offset=f.offset+14;draw() end)
        control(f,"<",225,493,56,function() f.page=f.page-1;draw() end)
        control(f,">",720,493,56,function() f.page=f.page+1;draw() end)
        f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) f.page=f.page-d;draw() end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerRecords") end
        f:RegisterEvent("SKILL_LINES_CHANGED");f:RegisterEvent("ACHIEVEMENT_EARNED")
        f:SetScript("OnEvent",function(self,event)
            if self:IsShown() and (self.tab==1)==(event=="SKILL_LINES_CHANGED") then load(self.tab,true) end
        end)
    end
    local keys={}
    function UI.bindRecords(enabled)
        if not GetBindingKey or not SetOverrideBindingClick or not ClearOverrideBindings then return end
        for i,action in ipairs({"TOGGLESKILLFRAME","TOGGLEACHIEVEMENT"}) do
            local name="EchoLedgerRecordKey"..i
            local b=keys[i]
            if not b then
                b=CreateFrame("Button",name,UIParent);keys[i]=b
                b:SetScript("OnClick",function() UI.records(i) end)
            end
            local active=enabled and (i~=1 or shared.db.customWindows==true)
            local bindings={GetBindingKey(action)}
            local stamp=tostring(active)..table.concat(bindings,",")
            if b.stamp~=stamp then
                b.stamp=stamp
                if b.bound then ClearOverrideBindings(b);b.bound=nil end
                if active then
                    for _,key in ipairs(bindings) do
                        if not GetBindingAction or GetBindingAction(key,true)==action then
                            SetOverrideBindingClick(b,false,key,name,"LeftButton");b.bound=true
                        end
                    end
                end
            end
        end
    end
    function UI.records(tab,mouse)
        if mouse=="RightButton" or (tab==1 and not shared.db.customWindows) then original(tab);return end
        if f and f:IsShown() and f.tab==tab then f:Hide();return end
        UI.switchSheet()
        if not f then create() end
        f:SetScale(math.min(1,(UIParent:GetWidth()-20)/790,(UIParent:GetHeight()-20)/526))
        choose(tab)
    end
end
UI.initRecords()

shared.shortcuts=shortcuts
shared.tiles=tiles
shared.captions=captions
shared.nativeCharacter=nativeCharacter
end)
