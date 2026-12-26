EchoLedgerModule("EditorControls", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local barNames=shared.barNames
local layoutDefaults=shared.layoutDefaults
local cfg=shared.cfg
local frame=shared.frame
local nativeGroups=shared.nativeGroups
local applyLayout=shared.applyLayout
local sections=shared.sections
local mapping=shared.mapping
local valid=shared.valid
local change=shared.change
local restore=shared.restore
local preview=shared.preview
local undo=shared.undo
local fixed=shared.fixed
local control=shared.control

-- Section starts use stable option labels so conditional rows do not shift boundaries.
do
local units={["Health height"]="Bar layout",["Health numbers"]="Values and labels",["Health align"]="Text and alignment",
    ["Target debuffs"]="Target effects",["Rank highlight"]="Threat and rank",Portrait="Unit details"}
local groups={
    Player=units,Target=units,Focus=units,Pet=units,
    Style={["Expiry pulse"]="Motion and layout",["Stats health"]="Bars and buttons"},
    Vitals={["Fill color"]="Bar appearance",Segments="Markers and warnings",["Healing numbers"]="Floating heals",
        ["Heal color"]="Heal details",["Incoming fill"]="Incoming heals"},
    Colors={["Color grade"]="Color grading",["Custom red"]="Custom palette"},
    Presets={["New preset"]="My presets",["Before editing"]="Recovery"},
    Profiles={["Slot 1"]="Saved layouts"},
    Docking={["Free placement"]="Movement and grid"},
    ["Party & raid"]={Columns="Member layout",["Resource bars"]="Health and status",["HP beside %"]="Numbers and bars",["Party buffs"]="Member effects"},
    Nameplates={Width="Size and position",["Bar style"]="Health and text",Level="Rank and markers",
        ["Threat colors"]="Combat feedback",["Cast bar"]="Casts and interrupts",["Buffs / debuffs"]="Effects and preview",["Next after kill"]="Target selection",["Style bundle"]="Frame details",
        ["Target shape"]="Target and danger",["Name spacing"]="Text and casting",["Resource strip"]="Resource bar",["Resource font"]="Resource text"},
    ["Life bar"]={Resource="Indicators"},
    ["Original UI"]={["Hide Player"]="Units and map",["Hide Buffs"]="Combat and bars",["Hide XP and rep"]="Tracking and menus",Replacements="Replacement behavior"},
    Character={["Stats page"]="Stats and layout"},
    Meter={["Compact rows"]="Rows and columns",["Bar color"]="Damage bars",["Heal efficiency"]="Healing"},
    Timers={["Shaman totems"]="Tracked sources",["Proc flashes"]="Tracked sources",["Expiry warning"]="Timing and animation"},
    Debuffs={["My debuffs only"]="Sources",["Enemy level"]="Enemy details",["Buff row"]="Effect rows",
        ["Detail preset"]="Icon layout",["Debuffs first"]="Priority and timers",["Icon crop"]="Icon finish"},
    ["Action bars"]={Buttons="Button layout",["Auto stack"]="Stacking and snap",Source="Action slots",
        ["Key labels"]="Labels and cooldowns",["Icon crop"]="Appearance",Shortcuts="Keys and scripts"},
    Cooldowns={["Ready glow"]="Ready effect"},
    Totems={Spell="Spell and key",["Button size"]="Button layout",["All Call buttons"]="Calls and flyouts"},
    ["Bags & menu"]={["Menu tiles"]="Menu tiles",["Reset positions"]="Visibility and placement",
        ["Copy style"]="Share style",Accent="Colors and text",["Free space"]="Visibility and placement"},
    Inventory={["Item size"]="Size and spacing",Background="Colors and quality",["Free space"]="Filtering and empty slots",Favorites="Favorites and sorting"},
    Minimap={["Clean buttons"]="Map buttons",Shape="Map appearance"},
    Quests={["Rows per page"]="Tracker layout",["Quest mode"]="Quest visibility",Background="Panel and text colors",["Count gradient"]="Progress colors"},
    ["XP and rep"]={["XP segments"]="Fill and colors",["Show text"]="Values and labels"},
    Torment={Compact="Currency strip"},
    Dungeons={["Boss tracker"]="Dungeon objectives"},
    Chat={Background="Colors and text",["Fade messages"]="Visibility",["Channel tabs"]="Channels and names",Width="Window size"},
    Buffs={Position="Placement and growth",["Box width"]="Wrapping and size"},
    ["HUD tools"]={["Layout draft"]="Layout and switching",["HUD check"]="Diagnostics"},
    ["Class UI"]={["Class actions"]="Abilities and keys",["Class preset"]="Class layout"},
    Astral={Portals="Portal tracking",["Tome atlas"]="Farming",Wishlist="Wishlist",["Echo impact"]="Combat history",
        Survival="Run counters",Anvil="Affixes and upgrades",["Spec preview"]="Specializations",Diagnostics="Performance"},
    Looks={Motion="Animation",["Same group"]="Share appearance"},
}
local first={Experimental="Weather",Style="Theme",Presets="Built-in styles",Profiles="Restore layouts",Vitals="Preview",["HUD tools"]="HUD visibility",["Class UI"]="Class previews",
    ["Action bars"]="Active bar",Chat="Messages and links",Inventory="Inventory and items",Nameplates="Unit selection",
    ["Watch list"]="Tracked spells",["Stat order"]="Visible stats",Performance="Diagnostics",Cooldowns="Casting effect",
    Dungeons="Dungeon finder",Looks="Panel style",Buffs="Icons and timers",["Original UI"]="Native elements"}
function UI.settingGroups(items)
    local starts=groups[shared.section]
    if shared.section=="Clean panels" then starts=UI.panelID==2 and units or groups["XP and rep"] end
    local title=first[shared.section] or "General"
    for i,v in ipairs(items) do
        if i>1 then
            title=v.topic or (starts and starts[v.label]) or (v.label=="Center X" and "Position") or
                (v.label=="Cooldown text" and not starts and "Labels and style") or
                (v.label=="Pet frame" and "Related panels") or title
        end
        v.group=title
    end
end

-- Keep scrolling independent of the HUD renderer and the draft transaction.
function UI.buildSettingsList()
    local view=CreateFrame("ScrollFrame",nil,shared.edit)
    shared.edit.list=view
    view:SetSize(478,314);view:SetPoint("TOPLEFT",176,-78)
    local body=CreateFrame("Frame",nil,view)
    body:SetSize(478,314);view:SetScrollChild(body)
    view.body=body;view.offset=0;view.limit=0;view.headers={}
    local rail=CreateFrame("Frame",nil,shared.edit)
    view.rail=rail
    rail:SetSize(12,314);rail:SetPoint("TOPLEFT",654,-78);rail:EnableMouse(true)
    rect(rail,4,0,4,314,.075,.12,.17,1)
    local thumb=rect(rail,3,0,6,25,.29,.69,.76,1)
    thumb:SetDrawLayer("ARTWORK")
    function view:scrollTo(y)
        self.offset=clamp(math.floor(y+.5),0,self.limit)
        self:SetVerticalScroll(self.offset)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPLEFT",3,-math.floor(self.offset*self.travel/math.max(1,self.limit)+.5))
    end
    function view:reveal(i)
        local row=shared.edit.rows[i]
        if row and row.top then self:scrollTo(row.top-27) end
    end
    function view:findLabel(name)
        for i,v in ipairs(shared.edit.items) do if v.label==name then self:reveal(i);return end end
    end
    local function wheel(_,d) view:scrollTo(view.offset-d*50) end
    for _,f in ipairs({view,rail}) do
        f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",wheel)
    end
    local function cursor()
        return rail:GetTop()-select(2,GetCursorPosition())/rail:GetEffectiveScale()
    end
    local function drag()
        view:scrollTo((cursor()-rail.grip)*view.limit/math.max(1,view.travel))
    end
    local function stop() rail:SetScript("OnUpdate",nil) end
    rail:SetScript("OnMouseDown",function(_,key)
        if key~="LeftButton" then return end
        local d=cursor()-view.offset*view.travel/math.max(1,view.limit)
        rail.grip=d>=0 and d<=view.length and d or view.length/2
        drag();rail:SetScript("OnUpdate",drag)
    end)
    rail:SetScript("OnMouseUp",stop);rail:SetScript("OnHide",stop)
    function view:layout(items)
        local y,n,last=0,0,nil
        for i,v in ipairs(items) do
            if last~=v.group then
                n=n+1;last=v.group
                local header=self.headers[n]
                if not header then
                    header=fixed(body,0,0,344,"");self.headers[n]=header
                end
                header:ClearAllPoints();header:SetPoint("TOPLEFT",5,-y-2)
                header:SetText(shared.mint..last);header:Show();y=y+27
            end
            local row=shared.edit.rows[i] or self:newRow(i)
            row.top=y;row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-y)
            y=y+31
        end
        for j=n+1,#self.headers do self.headers[j]:Hide() end
        if shared.section=="Cooldowns" then
            shared.edit.cooldownDemo:ClearAllPoints();shared.edit.cooldownDemo:SetPoint("TOPLEFT",0,-y-4);y=y+78
        end
        body:SetHeight(math.max(y,314))
        self.limit=math.max(y-314,0)
        self.length=math.max(24,math.floor(98596/math.max(y,314)))
        self.travel=314-self.length;thumb:SetHeight(self.length)
        show(self,shared.section~="Home");show(rail,self.limit>0)
        if self.UpdateScrollChildRect then self:UpdateScrollChildRect() end
        self:scrollTo(UI.scrollRequest or (self.section==shared.section and self.offset or 0))
        UI.scrollRequest=nil;self.section=shared.section
    end
end
end

local function buildEditor()
    shared.edit=frame("EchoLedgerOptions")
    shared.edit:SetFrameStrata("DIALOG");shared.edit:SetSize(680,500)
    shared.edit:SetScale(math.min(1,UIParent:GetHeight()/514,UIParent:GetWidth()/694))
    shared.edit:SetPoint("CENTER");shared.edit:EnableMouse(true);shared.edit:RegisterForDrag("LeftButton")
    shared.edit:SetScript("OnDragStart",function() shared.edit:StartMoving() end)
    shared.edit:SetScript("OnDragStop",function() shared.edit:StopMovingOrSizing() end)
    UI.chromeFill(shared.edit,"panel")
    UI.chromeBand(shared.edit,36)
    shared.edit.line=rect(shared.edit,0,0,680,2,.32,.88,.75)
    shared.edit.line:SetDrawLayer("ARTWORK")
    fixed(shared.edit,15,12,110,"ECHO LEDGER")
    shared.edit.live=fixed(shared.edit,135,12,73,"")
    shared.edit.identity=fixed(shared.edit,238,12,264,"","RIGHT")
    function UI.toggleAlign()
        if not valid() then return end
        UI.remember()
        local h=shared.db.hud
        h.freePlacement=not h.freePlacement
        h.linkEdges=false;h.shortcuts.align=false
        if not h.freePlacement then
            h.grid=true
            if h.snap==0 then h.snap=8 end
            if h.edgeSnap==0 then h.edgeSnap=8 end
        end
        shared.render()
    end
    shared.edit.autoAlign=control(shared.edit,520,8,146,"Auto-align",UI.toggleAlign,"Snap only the dragged panel to the grid or nearby edges. Hold Alt to bypass.")
    shared.edit.autoAlign:SetHeight(26)
    rect(shared.edit,14,453,652,1,.12,.19,.23,1)

    shared.edit.nav={}
    for i,name in ipairs(sections) do
        local b=control(shared.edit,16,78,148,name,function() if name=="Bags & menu" then UI.menuPick=nil end;shared.section=name;UI.scrollRequest=0;shared.render() end)
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",9,0);b.label:SetWidth(134);b.label:SetJustifyH("LEFT");shared.edit.nav[name]=b
    end
    UI.buildHome()
    shared.edit.heading=fixed(shared.edit,178,50,360,"")
    shared.edit.looks=control(shared.edit,566,48,100,"Looks",function()
        if shared.section=="Looks" then
            shared.section=UI.lookBack or "Style";UI.scrollRequest=UI.lookOffset or 0
        else
            UI.lookBack=shared.section;UI.lookOffset=shared.edit.list.offset
            local key=mapping[shared.section]
            if shared.section=="Action bars" then key="bar"..(UI.barPick or 1)
            elseif shared.section=="Totems" then key="totem"..(UI.selected or 1)
            elseif shared.section=="Party & raid" then key=UI.groupKey or "party"
            elseif shared.section=="Clean panels" then key=UI.panelID==2 and "pet" or "progress"
            elseif shared.section=="Chat" then key="chat"
            elseif shared.section=="Vitals" then key=({"player","stats","target","focus","pet"})[UI.vitalIndex or 1]
            elseif shared.section=="Bags & menu" and UI.menuPick then key="menu"..UI.menuPick
            elseif shared.section=="Inventory" then key="inventory" end
            for i,entry in ipairs(UI.lookTargets) do if key==entry[1] then UI.lookIndex=i end end
            shared.section="Looks";UI.scrollRequest=0
        end
        shared.render()
    end,"Customize one panel's appearance")
    UI.buildSettingsList()
    shared.edit.looks:ClearAllPoints();shared.edit.looks:SetPoint("TOPLEFT",566,-48)
    -- The backdrop dismisses the dropdown without changing the setting underneath.
    local dismiss=CreateFrame("Button",nil,shared.edit)
    dismiss:SetAllPoints(shared.edit);dismiss:SetFrameLevel(shared.edit:GetFrameLevel()+40);dismiss:Hide()
    local picker=CreateFrame("Frame",nil,shared.edit);shared.edit.picker=picker
    picker:SetFrameLevel(shared.edit:GetFrameLevel()+43);picker:SetClampedToScreen(true)
    picker:EnableMouse(true);picker:EnableMouseWheel(true);picker:Hide()
    UI.chromeFill(picker,"panel")
    picker.options={}
    dismiss:SetScript("OnClick",function() picker:Hide() end)
    picker:SetScript("OnHide",function() dismiss:Hide();picker.current=nil end)
    function picker:scroll(d)
        local v=self.current
        if not v then return end
        self.offset=clamp(self.offset+d,0,math.max(0,#v.choices-9))
        for i,b in ipairs(self.options) do
            local j=i-self.offset
            local visible=j>=1 and j<=9 and i<=#v.choices
            show(b,visible)
            if visible then
                b:ClearAllPoints();b:SetPoint("TOPLEFT",4,-4-(#v.choices>9 and 24 or 0)-(j-1)*25)
            end
        end
        show(self.up,#v.choices>9);show(self.down,#v.choices>9)
        caption(self.up,muted.."^   "..(self.offset+1).." - "..math.min(self.offset+9,#v.choices).." of "..#v.choices)
    end
    picker.up=control(picker,4,3,250,"^",function() picker:scroll(-8) end)
    picker.down=control(picker,4,253,250,"v",function() picker:scroll(8) end)
    picker:SetScript("OnMouseWheel",function(self,d) self:scroll(-d*3) end)
    dismiss:EnableMouseWheel(true);dismiss:SetScript("OnMouseWheel",function() picker:Hide() end)
    function picker:open(v,row)
        if not v.choices or not valid() then return end
        shared.edit.filter:ClearFocus()
        self.current=v
        local n=#v.choices
        self.offset=math.max(0,v.index-5)
        self:SetSize(258,8+math.min(n,9)*25+(n>9 and 48 or 0))
        self:ClearAllPoints()
        if row.top-shared.edit.list.offset>155 then self:SetPoint("BOTTOMRIGHT",row.pick,"TOPRIGHT",0,2)
        else self:SetPoint("TOPRIGHT",row.pick,"BOTTOMRIGHT",0,-2) end
        for i,value in ipairs(v.choices) do
            local choice=self.options[i]
            if not choice then
                choice=control(self,0,0,250,"",function()
                    local entry=self.current
                    if valid() and entry and self:IsShown() then
                        self:Hide();dismiss:Hide()
                        if i~=entry.index then entry.fn(i-entry.index) end
                    end
                end)
                self.options[i]=choice;choice.keepColor=true
                choice.label:ClearAllPoints();choice.label:SetPoint("LEFT",9,0)
                choice.label:SetWidth(232);choice.label:SetJustifyH("LEFT")
            end
            caption(choice,(v.index==i and "> " or "  ")..value,v.label,value)
            UI.chrome(choice.bg,i==v.index and "selected" or "control")
        end
        self:scroll(0);dismiss:Show();self:Show()
    end
    shared.edit.rows={}
    function shared.edit.list:newRow(i)
        local row=CreateFrame("Frame",nil,self.body);row:SetSize(478,29)
        UI.chromeFill(row,i%2==0 and "alt" or "row")
        row.name=fixed(row,10,5,202,"")
        row.dec=control(row,216,3,30,"-",function() row.fn(-1) end,"Previous / decrease")
        row.inc=control(row,444,3,30,"+",function() row.fn(1) end,"Next / increase")
        row.value=control(row,250,3,190,"",function(_,mouse)
            local v=row.option
            if v.choices then picker:open(v,row)
            elseif mouse=="RightButton" then
                if not v.action then row.fn(-1) end
            else row.fn(row.center and 0 or 1) end
        end)
        row.value:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row.track=rect(row.value,219,5,28,12,.1,.2,.3)
        row.track:SetDrawLayer("ARTWORK")
        row.knob=rect(row.value,221,7,10,8,1,1,1)
        row.knob:SetDrawLayer("OVERLAY")
        row.pick=control(row,444,3,30,"v",function() picker:open(row.option,row) end,"Choose from list")
        row.found=rect(row,0,2,3,25,.95,.72,.28,1);row.found:SetDrawLayer("ARTWORK");row.found:Hide()
        shared.edit.rows[i]=row
        return row
    end
    local demo=CreateFrame("Frame",nil,shared.edit.list.body)
    shared.edit.cooldownDemo=demo
    fixed(demo,260,5,85,gold.."PREVIEW","CENTER")
    demo:SetSize(478,74)
    fill(demo,.045,.086,.125,1)
    local sample=CreateFrame("Frame",nil,demo)
    sample:SetSize(50,50);sample:SetPoint("TOPLEFT",17,-15)
    demo.sample=sample
    sample.icon=fill(sample,1,1,1)
    sample.icon:SetTexture((select(3,GetSpellInfo(UI.classSpec[2]))))
    local status=fixed(demo,86,17,158,"")
    rect(demo,86,46,158,5,.02,.03,.05)
    local bar=rect(demo,86,46,1,5,.3,.85,.77);bar:SetDrawLayer("ARTWORK")
    local function restart() demo.start=GetTime() end
    control(demo,262,28,84,"Replay",restart,"Test without casting a spell")
    demo:SetScript("OnShow",restart)
    demo:SetScript("OnUpdate",function()
        local now=GetTime()
        local fx=shared.db.hud.cooldownFx
        local left=math.max(0,3-(now-(demo.start or now))%(3.8+fx.length/1000))
        UI.cooldownIcon(sample,now,left,3,nil,nil,nil,"sample")
        local tint=palette[fx.color]
        bar:SetWidth(math.max(1,158*(1-left/3)))
        bar:SetTexture(tint[3],tint[4],tint[5],1)
        local label=left>0 and ("Cooling down  %.1fs"):format(left) or tint[2].."Ready"
        if label~=demo.caption then status:SetText(label);demo.caption=label end
    end)
    demo:Hide()
    shared.edit.note=fixed(shared.edit,177,397,487,"")
    shared.edit.hiddenPreview=control(shared.edit,132,463,114,"Show hidden",function()
        if valid() then UI.peek=not UI.peek;applyLayout();shared.render() end
    end,"Preview hidden panels without enabling them")
    shared.edit.status=fixed(shared.edit,482,423,182,"","RIGHT")
    local filter=CreateFrame("EditBox",nil,shared.edit);shared.edit.filter=filter
    filter:SetSize(250,26);filter:SetPoint("TOPLEFT",176,-419)
    filter:SetFontObject(GameFontHighlight);filter:SetAutoFocus(false)
    filter:SetMaxLetters(32);filter:SetTextInsets(7,4,0,0);UI.chromeFill(filter,"field")
    filter.hint=fixed(filter,7,4,230,muted.."Find setting or group")
    shared.edit.clearFilter=control(shared.edit,430,421,32,"X",function()
        filter:SetText("");filter:ClearFocus()
    end,"Clear setting search")
    local function jump(advance)
        if not valid() or filter.busy then return end
        local query=(filter:GetText() or ""):lower():match("^%s*(.-)%s*$")
        show(filter.hint,query=="")
        filter.found=nil
        local items=shared.edit.items or {}
        if query~="" then
            local start=advance and (filter.index or 0) or 0
            for _,field in ipairs({"label","group"}) do
                for i=1,#items do
                    local j=(start+i-1)%#items+1
                    if items[j][field]:lower():find(query,1,true) then filter.found=j;break end
                end
                if filter.found then break end
            end
        end
        filter.index=filter.found
        if filter.found then shared.edit.list:reveal(filter.found) end
        for i,row in ipairs(shared.edit.rows) do show(row.found,i==filter.found) end
        shared.edit.status:SetText(query~="" and (filter.found and gold.."Enter for next" or muted.."No match") or muted.."Click HUD to edit")
    end
    filter:SetScript("OnTextChanged",function() jump(false) end)
    filter:SetScript("OnEnterPressed",function() jump(true) end)
    filter:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
    shared.edit.preview=control(shared.edit,14,463,114,"Preview",preview,"Toggle sample data")
    shared.edit.undo=control(shared.edit,260,463,75,"Undo",undo)
    shared.edit.reset=control(shared.edit,339,463,92,"Defaults",function() restore(layoutDefaults()) end,"Preview default layout")
    shared.edit.cancel=control(shared.edit,464,463,92,"Cancel",function() shared.close(false) end)
    shared.edit.apply=control(shared.edit,560,463,106,"|cff76ebceApply",function() shared.close(true) end)
    for _,b in ipairs({shared.edit.preview,shared.edit.hiddenPreview,shared.edit.undo,shared.edit.reset,shared.edit.cancel}) do
        UI.chrome(b.bg,"row")
    end
    UI.chrome(shared.edit.apply.bg,"selected")
    local presetName=CreateFrame("EditBox",nil,shared.edit.list.body)
    shared.edit.presetName=presetName
    presetName:SetAutoFocus(false);presetName:SetFontObject(GameFontHighlight)
    presetName:SetMaxLetters(24);presetName:SetTextInsets(6,6,0,0)
    presetName:SetSize(196,22)
    UI.chromeFill(presetName,"field");presetName:Hide()
    presetName:SetScript("OnEnterPressed",function(...) UI.editorCall(UI.saveName,...) end)
    presetName:SetScript("OnEscapePressed",function() shared.render() end)
    shared.edit.entry=CreateFrame("EditBox",nil,shared.edit.list.body)
    local input=shared.edit.entry
    input:SetAutoFocus(false);input:SetSize(128,22);input:SetFontObject(GameFontHighlight)
    input:SetNumeric(true);input:SetMaxLetters(7);input:SetTextInsets(5,5,0,0)
    UI.chromeFill(input,"field");input:Hide()
    input:SetScript("OnEscapePressed",function(self) self:ClearFocus();self:Hide() end)
    input:SetScript("OnEnterPressed",function(self)
        local id=tonumber(self:GetText()) or 0
        if id>0 and not GetSpellInfo(id) then shared.edit.note:SetText("|cffff937aUnknown spell ID");return end
        self:ClearFocus();self:Hide()
        UI.editorCall(change,function() shared.db.hud.watch[self.index]=id end)
    end)
    shared.edit:Hide()
end


function UI.openScript(msg)
    local n,i=msg:match("^%s*%S+%s+(%d+)%s+(%d+)")
    n=tonumber(n);i=tonumber(i)
    if not n or n<1 or n>6 or not i or i<1 or i>cfg("bar"..n).count then
        say("Use /ledger button <bar> <slot>, for example /ledger button 2 3.");return
    end
    UI.barPick=n;UI.keyPick=i;UI.openPage("Action bars");UI.editorCall(UI.editScript,"bar"..n,i);return
end
function UI.editScript(key,index)
    if not valid() then return end
    local c=cfg(key)
    local box=shared.edit.scriptBox
    if not box then
        box=CreateFrame("Frame",nil,shared.edit);shared.edit.scriptBox=box
        box:SetAllPoints(shared.edit);box:SetFrameLevel(shared.edit:GetFrameLevel()+50);box:EnableMouse(true)
        UI.chromeFill(box,"panel");rect(box,0,0,498,3,.32,.88,.75)
        box.header=text(box,16,10,470)
        text(box,16,40,130):SetText(muted.."Label")
        text(box,155,40,330):SetText(muted.."Icon • spell name or texture (optional)")
        text(box,16,99,460):SetText(muted.."Native macro • up to 255 bytes")
        local function field(x,y,w,h,n,multi)
            local input=CreateFrame("EditBox",nil,box)
            input:SetAutoFocus(false);input:SetSize(w,h);input:SetPoint("TOPLEFT",x,-y)
            input:SetFontObject(GameFontHighlight);input:SetMaxLetters(n);input:SetTextInsets(7,7,4,4)
            if multi then
                input:SetMultiLine(true);input:SetJustifyV("TOP")
            end
            UI.chromeFill(input,"field")
            input:SetScript("OnEscapePressed",function() box:Hide() end)
            return input
        end
        box.label=field(16,60,130,27,12)
        box.icon=field(155,60,327,27,70)
        box.body=field(16,121,466,138,255,true)
        box.label:SetScript("OnEnterPressed",function() box.icon:SetFocus() end)
        box.icon:SetScript("OnEnterPressed",function() box.body:SetFocus() end)
        box.note=text(box,16,267,466)
        text(box,16,290,470):SetText(muted.."Only use scripts you trust. WoW combat rules apply.")
        text(box,16,311,470):SetText(muted.."Use /cast, /use, /run or /script. No commands run in preview.")
        local function finish(value)
            if not valid() then return end
            local row=cfg(box.key)
            box:Hide()
            change(function()
                row.scripts=row.scripts or {}
                row.scripts[box.index]=value
            end)
        end
        box.clear=control(box,16,343,148,"Restore slot",function() finish(nil) end)
        box.cancel=control(box,244,343,98,"Cancel",function() box:Hide() end)
        box.save=control(box,349,343,133,"Use button",function()
            local body=box.body:GetText():gsub("\r\n?","\n"):match("^%s*(.-)%s*$")
            if #body>255 or not body:find("/") then box.note:SetText(gold.."Enter a slash command within 255 bytes.");return end
            for line in body:gmatch("[^\n]+") do
                if line:find("%S") and not line:match("^%s*[/#]") then
                    box.note:SetText(gold.."Start each command with / and each directive with #.");return
                end
            end
            local label=box.label:GetText():gsub("|",""):match("^%s*(.-)%s*$")
            finish({label=label~="" and label or "M"..box.index,icon=box.icon:GetText(),body=body})
        end)
        box:SetScript("OnHide",function() box.label:ClearFocus();box.icon:ClearFocus();box.body:ClearFocus() end)
    end
    local def=c.scripts and c.scripts[index]
    box.key=key;box.index=index
    box.header:SetText(shared.mint.."CUSTOM BUTTON   |r"..barNames[tonumber(key:sub(4))].."  /  Slot "..index)
    box.label:SetText(def and def.label or "")
    box.icon:SetText(def and def.icon or "")
    box.body:SetText(def and def.body or "")
    box.note:SetText(shared.mint.."Click Use button, then Apply. Restore slot removes this macro.")
    shared.edit.filter:ClearFocus();box:Show();box.body:SetFocus()
end

-- Stage a complete HUD on a 1600 x 960 canvas. Keep styles, binds, custom
-- scripts, spells and inventory rules. Only Apply commits this placement.
function UI.putAll()
    if not valid() then return end
    change(function()
        UI.undo[#UI.undo].beforeAll={sample=UI.sample,peek=UI.peek}
        local h=shared.db.hud
        local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
        local z=math.min(1,sw/1600,sh/960)
        local function put(c,x,y,scale)
            c.x=x/1600;c.y=y/960;c.scale=z*(scale or 1)
            c.hidden=false;c.combat=false
        end
        h.replace=true;h.barsOnly=false;h.rack=true
        for _,g in ipairs(nativeGroups) do h.original[g[1]]=true end
        h.dockLinks={};h.dockOff={}
        put(shared.db.meter,187,12);put(shared.db.stats,187,285)
        shared.db.meter.mini=false;shared.db.stats.mini=false
        shared.db.meter.width=346;shared.db.meter.height=250;shared.db.stats.width=274
        put(h.chat,222,730,.94);h.chat.width=444;h.chat.height=226
        h.chat.enabled=true;h.chat.hideOld=true;h.chat.ghost=nil
        h.shortcuts.enabled=true;h.shortcuts.muted={};h.shortcuts.offsets={}
        h.shortcuts.scale=z*.87;h.shortcuts.columns=5
        h.inventory.enabled=true
        put(h.map,1490,12);h.map.size=164
        put(h.run,1490,190);h.run.dock=true
        put(h.quests,1330,375,.87);h.quests.dock=false;h.quests.width=260
        h.quests.rows=8;h.quests.hideEmpty=false
        h.dungeons.tracker.enabled=true;h.dungeons.tracker.questSlot=true
        put(h.group,1190,12,.87);put(h.party,456,12,.8);put(h.raid,790,12,.82)
        h.party.mode=1;h.raid.mode=1;h.party.replace=true
        h.party.width=188;h.party.columns=1;h.raid.width=126;h.raid.columns=4
        put(h.player,520,560);put(h.target,1080,560)
        put(h.pet,455,313,.9);put(h.focus,1150,313,.9)
        for _,k in ipairs({"player","target","pet","focus"}) do
            h[k].width=226;h[k].cast=true;h[k].power=true
        end
        put(h.life,371,570,.8);h.life.length=126
        put(h.classHUD,480,425);h.classHUD.width=264;h.classHUD.mode=2
        h.classHUD.auraMode=2
        put(h.petCommands,459,655,.9);h.petCommands.mode=2;h.petCommands.columns=10
        put(h.formCommands,1150,650,.9);h.formCommands.mode=2;h.formCommands.columns=6
        put(h.progress,800,575,.9);h.progress.dock=false
        put(h.alerts,800,510);h.alerts.flow=1;h.alerts.buffs=true
        put(h.plates,800,340);h.plates.clean=true;h.plates.attach=true
        h.nameplates.enabled=true
        h.auraStyle.position={right=.835,top=.27}
        for i=1,6 do
            local bar=h.deck["bar"..i]
            bar.hidden=false;bar.flow=true;bar.combat=false;bar.scale=z
            bar.pins={};bar.showEmpty=true;bar.count=12
            local vertical=i==4 or i==5
            bar.columns=vertical and 1 or 12;bar.size=vertical and 28 or 34
            bar.gap=2
            if shared.shaman then
                local t=h["totem"..i]
                t.hidden=false;t.rackMoved=false;t.scale=z*.9
            end
        end
        UI.sample=true;UI.peek=true
    end)
end

shared.buildEditor=buildEditor
end)
