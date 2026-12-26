EchoLedgerModule("Settings", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local copy=shared.copy
local snapshot=shared.snapshot
local palette=shared.palette
local themes=shared.themes
local clamp=shared.clamp
local locked=shared.locked
local labels=shared.labels
local barNames=shared.barNames
local customBar=shared.customBar
local layoutDefaults=shared.layoutDefaults
local cfg=shared.cfg
local frame=shared.frame
local totemIDs=shared.totemIDs
local bindingOptions=shared.bindingOptions
local replacement=shared.replacement
local replacing=shared.replacing
local autoDock=shared.autoDock
local updateWidgets=shared.updateWidgets
local nativeGroups=shared.nativeGroups
local nativeLayout=shared.nativeLayout
local mapping=shared.mapping
local valid=shared.valid
local change=shared.change
local restore=shared.restore

function EchoLedgerBeforeSwitch()
    if UI.saved then
        if #UI.undo>0 or UI.bindingMode then
            shared.edit.note:SetText(gold.."Apply or cancel before switching.")
            say("Apply or cancel the draft before switching.")
            return false
        end
        shared.close(false)
    end
    return true
end
-- On-demand only. Report through an independent frame even if all chat is hidden.
function UI.checkHUD()
    if UI.betaHidden and not locked() then nativeLayout(shared.db.hud) end
    local f=UI.hudReport
    if not f then
        f=frame("EchoLedgerHUDCheck");UI.hudReport=f
        f:SetFrameStrata("FULLSCREEN_DIALOG");f:SetSize(390,85)
        f:SetPoint("TOP",UIParent,"TOP",0,-70)
        f:EnableMouse(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",function(self) self:StartMoving() end)
        f:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        fill(f,.026,.043,.066,.99);rect(f,0,0,390,2,.29,.88,.78,1)
        text(f,10,7,210):SetText(shared.mint.."HUD CHECK")
        caption(button(f,38,5,85,UI.checkHUD,true),"Recheck")
        caption(button(f,6,5,26,function() f:Hide() end,true),"X")
        f.summary=text(f,10,32,370)
        f.rows={}
    end
    local s=UI.betaStatus()
    f.summary:SetText(UI.betaHidden and (s.native.." native targets   "..s.ledger.." active Ledger panels") or "Native HUD hiding is off.")
    local issues=s.issues
    if #issues==0 then
        issues[1]=not UI.betaHidden and "Enable Hide native HUD in HUD tools to check." or
            locked() and "In combat. Recheck after combat." or shared.mint.."No conflicts found on checked frames."
    end
    local n=math.min(10,#issues)
    for i=1,n do
        f.rows[i]=f.rows[i] or text(f,10,54+(i-1)*18,370)
        f.rows[i]:SetText(i==10 and #issues>10 and ("+"..(#issues-9).." more") or issues[i]);f.rows[i]:Show()
    end
    for i=n+1,#f.rows do f.rows[i]:Hide() end
    f:SetHeight(64+n*18);f:Show()
    return s
end
function UI.betaToggle()
    if not shared.db then return end
    if locked() then
        if UI.betaHidden then UI.betaRestore=true;say("Restoring HUD after combat.")
        else say("Hide the HUD after combat.") end
        return
    end
    UI.betaRestore=nil
    UI.betaHidden=not UI.betaHidden
    if UI.hudReport then UI.hudReport:Hide() end
    UI.drawRun()
    nativeLayout(shared.db.hud)
    if UI.saved then shared.render() end
end

-- Keep a watchdog outside UIParent so the full-screen preview ends even
-- without a Toggle UI binding. Stop ticking as soon as the UI returns.
function UI.betaPreview()
    if locked() or not UIParent.Hide or not UIParent.Show or not UIParent:IsShown() then return end
    local timer=UI.betaTimer or CreateFrame("Frame",nil,nil)
    UI.betaTimer=timer
    local left=15
    timer:SetScript("OnUpdate",function(self,dt)
        left=left-dt
        if left<=0 and not UIParent:IsShown() then UIParent:Show() end
        if UIParent:IsShown() then self:SetScript("OnUpdate",nil);self:Hide() end
    end)
    timer:Show()
    UIParent:Hide()
end

function UI.choice(items,values,index,column)
    local v=items[#items]
    if #values==0 then return end
    v.choices={};v.index=index or 1
    for i,entry in ipairs(values) do
        local label=column and entry[column] or entry
        v.choices[i]=label=="" and "Unbound" or tostring(label)
        if not index and v.choices[i]==v.value then v.index=i end
    end
end
local function panelSettings()
    local h=shared.db.hud
    local items={}
    local function item(label,value,fn,tip,action)
        items[#items+1]={label=label,value=tostring(value),fn=fn,tip=tip,action=action}
    end
    local function toggle(c,k,name,tip)
        item(name,c[k] and shared.mint.."On" or muted.."Off",function() change(function() c[k]=not c[k] end) end,tip)
        items[#items].switch=true;items[#items].on=c[k]
    end
    local function numberOpt(c,k,name,min,max,step,suffix)
        item(name,c[k]..(suffix or ""),function(d)
            change(function() c[k]=clamp(c[k]+step*d,min,max) end)
        end)
    end
    local function selectOpt(c,k,name,values)
        item(name,values[c[k]],function(d)
            change(function() c[k]=(c[k]-1+d)%#values+1 end)
        end)
        items[#items].choices=values;items[#items].index=c[k]
    end
    local colorsList={}
    for i,a in ipairs(palette) do colorsList[i]=a[2]..a[1] end
    local function rankOptions(plate)
        local icons=h.enemyIcons
        toggle(icons,"enabled","Rank icons","Use separate symbols for enemy types. Actual raid markers are unchanged.")
        items[#items].topic="Enemy icons"
        toggle(icons,"plates","On nameplates")
        toggle(icons,"target","On target")
        toggle(icons,"focus","On focus")
        toggle(icons,"iconsOnly","Replace rank text","Hide duplicate rank text only while an icon is shown. Keep levels and danger warnings.")
        toggle(icons,"selectedOnly","Target plate only","Limit overhead rank icons to the selected enemy.")
        toggle(icons,"neutral","Neutral creatures")
        selectOpt(icons,"side","Icon position",{"Before name","After level"})
        numberOpt(icons,"size","Plate icon size",10,24,1," px")
        numberOpt(icons,"unitSize","Target / focus size",10,18,1," px")
        numberOpt(icons,"gap","Icon spacing",0,10,1," px")
        numberOpt(icons,"opacity","Icon opacity",25,100,5,"%")
        toggle(icons,"mono","White icons","Keep the distinct shapes without category colors.")
        if plate then
            local choices={"Automatic"}
            local pick=1
            for i,key in ipairs(UI.rankTypes) do
                choices[i+1]=UI.rankNames[i]
                if key==UI.rankSample then pick=i+1 end
            end
            item("Sample icon",choices[pick],function(d)
                UI.rankSample=UI.rankTypes[(pick-1+d)%#choices]
                shared.render()
            end,"Preview a category on the Enemy sample. Disabled categories stay hidden.")
            UI.choice(items,choices,pick)
        end
        local hints={"Skull. World bosses and dungeon bosses recognized by Ledger.",
            "Double chevron. Inferred from contact during a live boss fight. Rare ranks take priority.",
            "Ring. Ordinary hostile NPCs.","Star. Rare enemies.","Winged gem. Rare elites.",
            "Crown. Elite enemies.","Down chevron. Minor and trivial enemies.",
            "Warning triangle. Replace the ordinary ring for unknown skull levels or high-level enemies."}
        for i,key in ipairs(UI.rankTypes) do
            toggle(icons,key,UI.rankNames[i].." icon",hints[i])
            if i==1 then items[#items].topic="Types and colors" end
            if key=="danger" then numberOpt(icons,"levelGap","Overlevel gap",1,10,1," levels") end
            if not icons.mono then selectOpt(icons,key.."Color",UI.rankNames[i].." tint",colorsList) end
        end
        local hp=h.rankHealth
        toggle(hp,"enabled","Rank health colors","Use the Sample icon selector to preview health colors, even with icons off.")
        items[#items].topic="Rank health colors"
        toggle(hp,"plates","Color nameplates")
        toggle(hp,"target","Color target")
        toggle(hp,"focus","Color focus")
        toggle(hp,"selectedOnly","Selected plate only")
        toggle(hp,"neutral","Color neutral plates")
        toggle(hp,"low","Low HP takes priority","Keep low life alerts on plates and the last 25% of dynamic target and focus bars.")
        toggle(hp,"threat","Threat takes priority","Allow existing aggro and rising threat colors to replace the rank color.")
        for i,k in ipairs(UI.rankTypes) do
            toggle(hp,k,UI.rankNames[i].." health",k=="add" and "Likely adds identified by contact in a boss fight." or nil)
            selectOpt(hp,k.."Color",UI.rankNames[i].." bar color",colorsList)
            if k=="danger" then numberOpt(hp,"levelGap","Overlevel HP gap",1,10,1," levels") end
        end
    end
    local key=mapping[shared.section]
    local c=key and cfg(key)
    local note="Scroll to browse. Use + or - to adjust."
    if shared.section=="Home" then return items,"Select a module or click a HUD panel." end
    if shared.section=="Class UI" and UI.partPick then
        local f=UI.partPick
        local c=f.cfg
        local function set(field,value)
            UI.remember()
            local part=UI.touchPart(f)
            part[field]=value
            shared.render()
        end
        local function adjust(field,title,lo,hi,step)
            item(title,c[field],function(d) set(field,clamp(c[field]+d*step,lo,hi)) end)
        end
        item(f.label,"Back to Class UI",function() UI.partPick=nil;shared.render() end,nil,true)
        item("On this class",c.enabled and shared.mint.."Enabled" or "Preview only",function() set("enabled",not c.enabled) end,
            "Apply saves this element for characters of this class. First edit enables it.",true)
        item("Scale",math.floor(c.scale*100+.5).."%",function(d)
            set("scale",clamp(math.floor(c.scale*100+.5)+5*d,35,200)/100)
        end)
        adjust("width","Width",120,600,8)
        adjust("height",f.barReadout and "Bar height" or "Icon height",16,80,2)
        if not f.barReadout then
            adjust("columns","Columns",1,f.count,1)
            adjust("gap","Spacing",0,10,1)
        end
        item("Accent",colorsList[c.accent],function(d) set("accent",(c.accent-1+d)%#palette+1) end)
        items[#items].choices=colorsList;items[#items].index=c.accent
        adjust("opacity","Opacity",20,100,5)
        adjust("fontSize","Text size",9,20,1)
        for _,id in ipairs({"labels","timers"}) do
            if id=="labels" or not f.barReadout then
                item(id=="labels" and "Live title" or "Timers",c[id] and "On" or "Off",function() set(id,not c[id]) end,nil,true)
            end
        end
        item("Snap on drop",c.snap==false and "Off" or "On",function() set("snap",c.snap==false) end,
            "Align this class element with the grid and nearby panels.",true)
        item("Reset element","Restore default",function()
            UI.remember();UI.touchPart(f);UI.classDraft[f.key]=nil;UI.scrollRequest=0;shared.render()
        end,nil,true)
        return items,"Apply saves for this class across characters."
    end
    if key=="classHUD" or key=="petCommands" or key=="formCommands" then
        local info=key=="classHUD"
        selectOpt(c,"mode","Display",{"Clean view","Always","Off"})
        item("Scale",math.floor(c.scale*100+.5).."%",function(d)
            change(function() c.scale=clamp(math.floor(c.scale*100+.5)+5*d,50,160)/100 end)
        end)
        if info then
            selectOpt(c,"auraMode","Buff row",{"Off","Class + watch","All buffs"})
            numberOpt(c,"width","Panel width",200,450,10," px")
        else numberOpt(c,"columns","Columns",1,10,1) end
        numberOpt(c,"size",info and "Cell height" or "Button size",18,60,1," px")
        numberOpt(c,"gap","Spacing",0,10,1," px")
        toggle(c,"labels","Show header")
        toggle(c,"timers","Cooldown text")
        numberOpt(c,"opacity","Opacity",20,100,5,"%")
        numberOpt(c,"fontSize","Text size",9,18,1," px")
        toggle(c,"minimal","Minimalist")
        local accents={"Class / HUD"}
        for _,name in ipairs(colorsList) do accents[#accents+1]=name end
        selectOpt(c,"accent","Accent",accents)
        toggle(c,"outline","Text outline")
        selectOpt(c,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
        if key=="petCommands" or info and UI.class=="HUNTER" then toggle(c,"petInfo","Pet resource") end
        if key~="classHUD" or shared.rogue or UI.class=="DRUID" then toggle(c,"keys","Slot numbers") end
        item("Pet frame","Open",function() UI.openPage("Pet") end,nil,true)
        item("Class spells","Watch list",function() UI.openPage("Watch list") end,nil,true)
        item("Pet controls","Open",function() UI.openPage("Pet actions") end,nil,true)
        item("Forms / stances","Open",function() UI.openPage("Forms") end,nil,true)
        return items,info and UI.className.."   •   Uses class resources or Watch list." or "Original controls stay available. Unlock to move."
    end
    if shared.section=="Astral" then
        local a=h.astral
        local names={}
        for i,v in ipairs(UI.astralTabs) do names[i]=v[2] end
        local function launch(i)
            item(names[i],"Open view",function() UI.openAstral(UI.astralTabs[i][1]) end,
                "Preview using this draft. Close the guide to continue editing.",true)
        end
        selectOpt(a,"start","Start page",names)
        numberOpt(a,"scale","Window scale",65,150,5,"%")
        toggle(a,"tips","Guide tooltips")
        numberOpt(a,"guideScale","Waypoint scale",60,175,5,"%")
        launch(1)
        toggle(a,"autoRequest","Request missing portals","Ask for a snapshot when opening an empty portal tracker.")
        toggle(a,"localOnly","Start in this area","Filter to the currently displayed map on opening Portals.")
        toggle(a,"playerTrail","Player breadcrumbs","Follow map search results and portals. Keep the camera behind your character. Dots show direction and ignore obstacles.")
        numberOpt(a,"trailHeight","Trail below center",-100,300,5," px")
        numberOpt(a,"trailLength","Trail length",80,300,5," px")
        toggle(a,"markers","Nearby map markers","Keep the gold destination visible when hiding surrounding portals.")
        numberOpt(a,"portalSeconds","Movement check",1,10,1," s")
        selectOpt(a,"guideSeconds","Waypoint updates",{"Fast / 0.25 s","Normal / 0.5 s","Low / 1 s"})
        launch(2)
        toggle(a,"wantedOnly","Wishlist tomes only","Use Show all in the atlas to temporarily remove this filter.")
        launch(3)
        toggle(a,"showCompleted","Completed goals")
        toggle(a,"showAvoid","Excluded Echoes")
        launch(4)
        toggle(a,"capture","Record Echo impact","Pause comparisons without changing DPS recording or deleting existing fights.")
        numberOpt(a,"fights","Compare fights",10,60,10)
        toggle(a,"zero","Zero damage Echoes")
        selectOpt(a,"sort","Rank by",{"Total damage","Damage share","DPS","Name"})
        launch(5)
        toggle(a,"revives","Revive counters")
        toggle(a,"resources","Draft resources","Rerolls, freezes and banishes.")
        launch(6)
        toggle(a,"guard","Protect affixes","Prevent merchant clicks and deletion for pending, unlearned and higher rank affixes in Ledger bags. Takes effect on Apply.")
        toggle(a,"shortcut","Inventory shortcut","Show Anvil preview on eligible items in the middle-click menu.")
        toggle(a,"reviewOnly","Needs review only","Show unlearned, higher rank and pending affixes. A directly selected bag item stays visible.")
        launch(7)
        toggle(a,"changesOnly","Changed talents only","Keep unmatched talent IDs visible so missing data is clear.")
        launch(8)
        numberOpt(a,"diagnosticSeconds","Refresh readings",1,10,1," s")
        item("Restore defaults","Reset Astral",function()
            change(function() h.astral=copy(UI.astralDefaults) end)
        end,"Reset this page in the draft. Existing fights are kept.",true)
        return items,"Open a view to preview. Apply saves your options."
    end
    if shared.section=="Performance" then
        item("Addon memory","Apply + open",function()
            if valid() then shared.close(true);UI.memoryWindow(true) end
        end,"Compare addon memory every 30 seconds outside combat. Close the window to stop.",true)
        item("Lag report","Print in chat",function() UI.stallReport(false) end,"Capture a reading now",true)
        item("HUD timing",UI.perf and "End test" or "Start 90s test",function()
            if UI.perf then UI.endPerf() else UI.startPerf() end
            shared.render()
        end,"Measure the Ledger update loop",true)
        return items,"/ledger memory   •   /ledger lag   •   /ledger perf"
    end
    if shared.section=="Docking" then
        item("Auto dock",h.linkEdges and shared.mint.."On" or muted.."Off",function()
            change(function()
                h.linkEdges=not h.linkEdges
                if h.linkEdges then h.freePlacement=false end
            end)
        end,"Optional persistent links. Moving a parent moves its linked panels.")
        items[#items].switch=true;items[#items].on=h.linkEdges
        numberOpt(h,"edgeSnap","Snap range",0,32,1," px")
        numberOpt(h,"barGap","Dock gap",0,20,1," px")
        item("Auto-align",h.freePlacement and muted.."Off" or shared.mint.."On",UI.toggleAlign,
            "Align only the dropped panel. Hold Alt for free placement.")
        items[#items].switch=true;items[#items].on=not h.freePlacement
        toggle(h,"grid","Alignment grid","Show and snap to grid lines. Hold Alt for a free drop.")
        numberOpt(h,"snap","Snap interval",0,32,1," px")
        local entries={{"buffs","Buffs"},{"dungeons","Dungeons"}}
        local names={}
        for _,v in ipairs(UI.lookTargets) do entries[#entries+1]=v end
        for i=1,6 do
            local bar=cfg("bar"..i)
            for j=1,bar.count do
                if bar.pins[j] then entries[#entries+1]={"bar"..i..":"..j,"Bar "..i.." slot "..j} end
            end
        end
        for _,v in ipairs(entries) do names[v[1]]=v[2] end
        local function topic(v)
            if h.dockLinks[v[1]] then return "Attached panels" end
            if v[1]:match("^menu") then return "Menu buttons" end
            if v[1]:match("^bar") or v[1]:match("^totem") then return "Action bars and totems" end
            if v[3]=="Units" or v[3]=="Groups" then return "Units and groups" end
            return "Other panels"
        end
        table.sort(entries,function(a,b)
            local left,right=topic(a),topic(b)
            if left~=right then
                if left=="Attached panels" or right=="Attached panels" then return left=="Attached panels" end
                return left<right
            end
            return a[2]<b[2]
        end)
        for _,v in ipairs(entries) do
            local id,label=v[1],v[2]
            local link=h.dockLinks[id]
            local parent=link and (names[link.to] or link.to)
            item(label,h.dockOff[id] and muted.."Off" or link and shared.mint..parent or "On",function()
                change(function()
                    h.dockOff[id]=not h.dockOff[id] or nil
                    if h.dockOff[id] then h.dockLinks[id]=nil end
                end)
            end,parent and ("Docked "..link.side.." "..parent..". Click to detach and disable.") or "Allow automatic edge docking for "..label)
            items[#items].topic=topic(v)
        end
        return items,"Gold guide attaches. Alt-drop releases."
    end
    if shared.section=="Dungeons" then
        local c=h.dungeons
        item("Dungeon browser","Apply + open",function() if valid() then shared.close(true);UI.toggleDungeons(true) end end,"Save edits and browse dungeons",true)
        item("Game finder","Apply + open",function() if valid() then shared.close(true);UI.nativeFinder() end end,"Choose roles and join in the game finder",true)
        numberOpt(c,"scale","Window scale",.65,1.5,.05)
        toggle(c,"compact","Start minimized","Show just the live queue and instance status")
        toggle(c,"level","My level only","Filter by the client level range when available")
        toggle(c,"pins","Favorites first","List starred dungeons first")
        selectOpt(c,"eye","Finder icon",{"Lower left","Lower right","Top left","Top right","Original"})
        toggle(c.tracker,"enabled","Boss tracker","Replace dungeon objectives in Clean view.")
        numberOpt(c.tracker,"scale","Tracker scale",.6,1.6,.05)
        toggle(c.tracker,"rewards","Show rewards","Keep rewards visible even with the boss list collapsed.")
        toggle(c.tracker,"questSlot","Use quest position","Swap in dungeon objectives until the run ends. Turn off to drag the dungeon tracker separately.")
        return items,"/ledger dungeons   •   /ledger finder"
    end
    if shared.section=="Nameplates" then
        local set=h.nameplates
        local k=UI.platePick or 1
        local p=set[k]
        local function color(key,name) selectOpt(p,key,name,colorsList) end
        item("Unit type",UI.plateKinds[k],function(d)
            UI.platePick=(k-1+d)%4+1;shared.render()
        end,"Each type has its own style. The sample animates even when disabled.")
        UI.choice(items,UI.plateKinds,k)
        toggle(set,"enabled","Replace nameplates","Applies to visible NPCs. Player nameplates stay native.")
        toggle(p,"enabled","Replace this type","Turn off to restore the native plate.")
        numberOpt(p,"width","Width",100,320,4," px")
        numberOpt(p,"height","Bar height",6,32,1," px")
        numberOpt(p,"scale","Scale",55,150,5,"%")
        numberOpt(p,"offset","Vertical offset",-32,32,2," px")
        numberOpt(p,"opacity","Opacity",25,100,5,"%")
        selectOpt(p,"style","Bar style",UI.plateStyles)
        color("color","Health color")
        selectOpt(p,"bar","Health bar",{"Always","Injured","Name only"})
        selectOpt(p,"values","Health text",{"Off","Current","Percent","Both","Current / max"})
        selectOpt(p,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
        numberOpt(p,"fontSize","Text size",9,20,1," px")
        color("ink","Text color")
        toggle(p,"outline","Outline")
        toggle(p,"level","Level")
        toggle(p,"delta","Level difference")
        toggle(p,"rank","Enemy rank","Boss, Elite, Rare and Rare+ (rare elite)")
        toggle(p,"target","Target highlight")
        toggle(p,"quest","Quest indicator","Gold Q marks known active quest targets.")
        toggle(p,"marker","Raid marker")
        toggle(p,"threat","Threat colors","Rising threat changes color. Tanking adds AGGRO.")
        color("rising","Rising threat")
        color("aggro","Aggro")
        numberOpt(p,"animation","Health smoothing",0,800,40," ms")
        toggle(p,"trail","Damage / heal trail")
        toggle(p,"casts","Cast bar")
        numberOpt(p,"castHeight","Cast height",10,24,1," px")
        toggle(p,"interrupt","Interrupt hints","KICK means interruptible. LOCK means protected. Unconfirmed casts use the normal color.")
        color("castColor","Normal cast")
        color("kick","Interruptible")
        color("shield","Protected cast")
        item("Buffs / debuffs","Open",function() UI.openPage("Debuffs") end,"Configure the attached aura rows and vulnerability labels.",true)
        selectOpt(p,"detail","Crowd detail",{"Smart","Full","Minimal"})
        item("Preview as",UI.previewCrowd and "Nearby" or "Target",function()
            UI.previewCrowd=not UI.previewCrowd;shared.render()
        end,"Smart keeps full detail on bosses and your target. Minimal hides health numbers and nearby aura rows.")
        selectOpt(set,"priority","Next after kill",{"Off","Highest max HP","Lowest HP","Highest HP %","Closest band","Casting first"})
        toggle(set,"engaged","In combat only","NEXT marks a candidate. Click its plate or bind Echo Ledger in Key Bindings to acquire the nearest enemy.")
        toggle(set,"neutral","Include neutrals")
        numberOpt(set,"window","Marker duration",2,12,1," sec")
        item("Reset this type","Reset",function() change(function() set[k]=UI.plateDefaults(k) end) end,"Restore this unit type.",true)
        item("Style bundle",UI.plateStyles[p.style],UI.plateLook,"Applies style, colors, segments and focus shape. Undo restores your previous settings.")
        color("trim","Accent color")
        numberOpt(p,"segments","Sections",1,12,1)
        toggle(p,"reverse","Fill from right")
        numberOpt(p,"trackAlpha","Background",0,95,5,"%")
        numberOpt(p,"frameSize","Border width",0,3,1," px")
        color("frameTint","Border color")
        selectOpt(p,"focus","Target shape",{"Underline","Corners","Frame","Arrows"})
        item("Target color",p.focusColor==0 and "HUD accent" or colorsList[p.focusColor],function(d)
            change(function() p.focusColor=(p.focusColor+d)%(#colorsList+1) end)
        end)
        UI.choice(items,{"HUD accent",unpack(colorsList)},p.focusColor+1)
        numberOpt(p,"dim","Non-target opacity",20,100,5,"%")
        numberOpt(p,"low","Low health at",0,60,5,"%")
        color("lowTint","Low health color")
        toggle(p,"lowTick","Threshold line","Shows the low health boundary when the threshold is above zero.")
        numberOpt(p,"nameGap","Name spacing",0,16,1," px")
        selectOpt(p,"nameAlign","Name alignment",{"Left","Center","Right"})
        selectOpt(p,"valueAlign","HP alignment",{"Left","Center","Right"})
        color("loss","Damage trail")
        color("gain","Healing trail")
        numberOpt(p,"castGap","Cast spacing",2,18,1," px")
        toggle(p,"seconds","Cast countdown")
        selectOpt(p,"powerMode","Resource strip",{"Off","Target only","All visible"})
        numberOpt(p,"powerHeight","Resource height",3,24,1," px")
        numberOpt(p,"powerGap","Resource gap",3,16,1," px")
        selectOpt(p,"powerFormat","Power numbers",{"Current / max","Current","Percent","Current + %","Missing","Off"})
        local powerColors={"Automatic"}
        for _,name in ipairs(colorsList) do powerColors[#powerColors+1]=name end
        selectOpt(p,"powerTint","Resource fill",powerColors)
        color("powerInk","Resource text")
        numberOpt(p,"powerFont","Resource font",9,18,1," px")
        selectOpt(p,"powerAlign","Resource align",{"Left","Center","Right"})
        toggle(p,"powerLabel","Power name")
        toggle(p,"commonRanks","Normal ranks","Also label normal, trivial and minor creatures.")
        toggle(p,"powerReverse","Power from right")
        toggle(p,"shortValues","Short HP / power")
        toggle(p,"aggroText","Aggro warning text","Keep threat colors without the AGGRO label when off.")
        rankOptions(true)
        return items,UI.plateKinds[k].."   •   Uses visible game nameplates."
    end
    if shared.section=="Motion" then
        local names={"Original layout"}
        for _,skin in ipairs(UI.skins) do names[#names+1]=skin.name end
        local index=h.fullTheme or 0
        item("Live theme",names[index+1],function(d)
            change(function() h.fullTheme=(index+d)%#names end)
        end,"Preview motion on a different theme.")
        UI.choice(items,names,index+1)
        toggle(h,"animateThemes","All theme motion","Stop all theme effects without changing individual settings.")
        local c=h.themeMotion[index]
        if c then
            local fx=UI.motionEffects[index]
            toggle(c,"enabled","Animate this theme")
            items[#items].topic=UI.skins[index].name
            toggle(c,"primary",fx[1]);toggle(c,"secondary",fx[2])
            numberOpt(c,"speed","Speed",20,240,10,"%")
            numberOpt(c,"size","Effect size",40,200,10,"%")
            items[#items].tip="100% fits the panel. Resizing or scaling the panel also scales its effects."
            numberOpt(c,"opacity","Brightness",5,100,5,"%")
            numberOpt(c,"count","Effects per panel",1,8,1)
            local tones={"Original","White"}
            for _,label in ipairs(colorsList) do tones[#tones+1]=label end
            selectOpt(c,"tint","Effect color",tones)
            toggle(c,"windows","Menus and inventory");items[#items].topic="Where to animate"
            toggle(c,"units","Unit frames")
            toggle(c,"panels","HUD panels","Meter, stats, quests, chat, group, minimap and progress panels.")
            toggle(c,"bars","Action bars")
            item("Reset this theme","Reset motion",function()
                change(function() h.themeMotion[index]=UI.motionDefaults() end)
            end,"Only resets effects on this theme.",true)
        end
        selectOpt(h,"motionQuality","Effect budget",{"Low   12 at 12 Hz","Balanced   24 at 20 Hz","High   36 at 30 Hz"})
        items[#items].topic="Performance across all themes"
        selectOpt(h,"motionCombat","During combat",{"Normal","Reduce","Pause"})
        toggle(h,"motionAdaptive","Adapt to FPS","Reduce below 40 FPS and pause below 22 FPS.")
        return items,c and "Each theme remembers its own effects." or "Select a live theme to preview its motion."
    end
    if shared.section=="Themes" then
        local function preview(index)
            if h.fullTheme~=index then change(function() h.fullTheme=index end) end
        end
        for i,s in ipairs(UI.skins) do
            local index=i
            item(s.ink..s.name.."|r",h.fullTheme==i and "|cffffffff[ Active ]|r" or "|cffffffffPreview|r",
                function() preview(index) end,s.hint,true)
            items[#items].swatch="sample"..i
        end
        item("Original layout",h.fullTheme==0 and "Active" or "Restore style",function() preview(0) end,
            "Return to your own colors and finishes without moving panels.",true)
        toggle(h,"themeFrames","Panel artwork","Decorate HUD backgrounds. Disable to use your panel finishes.")
        toggle(h,"themeGauges","Gauge textures","Use themed surfaces on health, resources and damage bars.")
        toggle(h,"themeRims","Icon frames","Edge your actions, auras, class buttons and items.")
        toggle(h,"themeType","Theme fonts","Use theme lettering for HUD labels. Keep your font sizes.")
        toggle(h,"themeAccent","Theme accent","Use the theme accent for interface highlights.")
        item("Animation settings","Motion",function() UI.openPage("Motion") end,"Configure the active theme's effects.",true)
        return items,"Use Motion for effects. Apply to save."
    end
    if shared.section=="Colors" then
        selectOpt(h,"accent","Accent",colorsList)
        selectOpt(h,"grade","Color grade",{"Natural","Warm","Cool","Twilight","Forest","Mono"})
        numberOpt(h,"saturation","Saturation",0,175,5,"%")
        numberOpt(h,"brightness","Brightness",65,135,5,"%")
        numberOpt(h,"contrast","Contrast",80,110,5,"%")
        for i,k in ipairs({"red","green","blue"}) do
            item("Custom "..k,h[k],function(d)
                change(function() h[k]=clamp(h[k]+d*(IsShiftKeyDown and IsShiftKeyDown() and 1 or 5),0,255);h.accent=19 end)
            end,"Select Custom automatically. Hold Shift for steps of one.")
        end
        item("Reset colors","Reset",function() change(function()
            h.grade=1;h.saturation=100;h.brightness=100;h.contrast=100
            h.windowStyle=1;h.buttonText=1;h.red=128;h.green=222;h.blue=238;h.accent=UI.classSpec[1]
        end) end,"Restore the class accent and neutral grade",true)
        local inks={"Default"}
        for _,name in ipairs(colorsList) do inks[#inks+1]=name end
        selectOpt(h,"buttonText","Button text",inks)
        selectOpt(h,"windowStyle","Window theme",{"Astral","Midnight","Graphite"})
        return items,h.fullTheme~=0 and "Themes is active. Restore original to use Window theme." or "Affects HUD colors. Shift adjusts RGB by 1."
    end
    if shared.section=="Party & raid" then
        local keys={"party","raid","group"}
        local i=UI.groupKey=="raid" and 2 or UI.groupKey=="group" and 3 or 1
        local g=h[keys[i]]
        item("Panel",({"Party","Raid","Group menu"})[i],function(d)
            UI.groupKey=keys[(i-1+d)%3+1];UI.scrollRequest=0;shared.render()
        end)
            UI.choice(items,{"Party","Raid","Group menu"},i)
        if i<3 then selectOpt(g,"mode","Show frames",{"Clean view","Always","Off"}) end
        numberOpt(g,"scale","Scale",.5,1.6,.05)
        numberOpt(g,"opacity","Opacity",20,100,5,"%")
        if i<3 then
            numberOpt(g,"columns","Columns",1,i==1 and 5 or 8,1)
            numberOpt(g,"width","Member width",110,270,5)
            numberOpt(g,"height","Member height",24,72,2)
            numberOpt(g,"gap","Spacing",0,16,1)
            toggle(g,"power","Resource bars")
            selectOpt(g,"values","Health",{"Percentage","Current","Name only"})
            toggle(g,"classColor","Class colors")
            numberOpt(g,"low","Low health",0,90,5,"%")
            toggle(g,"tags","Rank and group")
            toggle(g,"target","Target highlight")
            numberOpt(g,"fontSize","Text size",9,16,1)
            selectOpt(g,"typeface","Typeface",{"Consolas","Friz","Arial"})
            if i==1 then
                toggle(g,"dps","Party DPS","Show observed damage per second beside party frames. Gold marks the leader.")
                toggle(g,"dpsLast","Keep last DPS","Keep the last fight visible until the next fight starts.")
                numberOpt(g,"dpsWidth","DPS width",54,108,2," px")
                toggle(g,"leaveButton","Leave button","One click leaves your current party.")
                toggle(g,"replace","Hide native party")
                toggle(g,"current","HP beside %")
                toggle(g,"resourceText","Resource numbers")
                numberOpt(g,"resourceHeight","Resource height",10,24,1," px")
                toggle(g,"benefits","Party buffs")
                toggle(g,"harmful","Party debuffs")
                numberOpt(g,"auraCount","Max effects",0,6,1)
                numberOpt(g,"auraSize","Effect size",14,30,1," px")
                toggle(g,"auraTimers","Effect timers")
            end
        end
        toggle(g,"minimal","Minimal")
        return items,"Drag the preview. Left-click live members to target, right-click for options."
    end
    if shared.section=="Action bars" then
        UI.barPick=UI.barPick or 1
        key="bar"..UI.barPick;c=cfg(key)
        item("Bar",UI.barPick.."  "..barNames[UI.barPick],function(d)
            UI.barPick=(UI.barPick-1+d)%6+1;shared.render()
        end,"Select a row. Main follows the current page. Extra can mirror the standalone DragonUI bar.")
        UI.choice(items,barNames,UI.barPick)
        item("Replace originals",customBar(key) and shared.mint.."On" or muted.."Off",function()
            change(function()
                local enable=not customBar(key)
                h.barsOnly=false
                if h.replace then h.original["Main bar"]=enable;h.original["Extra bars"]=enable
                else h.barsOnly=enable;h.original["Main bar"]=nil;h.original["Extra bars"]=nil end
            end)
        end,"Switch all standard bars together. Original slot contents and bindings stay in WoW.")
    end
    if shared.section=="Clean panels" then
        local ids={"progress","pet"}
        UI.panelID=UI.panelID or 1
        key=ids[UI.panelID];c=cfg(key)
        item("Panel",({"XP and rep","Pet"})[UI.panelID],function(d) UI.panelID=(UI.panelID-1+d)%#ids+1;shared.render() end)
        UI.choice(items,{"XP and rep","Pet"},UI.panelID)
    end
    if shared.section=="Totems" then
        UI.selected=UI.selected or 1
        key="totem"..UI.selected;c=cfg(key)
        item("Button","#"..UI.selected.." of 6",function(d) UI.selected=(UI.selected-1+d)%6+1;shared.render() end)
        UI.choice(items,{"Fire","Earth","Water","Air","Call","Recall"},UI.selected)
    end
    if c then
        if shared.section=="Totems" and UI.usingRack() then
            item("Element",({"Fire","Earth","Water","Air","Call","Recall"})[UI.selected],function() end,"Appears when learned.")
        elseif key=="map" or key=="run" then
            local group=replacement[key]
            local custom=replacing(group) or not c.hidden
            item("Display",custom and shared.mint.."Echo Ledger" or muted.."Original",function()
                change(function()
                    h.original[group]=h.replace and not custom or nil
                    c.hidden=h.replace or custom
                end)
            end,"Use the custom panel or restore the game's panel.")
        elseif key=="plates" and h.replace then
            toggle(c,"clean","Visible")
        elseif key=="progress" and h.replace then
            item("Replace XP",h.original["XP and rep"] and shared.mint.."On" or muted.."Off",function()
                change(function() h.original["XP and rep"]=not h.original["XP and rep"];c.hidden=true end)
            end,"Switch between the original and custom XP bars.")
        elseif key=="quests" and h.replace then
            item("Replace tracker",h.original.Quests and shared.mint.."On" or muted.."Off",function()
                change(function() h.original.Quests=not h.original.Quests;c.hidden=true end)
            end,"Toggle between the native and Echo Ledger tracker.")
        elseif replacing(replacement[key]) or (key=="player" and replacing("Cast and power")) then
            item("Visible",shared.mint.."Clean view",function() shared.section="Original UI";UI.scrollRequest=0;shared.render() end,"Managed in Original UI",true)
        else item("Visible",c.hidden and muted.."Off" or shared.mint.."On",function() change(function() c.hidden=not c.hidden end) end) end
        item("Scale",math.floor(c.scale*100+.5).."%",function(d)
            change(function() c.scale=clamp(math.floor(c.scale*100+.5)+5*d,50,160)/100 end)
        end)
        numberOpt(c,"opacity","Opacity",20,100,5,"%")
        if key=="life" then
            item("Fit gap","Auto fit",function()
                change(function()
                    if not UI.fitLife(c) then say("No room beside the hotbars. Try another direction or drag the bar manually.") end
                end)
            end,"Fit beside the action bars once, clearing the life bar's previous dock.",true)
            local choices={"Fill upward","Fill downward","HP below mana","HP below, reverse"}
            item("Direction",choices[c.direction],function(d)
                change(function()
                    local vertical=c.direction<=2
                    c.direction=(c.direction-1+d)%4+1
                    c.hidden=false
                    if vertical~=(c.direction<=2) then
                        c.length=vertical and 164 or 128
                        c.thickness=vertical and 40 or 30
                    end
                end)
            end,"Switch orientation, then use Fit gap to reposition.")
            items[#items].choices=choices;items[#items].index=c.direction
            numberOpt(c,"length","Length",48,360,4," px")
            numberOpt(c,"thickness","Thickness",14,88,2," px")
            toggle(c,"power","Resource");toggle(c,"numbers","Numbers")
            toggle(c,"marks","Quarter marks");toggle(c,"shield","Known absorbs")
            toggle(c,"warning","Low health warning")
            selectOpt(c,"color","Health color",colorsList);selectOpt(c,"resource","Power color",colorsList)
            toggle(c,"combat","Combat only")
            note="Try Sample data to see the fill direction. Fit gap measures your current bars."
        elseif key=="map" then
            numberOpt(c,"size","Map size",100,360,8," px")
            toggle(c,"cleanButtons","Clean buttons","Replace the stock calendar, mail and minimap controls.")
            toggle(c,"hideIcons","Hide addon icons")
            if c.cleanButtons then
                toggle(c,"calendar","Calendar date")
                toggle(c,"mail","New mail alert")
                toggle(c,"tools","Map tools")
            end
            selectOpt(c,"shape","Shape",{"Square","Round"})
            toggle(c,"miniHD","Ledger HD minimap","Square outdoor terrain. Turn off to see native gathering and tracking dots. Left-click to open the full HD map.")
            toggle(c,"zone","Zone name");toggle(c,"clock","Server clock")
            toggle(c,"coords","Coordinates");toggle(c,"border","Border")
            selectOpt(c,"accent","Accent",colorsList)
            numberOpt(c,"fontSize","Text size",9,16,1," px")
            item("Zone map","Open",function() UI.zoneMap() end,"Open the combat map. Scroll to zoom at the cursor. Shift-click to pin, right-click to clear. Click the percentage to reset zoom.",true)
            items[#items].topic="Zone map"
            toggle(c,"ledgerM","M opens Ledger map","Toggle the HD map with M. Disable to restore your original binding.")
            toggle(c,"mapKey","Also use world map key","Use your normal world map binding for Ledger. The World map button still opens the native map outside combat.")
            numberOpt(c,"mapWidth","Zone map width",360,1050,30," px")
            numberOpt(c,"mapOpacity","Zone map opacity",30,100,5,"%")
            numberOpt(c,"mapPin","Marker size",8,28,2," px")
            toggle(c,"mapParty","Party and raid markers")
            toggle(c,"mapGuide","Astral destination")
            toggle(c,"mapTerrain","Start with HD terrain")
            toggle(c,"mapInstances","Dungeon and raid pins")
            toggle(c,"mapFlights","Flight masters")
            toggle(c,"mapBossPins","Boss pins")
            toggle(c,"mapPortraits","Journal boss portraits")
            toggle(c,"mapLockouts","Raid loot lockouts","A red cross means loot already claimed. It does not mark the boss dead in this run.")
            toggle(c,"raidRooms","Estimated raid rooms","Use map room estimates for misplaced raid pins. Turn off to use the original journal coordinates.")
            toggle(c,"mapObjectives","Highlight boss objectives")
            toggle(c,"miniBossPins","Minimap boss pins")
            numberOpt(c,"miniBossSize","Minimap boss size",10,26,1," px")
            toggle(c,"bossArrow","Boss direction arrow")
            toggle(c,"autoBoss","Next living boss after kill")
            toggle(c,"bossRoutes","Follow corridor routes")
            toggle(c,"zoneRouteLine","Zone map route line")
            toggle(c,"miniRouteLine","Minimap route line")
            toggle(c,"learnRoutes","Learn paths from movement")
            toggle(c,"bossOpenMap","Open map on boss click")
            note="Right-click ... for the zone map. Shift-click to pin. Right-click to clear."
        elseif key=="run" then
            numberOpt(c,"width",c.dock and "Detached width" or "Panel width",210,460,10," px")
            toggle(c,"ash","Soul Ash");toggle(c,"shards","Soul Shards")
            toggle(c,"rez","Resurrections");toggle(c,"gauge","Progress bar")
            toggle(c,"bonus","Bonus / status");toggle(c,"buttons","Shortcuts")
            item("Dock to map",c.dock and shared.mint.."On" or muted.."Off",function()
                change(function() c.dock=not c.dock;h.dockLinks.run=nil end)
            end,"Matches the minimap width. Drag away to detach or drop below the map to dock again.")
            toggle(c,"compact","Compact","One currency row above the percentage bar. Hover for run details. Disable to show shortcuts.");toggle(c,"labels","Text labels")
            numberOpt(c,"barHeight","Bar height",2,22,1," px")
            numberOpt(c,"fontSize","Text size",9,17,1," px")
            selectOpt(c,"accent","Accent",colorsList);toggle(c,"border","Border")
            toggle(c,"coins","Gold / silver / copper")
            note="Live run totals. Use Sample data to preview."
        elseif shared.section=="Totems" then
            local spells={}
            for _,id in ipairs(totemIDs) do if UI.known[id] or id==c.spell then spells[#spells+1]=id end end
            local function cycle(list,current,d)
                for j,k in ipairs(list) do if k==current then return list[(j-1+d)%#list+1] end end
                return list[1]
            end
            local name=GetSpellInfo(c.spell) or "Totem"
            if UI.usingRack() then
                item("Set totem","Use arrow",function() end,"Close settings and click the arrow above a totem.")
            else item("Spell",name,function(d)
                change(function() c.spell=cycle(spells,c.spell,d) end)
            end,name..(UI.known[c.spell] and " (learned)" or " (not learned)"))
                local choices={}
                for j,id in ipairs(spells) do choices[j]=GetSpellInfo(id) or tostring(id) end
                UI.choice(items,choices)
            end
            item("Key",c.bind~="" and c.bind or "Unbound",function(d)
                change(function() c.bind=cycle(bindingOptions(c.bind),c.bind,d) end)
            end,"Available number-row keys. No existing bindings are replaced.")
            UI.choice(items,bindingOptions(c.bind))
            numberOpt(c,"size","Button size",14,72,2)
            selectOpt(c,"look","Display",{"Icon","Name","Both"})
            toggle(c,"keyText","Show shortcut","Hidden automatically on small buttons. The key stays bound.")
            item("Copy appearance","All totems",function()
                change(function()
                    for i=1,6 do
                        local dest=h["totem"..i]
                        dest.look=c.look;dest.keyText=c.keyText;dest.nameWidth=c.nameWidth
                        dest.size=c.size;dest.scale=c.scale;dest.opacity=c.opacity
                    end
                end)
            end,"Copy style and size without changing spells or keybinds.",true)
            numberOpt(c,"nameWidth","Name width",48,180,4," px")
            toggle(c,"timer","Countdown");toggle(c,"motion","Pulse and flash")
            if UI.usingRack() then toggle(h.totem5,"allCalls","All Call buttons","Cast any learned set directly. The mana strip chooses the set for all four arrows.") end
            toggle(h,"rack","Totem flyouts","Use the game’s totem sets in Clean view.")
            if UI.usingRack() then
                item("Position","Dock all",function()
                    change(function() for n=1,6 do cfg("totem"..n).rackMoved=nil end end)
                end,"Return all six totem buttons to the row above the action bars.",true)
            end
            note=UI.usingRack() and "Mana strip selects a Call. Element arrows assign. Click a Call to cast." or "Orange = cooldown. Green = active."
        elseif key=="meter" then
            toggle(c,"compact","Compact rows");numberOpt(c,"maxRows","Row limit",1,29,1)
            toggle(c,"icons","Spell icons");toggle(c,"bars","Damage bars")
            toggle(c,"amount","Total column");toggle(c,"rate","Rate column");toggle(c,"share","Share column")
            local options={"By mode"}
            for _,label in ipairs(colorsList) do options[#options+1]=label end
            selectOpt(c,"color","Bar color",options)
            selectOpt(c,"barStyle","Bar style",{"Full row","Underline","Ribbon"})
            numberOpt(c,"barAlpha","Bar opacity",10,100,5,"%")
            selectOpt(c,"barBasis","Bar length",{"Top source","Total share"})
            numberOpt(c,"width","Width",320,1000,10);numberOpt(c,"height","Height",170,800,10)
            toggle(shared.db,"saveCombat","Save to disk","Off keeps new totals, reports and procs in this session. On resumes your saved archive. This preference stays outside presets.")
            toggle(c,"resetDungeon","Reset on dungeon entry","Clear the meter when entering a dungeon. Reports are kept.")
            toggle(c,"resetRaid","Reset on raid entry","Clear the meter on entering a raid instance.")
            toggle(c,"resetPvP","Reset on PvP entry","Reset in arenas and battlegrounds.")
            toggle(c,"resetGroup","Reset on joining a group","Reset once when joining a party or raid from solo.")
            toggle(c,"elements","Elements","Show damage school colors beside each skill and Echo. Hover for amounts.")
            toggle(h.healFX,"efficiency","Heal efficiency","Healing tab percentage shows effective healing divided by raw healing instead of share.")
            item("Healing visuals","Open",function() UI.openPage("Vitals");shared.edit.list:findLabel("Healing numbers") end,"Floating numbers, colors and incoming heals.",true)
            toggle(c,"descriptions","Spell details","Include spell descriptions in meter tooltips when available.")
        elseif key=="stats" then
            selectOpt(shared.db,"page","Stats page",shared.pageNames())
            selectOpt(c,"layout","Layout",{"Grid","List","Wide","Vitals only"})
            toggle(c,"vitals","Resource bars");toggle(c,"percent","Percentages")
            toggle(c,"stripes","Striped rows");numberOpt(c,"spacing","Row height",19,34,1," px")
            numberOpt(h,"low","Low health",5,90,5,"%")
        elseif shared.section=="Action bars" then
            numberOpt(c,"count","Buttons",1,12,1)
            numberOpt(c,"columns","Columns",1,12,1)
            numberOpt(c,"size","Icon size",20,64,1," px")
            numberOpt(c,"gap","Spacing",0,16,1," px")
            toggle(c,"flow","Auto stack","Drag to detach. Enable again to reset the position.")
            toggle(c,"snap","Snap on drop","Hold Alt while releasing to bypass snapping.")
            numberOpt(h,"edgeSnap","Snap range",0,32,1," px")
            numberOpt(h,"barGap","Stack gap",0,20,1," px")
            numberOpt(h,"snap","Grid step",0,32,1," px")
            toggle(c,"reverse","Reverse order")
            item("Source",c.external and "DragonUI extra" or c.paged and "Current page" or "Fixed slots",function(d)
                change(function()
                    local n=DragonUI_ExtraBarButton1 and 3 or 2
                    local id=((c.external and 2 or c.paged and 1 or 0)+d)%n
                    c.external=id==2;c.paged=id==1
                end)
            end,"Current page follows the game's main action buttons, including stance and stealth.")
            UI.choice(items,{"Fixed slots","Current page",DragonUI_ExtraBarButton1 and "DragonUI extra" or nil})
            numberOpt(c,"slot","First fixed slot",1,109,1)
            toggle(c,"editSlots","Shift-drag spells","Only outside combat while locked. Drag from spellbook to place.")
            toggle(c,"showEmpty","Empty slots")
            toggle(c,"keys","Key labels")
            toggle(c,"numbers","Slot labels")
            toggle(c,"stacks","Item counts")
            toggle(c,"timer","Cooldown text")
            toggle(c,"progress","Cooldown line")
            toggle(c,"usable","Range and mana")
            numberOpt(c,"zoom","Icon crop",0,16,1,"%")
            numberOpt(c,"shade","Background",0,100,5,"%")
            toggle(c,"stroke","Border")
            local options={"Theme"}
            for _,label in ipairs(colorsList) do options[#options+1]=label end
            selectOpt(c,"accent","Accent",options)
            item("Shortcuts","Show keys",function() shared.edit.list:findLabel("Button number") end,"Set an extra shortcut for an individual button.",true)
            local pick=math.min(c.count,UI.keyPick or 1)
            item("Button number",pick,function(d) UI.keyPick=(pick-1+d)%c.count+1;shared.render() end,"Button number in source order.")
            item("Extra shortcut",c.bindings[pick] or "Unbound",function(d)
                local list=bindingOptions(c.bindings[pick] or "")
                local index=1
                for j,k in ipairs(list) do if k==c.bindings[pick] then index=j end end
                local value=list[(index-1+d)%#list+1]
                change(function() c.bindings[pick]=value~="" and value or nil;if c.swapSource then c.swapSource[pick]=nil end end)
            end,"Available number-row keys only. Apply to activate.")
            UI.choice(items,bindingOptions(c.bindings[pick] or ""))
            item("Clear shortcut","Unbind",function() change(function() c.bindings[pick]=nil;if c.swapSource then c.swapSource[pick]=nil end end) end,"Remove only the extra Echo Ledger shortcut.",true)
            item("Custom button",c.scripts and c.scripts[pick] and c.scripts[pick].label or "Create",function()
                UI.editScript(key,pick)
            end,"Set a native macro for this hotbar button. The original slot stays intact.",true)
            item("Loose buttons","Dock all",function() change(function() c.pins={} end) end,"Return detached buttons to this row.",true)
            note="Drag a bar or icon. Shift-drag one. Alt skips snap."
        elseif key=="progress" or key=="quests" then
            if key=="progress" then
                numberOpt(c,"width","Width",72,1800,10," px")
                numberOpt(c,"rowHeight","Row height",4,64,1," px")
                selectOpt(c,"secondary","Second row",{"Auto","Reputation","Rested","Off"})
                toggle(c,"restOverlay","Rested overlay")
                numberOpt(c,"padding","Padding",0,16,1," px")
                numberOpt(c,"gap","Row gap",0,16,1," px")
                numberOpt(c,"ticks","XP segments",0,20,1)
                toggle(c,"reverse","Fill from right")
                local tints={"Default",unpack(colorsList)}
                selectOpt(c,"xpTint","XP color",tints);selectOpt(c,"repTint","Rep color",tints)
                selectOpt(c,"restTint","Rested color",colorsList)
                numberOpt(c,"fillAlpha","Fill opacity",10,100,5,"%")
                numberOpt(c,"bg","Background",0,100,5,"%");toggle(c,"border","Border")
                toggle(c,"labels","Show text");toggle(c,"level","Show level")
                selectOpt(c,"amount","Values",{"Compact","Exact","Off"})
                toggle(c,"percent","Percentage");toggle(c,"remaining","Show remaining")
                selectOpt(c,"align","Alignment",{"Left","Center","Right"})
                selectOpt(c,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
                numberOpt(c,"fontSize","Text size",8,30,1," px");toggle(c,"outline","Outline")
            else numberOpt(c,"width","Width",c.targets and 130 or 230,450,10) end
            item("Auto dock",autoDock(key,c) and shared.mint.."On" or muted.."Off",function()
                change(function() c.dock=not autoDock(key,c);h.dockLinks[key]=nil end)
            end,"Drag to detach. Enable to snap back.")
            note="Dock below Character."
            if key=="quests" then
                numberOpt(c,"rows","Rows per page",2,20,1)
                numberOpt(c,"spacing","Line spacing",14,34,1," px")
                numberOpt(c,"fontSize","Text size",10,21,1," px")
                selectOpt(c,"typeface","Font",{"Consolas","Friz","Arial Narrow"})
                toggle(c,"outline","Outline")
                toggle(c,"level","Show level")
                local mode=c.targets and 3 or c.objectives and 1 or 2
                item("Quest mode",({"Full","Titles only","Target + count"})[mode],function(d)
                    change(function()
                        local pick=(mode-1+d)%3+1
                        c.targets=pick==3;c.objectives=pick~=2
                        if not c.targets then c.width=math.max(c.width,230) end
                    end)
                end,"Target + count hides headers and puts one objective on each line.")
                UI.choice(items,{"Full","Titles only","Target + count"},mode)
                toggle(c,"complete","Show completed");toggle(c,"group","Keep together")
                toggle(c,"hideEmpty","Hide when empty");toggle(c,"header","Header")
                toggle(c,"log","Quest log button");toggle(c,"border","Border")
                numberOpt(c,"bg","Background",0,100,5,"%")
                numberOpt(c,"indent","Indent",0,40,2," px")
                selectOpt(c,"titleColor","Quest title",colorsList)
                selectOpt(c,"taskColor","Objectives",colorsList)
                selectOpt(c,"doneColor","Completed",colorsList)
                local inks={"Follow text"}
                for _,label in ipairs(colorsList) do inks[#inks+1]=label end
                selectOpt(c,"countTint","Number color",inks)
                toggle(c,"gradient","Count gradient","Color only the numbers by progress. Overrides Number color when on.")
                if c.gradient then
                    selectOpt(c,"lowTint","Start (0%)",colorsList)
                    selectOpt(c,"midTint","Halfway (50%)",colorsList)
                    selectOpt(c,"highTint","Complete (100%)",colorsList)
                end
                note="Sample data previews number colors."
            end
        elseif key=="alerts" or key=="plates" then
            numberOpt(c,"limit","Max icons",1,10,1);numberOpt(c,"size","Icon size",20,60,1)
            numberOpt(c,"gap","Spacing",0,18,1)
            if key=="alerts" then
                if shared.shaman then toggle(c,"totems","Shaman totems") end;toggle(c,"procs","Proc flashes")
                toggle(c,"buffs","Player buffs");toggle(c,"cooldowns","Cooldowns")
                selectOpt(h,"filter","Buff filter",{"Watch list","Timed buffs"})
                numberOpt(h,"warning","Expiry warning",1,10,1," sec")
                numberOpt(h,"pulseSpeed","Pulse speed",3,16,1)
                numberOpt(h,"flashTime","Proc duration",5,50,5," x 0.1s")
                selectOpt(c,"flow","Grow toward",{"Right","Left"})
                toggle(c,"casts","Live casts","C marks the actual cast countdown in seconds.")
                note="Edit spell IDs on the Watch list tab."
            else
                toggle(c,"mine","My debuffs only");toggle(c,"attach","Follow target plate")
                toggle(c,h.replace and "nearbyClean" or "nearby","Other enemies","Up to 12 other visible plates with native unit tokens.")
                toggle(c,"watchOnly","Watch list only")
                numberOpt(c,"yOffset","Plate offset",-80,120,2)
                selectOpt(c,"flow","Grow toward",{"Right","Left"})
                toggle(c,"level","Enemy level")
                toggle(c,"delta","Level difference")
                toggle(c,"rank","Enemy rank","Boss, Elite, Rare and Rare elite")
                toggle(c,"weak","Vulnerability","Displays explicit school vulnerability or a uniquely lowest reported resistance.")
                toggle(c,"buffs","Buff row")
                toggle(c,"debuffs","Debuff row")
                toggle(c,"times","Time remaining")
                item("Detail preset",({"Balanced","Level only","My effects","Detailed"})[c.detail or 1],function(d)
                    change(function()
                        c.detail=((c.detail or 1)-1+d)%4+1
                        c.level=true;c.delta=c.detail~=2;c.rank=c.detail~=2
                        c.buffs=c.detail==1 or c.detail==4;c.debuffs=c.detail~=2
                        c.weak=c.detail~=2;c.times=c.detail~=2;c.mine=c.detail==3
                        c.limit=({5,1,3,7})[c.detail];c.size=({24,20,20,28})[c.detail]
                    end)
                end,"Balanced, level only, my effects, detailed")
                UI.choice(items,{"Balanced","Level only","My effects","Detailed"},c.detail)
                local effects={"Both","Debuffs only","Buffs only","None"}
                selectOpt(c,"targetEffects","Target icons",effects)
                selectOpt(c,"otherEffects","Nearby icons",effects)
                selectOpt(c,"iconMode","Icon style",{"Compact row","Two rows","Plain rows"})
                numberOpt(c,"badMax","Debuff limit",1,10,1)
                numberOpt(c,"goodMax","Buff limit",1,10,1)
                toggle(c,"badFirst","Debuffs first")
                toggle(c,"timedOnly","Timed effects only")
                toggle(c,"stacks","Stack counts")
                numberOpt(c,"expire","Timer below",0,15,1," sec")
                numberOpt(c,"zoom","Icon crop",0,18,1,"%")
                numberOpt(c,"dimIcons","Icon brightness",35,100,5,"%")
                selectOpt(c,"buffTint","Buff stripe",colorsList)
                selectOpt(c,"badTint","Debuff stripe",colorsList)
                toggle(c,"commonRanks","Normal ranks","Also label normal, trivial and minor creatures.")
                note="Compact icons are 5 px smaller. Timer 0 shows all durations."
            end
            toggle(c,"combat","Combat only")
        else
            numberOpt(c,"width","Width",218,400,8)
            if key=="target" then
                toggle(c,"sideDebuffs","Target debuffs")
                toggle(c,"debuffBelow","Below target","Wrap below the frame using player debuff direction and spacing. Turn off for side placement.")
                toggle(c,"sideMine","Only mine / pet")
                if not c.sideMine then toggle(c,"sidePriority","Keep mine when full") end
                numberOpt(c,"sideCount","Debuff limit",1,10,1)
                numberOpt(c,"sideSize","Debuff size",18,36,1," px")
                toggle(c,"sideTimers","Debuff timers")
                toggle(c,"rankBadge","Rank highlight")
                toggle(c,"danger","Danger warning","Flag bosses, skull levels and enemies above your level threshold.")
                numberOpt(c,"dangerGap","Levels above",1,10,1)
            end
            toggle(c,"portrait","Portrait");toggle(c,"power","Resource")
            toggle(c,"percent","Percentages");toggle(c,"cast","Cast progress")
            if key=="pet" then
                toggle(c,"petTarget","Pet target")
                if UI.class=="HUNTER" then toggle(c,"mood","Pet happiness") end
                item("Commands","Pet actions",function() UI.openPage("Pet actions") end,"Configure the pet action bar.",true)
            end
            if key=="player" then toggle(c,"headerCast","Cast in header","Temporarily use the name row so health, mana and buffs stay in place.") end
            toggle(c,"shield","Known absorbs","Show remaining damage absorption and a cyan line. Only reported shields are shown.");selectOpt(c,"color","Health color",colorsList)
            toggle(c,"heals","Incoming heals","Add a lighter bar for incoming healing when data is available.")
            toggle(c,"combat","Combat only")
            local formats={"Current / max","Current","Percent","Current + %","Missing","Off"}
            local align={"Left","Center","Right"}
            local colors={"Automatic"}
            for _,color in ipairs(colorsList) do colors[#colors+1]=color end
            numberOpt(c,"hpHeight","Health height",10,42,1," px")
            numberOpt(c,"mpHeight","Power height",6,36,1," px")
            numberOpt(c,"rowGap","Bar spacing",0,12,1," px")
            toggle(c,"powerFirst","Power on top")
            numberOpt(c,"trackOpacity","Empty track",0,100,5,"%")
            selectOpt(c,"mpTint","Power color",colors)
            toggle(c,"dynamicHP","Health by %","Green above 55%, orange below and red at 25%. Vitals tint and low warnings take precedence.")
            selectOpt(c,"hpFormat","Health numbers",formats)
            selectOpt(c,"mpFormat","Power numbers",formats)
            toggle(c,"compactBars","Short numbers")
            toggle(c,"hpLabel","Show HP label")
            toggle(c,"mpLabel","Power name")
            selectOpt(c,"hpAlign","Health align",align)
            selectOpt(c,"mpAlign","Power align",align)
            selectOpt(c,"hpInk","Health text",colorsList)
            selectOpt(c,"mpInk","Power text",colorsList)
            numberOpt(c,"hpSize","Health font",9,24,1," px")
            numberOpt(c,"mpSize","Power font",9,24,1," px")
            selectOpt(c,"typeface","Number font",{"Consolas","Friz","Arial Narrow"})
            toggle(c,"outlineBars","Outline numbers")
            item("Bar effects","Vitals",function()
                UI.vitalIndex=key=="player" and 1 or key=="target" and 3 or key=="focus" and 4 or 5
                UI.vitalBar=1;UI.openPage("Vitals")
            end,"Animate and style health and resource bars.",true)
            note="Text fits the bar height. Vitals controls effects and tint."
        end
        toggle(c,"minimal","Minimalist")
        for _,axis in ipairs({"x","y"}) do
            local width=axis=="x" and UIParent:GetWidth() or UIParent:GetHeight()
            item(axis=="x" and "Center X" or "Top Y",math.floor(c[axis]*width+.5).." px",function(d)
                change(function() if key=="progress" or key=="quests" or key=="run" then c.dock=false elseif shared.section=="Action bars" then c.flow=false end;h.dockLinks[key]=nil;c[axis]=clamp(c[axis]+d/width,0,1) end)
            end)
        end
        item("Align","Center X",function() change(function() if key=="progress" or key=="quests" or key=="run" then c.dock=false elseif shared.section=="Action bars" then c.flow=false end;h.dockLinks[key]=nil;c.x=.5 end) end,"Center horizontally",true)
    elseif shared.section=="Cooldowns" then
        local fx=h.cooldownFx
        selectOpt(fx,"curve","Icon fade",{"Linear","Smooth","Late rise","Static dim","Off"})
        numberOpt(fx,"floor","Start brightness",5,100,1,"%")
        toggle(fx,"glow","Ready glow","Briefly light the border when a spell becomes ready.")
        selectOpt(fx,"color","Glow color",colorsList)
        numberOpt(fx,"strength","Glow intensity",5,100,5,"%")
        numberOpt(fx,"length","Glow duration",150,2000,50," ms")
        item("Restore defaults","Reset effects",function()
            change(function() h.cooldownFx=layoutDefaults().hud.cooldownFx end)
        end,"Reset only the cooldown animation controls.",true)
        note="Live 3s preview. Apply to save for this character."
    elseif shared.section=="Inventory" then
        local bag=h.inventory
        item("Live preview","Toggle bags",function()
            UI.toggleBags()
            UI.updateExtras(true)
        end,"Open your actual inventory. Item use and dragging are live.",true)
        toggle(bag,"enabled","Custom inventory")
        toggle(bag,"grid","Category tabs","Show filters for Gear, Use, Quest, Other and Slots.")
        selectOpt(bag,"view","Layout",UI.itemViews)
        selectOpt(bag,"itemStyle","Item style",UI.itemStyles)
        toggle(bag,"affixMarks","Affix marks","Orange ! unknown, green + higher rank, blue A already learned. Search affix to find them.")
        selectOpt(bag,"order","Display order",{"Category","Quality","Name","Bag slot","Newest"})
        numberOpt(bag,"size","Item size",22,64,1," px")
        item("Columns",bag.columns==0 and "Auto" or bag.columns,function(d)
            change(function() bag.columns=(bag.columns+d)%21 end)
        end,"Limited to the space available. Zero uses automatic sizing.")
        numberOpt(bag,"gap","Spacing",1,10,1," px")
        numberOpt(bag,"scale","Scale",55,150,5,"%")
        toggle(bag,"fit","Fit to screen")
        selectOpt(bag,"skin","Background",{"Midnight","Astral","Jade","Graphite","Copper","Harbor","Ruby"})
        local accents={"Theme"}
        for _,color in ipairs(colorsList) do accents[#accents+1]=color end
        selectOpt(bag,"accent","Accent",accents)
        toggle(bag,"itemMenu","Middle-click item menu","Middle-click for favorites and deletion. Right-click uses, equips, opens or sells unprotected items.")
        toggle(bag,"allowDelete","Show Delete action","Only outside combat and vendors. Favorites must be unfavorited first.")
        toggle(bag,"boe","BoE badge","Binds when equipped. Search boe to find these items.")
        selectOpt(bag,"boeTint","BoE color",accents)
        toggle(bag,"bop","BoP badge","Binds when picked up. Already soulbound copies show Bound instead.")
        selectOpt(bag,"bopTint","BoP color",accents)
        toggle(bag,"soul","Soulbound badge","SB means soulbound. Account-bound items are excluded from AH.")
        selectOpt(bag,"soulTint","Soulbound color",accents)
        selectOpt(bag,"bindStyle","Binding badge style",UI.bindStyles)
        selectOpt(bag,"bindAnchor","Binding position",UI.bindAnchors)
        numberOpt(bag,"bindSize","Binding badge size",8,14,1," px")
        toggle(bag,"ahTab","Show AH tab","Likely auctionable gear based on its current binding. The auction house decides eligibility.")
        selectOpt(bag,"ahMode","AH gear",UI.ahModes)
        selectOpt(bag,"ahQuality","AH minimum quality",UI.ahGrades)
        toggle(bag,"ahPinned","Include favorites in AH","Favorites keep their vendor protection.")
        toggle(bag,"protectBoe","Protect BoE at vendors","Block sales of unbound BoE items through this inventory, even with badges off.")
        numberOpt(bag,"opacity","Opacity",40,100,5,"%")
        toggle(bag,"quality","Quality colors","Use item quality colors for borders and names. Off uses the panel accent.")
        toggle(bag,"levels","Gear item level")
        toggle(bag,"capacity","Free space")
        toggle(bag,"match","Hide nonmatches","Off keeps extra items dimmed while searching.")
        toggle(bag,"emptySlots","Empty slots in All")
        numberOpt(bag,"empty","Empty slot art",0,100,4,"%")
        item("Favorites","Open Pins",UI.openPins,"Manage favorites by exact item ID.",true)
        toggle(bag,"autoSort","Sort on open","Use DragonUI to organize all carried items when you open all bags.")
        item("Restore defaults","Reset bags",function()
            change(function() h.inventory=layoutDefaults().hud.inventory end)
        end,"Reset inventory appearance for this character.",true)
        local tabs=UI.bagTabNames
        local id=UI.editBagTab or 1
        item("Edit tab",tabs[id],function(d)
            UI.editBagTab=(id-1+d)%#tabs+1;shared.render()
        end,"Choose which tab to customize.")
        UI.choice(items,tabs,id);items[#items].topic="Inventory tab bar"
        if id==9 then toggle(bag,"ahTab","AH visible")
        else toggle(bag.tabHidden,id,"Hide "..tabs[id],"If every tab is hidden, Main stays available.") end
        local order=UI.bagOrder(bag)
        local token=("%X"):format(id)
        local pos=order:find(token,1,true)
        item("Tab position",pos,function(d)
            change(function()
                local stripped=order:gsub(token,"")
                local n=(pos-1+d)%#tabs+1
                bag.tabOrder=stripped:sub(1,n-1)..token..stripped:sub(n)
            end)
        end)
        UI.choice(items,{"1","2","3","4","5","6","7","8","9","10"},pos)
        toggle(bag.tabCompact,id,"Short label")
        local tint=bag.tabTint[id] or 1
        item("Tab color",accents[tint],function(d)
            change(function() bag.tabTint[id]=(tint-1+d)%#accents+1 end)
        end)
        UI.choice(items,accents,tint)
        selectOpt(bag,"tabFirst","Open on",tabs)
        selectOpt(bag,"tabStyle","Tab style",{"Filled","Underline","Minimal"})
        numberOpt(bag,"tabGap","Tab spacing",0,8,1," px")
        numberOpt(bag,"tabWidth","Wrap below",42,96,2," px")
        toggle(bag,"separateTomes","Separate tomes","Keep Echo tomes off Main and ordinary categories while the Tomes tab is visible.")
        selectOpt(bag,"tomeFilter","Tome status",UI.tomeFilters)
        item("Reset tab bar","Reset",function()
            change(function()
                local base=layoutDefaults().hud.inventory
                for _,k in ipairs({"tabOrder","tabHidden","tabTint","tabCompact","tabFirst","tabStyle","tabGap","tabWidth","separateTomes","tomeFilter","ahTab","grid"}) do bag[k]=base[k] end
            end)
        end,nil,true)
        note="Drag header to move. Resize from any edge."
    elseif shared.section=="Bags & menu" and UI.menuPick then
        local menu,i=h.shortcuts,UI.menuPick
        local opt=UI.tileOptions(menu,i)
        local accents={"Theme"}
        for _,color in ipairs(colorsList) do accents[#accents+1]=color end
        item("Button",UI.shortcuts[i][2],function(d)
            UI.menuPick=(i-1+d)%#UI.shortcuts+1;shared.render()
        end,"Click a menu button or cycle here. Select Bags & menu again for shared settings.")
        UI.choice(items,UI.shortcuts,i,2)
        selectOpt(opt,"style","Display",{"Icon + text","Icon only","Text only"})
        numberOpt(opt,"size","Icon size",18,72,1," px")
        item("Scale",math.floor(opt.scale*100+.5).."%",function(d)
            change(function() opt.scale=clamp(math.floor(opt.scale*100+.5)+5*d,50,175)/100 end)
        end)
        numberOpt(opt,"width","Label width",44,180,4," px")
        numberOpt(opt,"textHeight","Text tile height",18,72,1," px")
        numberOpt(opt,"labelSize","Font size",9,22,1," px")
        item("Copy style","Copy",function()
            UI.tileClip=UI.readTileStyle(h,i);shared.render()
        end,"Copy dimensions, text, colors, stripe and Looks.",true)
        item("Paste style",UI.tileClip and UI.shortcuts[UI.tileClip.source][2] or "Copy first",function()
            if UI.tileClip then change(function() UI.writeTileStyle(h,i,UI.tileClip) end) end
        end,"Apply the copied appearance to this shortcut.",true)
        item("Apply to all","This style",function()
            change(function()
                local v=UI.readTileStyle(h,i)
                for n=1,#UI.shortcuts do if n~=i then UI.writeTileStyle(h,n,v) end end
            end)
        end,"Use this button's style on all shortcuts. Keeps actions, placement and tooltips.",true)
        selectOpt(opt,"accent","Accent",accents)
        local inks={"Inherit"}
        for _,name in ipairs(colorsList) do inks[#inks+1]=name end
        selectOpt(opt,"textColor","Button text",inks)
        toggle(opt,"colored","Tint label")
        numberOpt(opt,"opacity","Opacity",20,100,5,"%")
        selectOpt(opt,"typeface","Typeface",{"Consolas","Friz","Arial Narrow"})
        toggle(opt,"outline","Outline text");toggle(opt,"stripe","Accent stripe")
        numberOpt(opt,"crop","Icon zoom",0,20,1,"%")
        if i==12 then toggle(opt,"freeSpace","Free space") end
        toggle(menu.muted,i,"Hide button")
        item("Placement",menu.offsets[i] and "Dock" or "Docked",function()
            change(function() menu.offsets[i]=nil end)
        end,"Drag away to place independently.",true)
        item("Reset style","Use defaults",function() change(function()
            menu.items[i]=nil;h.surfaces["menu"..i]=UI.surfaceConfig(1)
        end) end,"Reset this button only. Keeps its placement.",true)
        item("Shared settings","All buttons",function() UI.menuPick=nil;UI.scrollRequest=0;shared.render() end,"Return to menu defaults.",true)
        note="Copy appearance, select a button, then paste."
    elseif shared.section=="Bags & menu" then
        local bag,menu=h.inventory,h.shortcuts
        local accents={"Theme"}
        for _,color in ipairs(colorsList) do accents[#accents+1]=color end
        selectOpt(menu,"style","Menu style",{"Icons + text","Icons only","Text only"})
        numberOpt(bag,"scale","Bag scale",55,150,5,"%")
        item("Edit button","Choose",function() UI.menuPick=1;UI.scrollRequest=0;shared.render() end,"Style one button independently.",true)
        toggle(bag,"fit","Fit to screen")
        numberOpt(bag,"opacity","Background",40,100,5,"%")
        numberOpt(bag,"empty","Empty slot art",0,100,4,"%")
        selectOpt(bag,"accent","Bag accent",accents)
        toggle(bag,"grid","Category tabs","Group items for display only. Slots shows every bag space.")
        numberOpt(bag,"gap","Item spacing",1,8,1," px")
        toggle(menu,"enabled","Menu tiles","Requires Bags and menu in Clean view.")
        toggle(bag,"enabled","Custom inventory")
        numberOpt(menu,"size","Tile size",22,55,1," px")
        numberOpt(menu,"gap","Tile spacing",0,14,1," px")
        numberOpt(menu,"columns","Columns",1,#UI.shortcuts,1)
        selectOpt(menu,"accent","Tile accent",accents)
        local inks={"Inherit"}
        for _,name in ipairs(colorsList) do inks[#inks+1]=name end
        selectOpt(menu,"textColor","Button text",inks)
        numberOpt(menu,"opacity","Tile opacity",30,100,5,"%")
        item("Reset positions","Dock all",function() change(function() menu.offsets={} end) end,"Return tiles to the lower right.",true)
        for i,spec in ipairs(UI.shortcuts) do toggle(menu.muted,i,"Hide "..spec[2]) end
        toggle(menu,"align","Align nearby tiles","Keep adjacent menu labels and underlines in line. Hold Alt when dropping a tile to leave it free.")
        numberOpt(h,"hoverFade","Button fade",0,250,10," ms")
        note="Unlock, drag a tile or right-click to dock."
    elseif shared.section=="Experimental" then
        local active=UI.weatherHidden()
        item("Hide falling snow",active and shared.mint.."On" or muted.."Off",function()
            UI.setWeather(not UI.weatherHidden())
            UI.sync()
        end,"Sets weather density to zero for snow and rain. Event snow may remain visible. Turn off to restore your previous density.",true)
        items[#items].switch=true;items[#items].on=active
        item("Weather density",UI.weatherDensity() or "Unavailable",function() UI.sync() end,
            "Live client value. Zero requests no precipitation. Click to refresh.",true)
        note="Also affects rain. Changes save immediately."
    elseif shared.section=="HUD tools" then
        item("Native WoW UI",UI.betaHidden and shared.mint.."Restore native HUD" or gold.."Hide native HUD",
            UI.betaToggle,"Keep EchoLedger, live aura icons and interactive windows. Toggle again or use /reload to recover. Changes are immediate and session-only.",true)
        item("All UI incl. Ledger","Hide for 15 seconds",UI.betaPreview,
            "Temporarily hide UIParent, including this menu. Toggle UI brings it back early.",true)
        item("Layout draft","Put all elements",UI.putAll,
            "Place all HUD panels. Missing units and skills use previews. Apply saves placement. Cancel restores your layout.",true)
        item("Quick switch","Stock UI + reload",EchoLedgerSwitch,
            "Pause EchoLedger for this character. Type /ledger switch to return. Both switches reload the UI.",true)
        item("HUD check","Check now",UI.checkHUD,"Recheck native frames and blocked Ledger panels.",true)
        note="Visibility switches are immediate. Apply saves panel placement."
    elseif shared.section=="Class UI" then
        if not UI.presetClass then UI.presetClass=UI.myClassIndex() end
        item("Class elements",UI.previewParts and "Hide class previews" or "Show all on HUD",function()
            if UI.previewParts then UI.showParts(nil) else UI.showParts(0) end
        end,"Drag panels on the HUD. Scroll to resize. Click a panel for settings.",true)
        local index=(UI.previewParts or 0)+1
        item("Display class",UI.classChoices[index],function(d)
            local selected=(index-1+d)%#UI.classChoices
            if selected>0 then UI.presetClass=selected end
            UI.showParts(selected)
        end,"Select a class or all ten. Only edited panels are saved.")
        items[#items].choices=UI.classChoices;items[#items].index=index
        item("Class actions","Enable my controls",UI.enableControls,
            "Enable your class ability row, including pet commands for pet classes. Apply and lock to cast.",true)
        item("Quick bind","Hover + press key",function() UI.quickBind() end,
            "Bind your enabled class buttons and action bars. Enter stages changes, Esc cancels.",true)
        item("Class preset",UI.presetNames[UI.presetClass],function(d)
            UI.presetClass=(UI.presetClass-1+d)%10+1;shared.render()
        end)
        UI.choice(items,UI.presetNames,UI.presetClass)
        item("Preview layout","Try preset",UI.tryClass,"Preview this class only. Apply saves it for matching characters.",true)
        note=UI.classFocus[UI.presetClass].."   /   Apply saves for this class."
    elseif shared.section=="Original UI" then
        item("Clean view","Replace HUD",function() change(function()
            h.replace=true;h.barsOnly=false;h.nameplates.enabled=true
            for _,g in ipairs(nativeGroups) do h.original[g[1]]=true end
        end) end,"Replace panels and theme the live game controls.",true)
        item("Show originals","Restore",function() change(function() h.original={};h.replace=false;h.barsOnly=false;h.nameplates.enabled=false;h.map.hidden=true;h.run.hidden=true;h.auraStyle.position=nil end) end,"Restore all groups",true)
        for _,group in ipairs(nativeGroups) do toggle(h.original,group[1],(h.replace and "Use " or "Hide ")..group[1]) end
        toggle(h,"replace","Replacements","Use Echo Ledger displays and styling for selected groups instead of hiding them.")
        toggle(h,"cleanTimers","Cooldown text","Show remaining seconds on styled action buttons.")
        toggle(h,"nativeMoves","Move DragonUI","Include original DragonUI handles with Unlock. Uses DragonUI's own profile.")
        note="Use /ledger restore to recover native frames."
    elseif shared.section=="Chat" then
        local chat=h.chat
        toggle(chat,"enabled","Custom chat")
        toggle(chat,"hideOld","Hide original","Use only the Echo Ledger chat and typing field.")
        toggle(chat,"shortTags","Short tags","Show [W6] for channel 6 World and [TX] for Torment X.")
        selectOpt(chat,"rowStyle","Messages",{"Classic","Alternating","Channel rail","Dividers","Channel tint"})
        selectOpt(chat,"itemStyle","Linked items",UI.itemStyles)
        selectOpt(chat,"theme","Background",{"Midnight","Lagoon","Ember","Amethyst","Pine","Onyx","Cobalt","Wine","Slate"})
        selectOpt(chat,"accent","Accent",colorsList)
        numberOpt(chat,"alpha","Opacity",0,100,5,"%")
        selectOpt(chat,"font","Font",{"Consolas","Friz","Arial Narrow"})
        numberOpt(chat,"size","Text size",10,24,1," px")
        toggle(chat,"shadow","Soft shadow","A single shadow for readability, without drawing names twice.")
        toggle(chat,"fade","Fade messages")
        numberOpt(chat,"seconds","Time visible",5,300,5," sec")
        toggle(chat,"all","Extra windows")
        toggle(chat,"minimal","Minimalist")
        toggle(chat,"tabs","Channel tabs")
        toggle(chat,"unique","Unique names")
        selectOpt(chat,"friendColor","Friends",colorsList)
        selectOpt(chat,"guildColor","Guild / clan",colorsList)
        selectOpt(chat,"worldColor","World label",colorsList)
        numberOpt(chat,"width","Width",250,850,10," px")
        numberOpt(chat,"height","Height",90,500,10," px")
        numberOpt(chat,"spacing","Line gap",0,10,1," px")
        note="Drag with Unlock. Scroll to browse messages."
    elseif shared.section=="Looks" then
        UI.lookIndex=UI.lookIndex or 1
        local entry=UI.lookTargets[UI.lookIndex]
        local id=entry[1];local look=h.surfaces[id]
        item("Panel",entry[2],function(d)
            UI.lookIndex=(UI.lookIndex-1+d)%#UI.lookTargets+1;shared.render()
        end,"Choose a panel, or click it on the HUD and press Looks.")
        UI.choice(items,UI.lookTargets,UI.lookIndex,2)
        item("Preset",UI.surfaces[look.preset][1],function(d)
            change(function() h.surfaces[id]=UI.surfaceConfig((look.preset-1+d)%#UI.surfaces+1) end)
        end,"Original returns control to the panel's own options.")
        UI.choice(items,UI.surfaces,look.preset,1)
        if look.preset~=1 then
            local colors={"Theme"};for _,color in ipairs(colorsList) do colors[#colors+1]=color end
            selectOpt(look,"accent","Accent",colors)
            selectOpt(look,"edge","Border",{"None","Top","Outline","Corners","Left"})
            numberOpt(look,"weight","Thickness",1,4,1," px")
            numberOpt(look,"shade","Background",0,100,5,"%")
            selectOpt(look,"motion","Motion",{"Still","Pulse","Sweep"})
            selectOpt(look,"trigger","Animate",{"Always","In combat","On hover","Low health"})
            numberOpt(look,"strength","Border opacity",10,100,5,"%")
            numberOpt(look,"speed","Speed",25,200,5,"%")
        end
        item("Same group","Copy look",function() change(function()
            for _,other in ipairs(UI.lookTargets) do
                if other[3]==entry[3] then h.surfaces[other[1]]=copy(look) end
            end
        end) end,"Copy to other panels in "..entry[3]..".",true)
        item("Entire HUD","Copy look",function() change(function()
            for key in pairs(h.surfaces) do h.surfaces[key]=copy(look) end
        end) end,"Only the surface style changes. Undo restores the previous appearance.",true)
        item("Copy look","Copy",function()
            UI.lookClip={name=entry[2],look=copy(look)};shared.render()
        end,"Copy this panel's background, edges and animation.",true)
        item("Paste look",UI.lookClip and UI.lookClip.name or "Copy first",function()
            if UI.lookClip then change(function() h.surfaces[id]=copy(UI.lookClip.look) end) end
        end,"Use the copied look without moving this panel.",true)
        note="Original uses the panel's own colors."
    elseif shared.section=="Vitals" then
        local targets={"player","stats","target","focus","pet"}
        local names={"Player","Character","Target","Focus","Pet"}
        UI.vitalIndex=UI.vitalIndex or 1;UI.vitalBar=UI.vitalBar or 1
        local id=targets[UI.vitalIndex]
        local pair=h.vitalFX[id]
        local index=UI.vitalBar
        local v=pair[index]
        item("Panel",names[UI.vitalIndex],function(d)
            UI.vitalIndex=(UI.vitalIndex-1+d)%#targets+1;shared.render()
        end)
            UI.choice(items,names,UI.vitalIndex)
        item("Bar",index==1 and "Health" or "Resource",function() UI.vitalBar=3-index;shared.render() end,"Resource follows mana, energy, rage or focus.")
        UI.choice(items,{"Health","Resource"},index)
        item("Preset",UI.vitalLooks[v.preset][1],function(d)
            change(function() pair[index]=UI.makeVital((v.preset-1+d)%#UI.vitalLooks+1) end)
        end,"Choose a starting look for just this bar.")
        UI.choice(items,UI.vitalLooks,v.preset,1)
        item("Test changes","Play 6 sec",function()
            UI.vitalStart=GetTime();UI.vitalTest=id;updateWidgets();shared.statsUpdate()
        end,"Preview a loss and recovery on the selected panel.",true)
        local colors={"Automatic"};for _,color in ipairs(colorsList) do colors[#colors+1]=color end
        selectOpt(v,"tint","Fill color",colors)
        selectOpt(v,"finish","Finish",{"Flat","Glass","Blocks","Neon","Fine line"})
        selectOpt(v,"motion","Animation",{"None","Loss trail","Flash","Sweep","Trail + sweep","Pulse"})
        numberOpt(v,"strength","Intensity",0,100,5,"%")
        numberOpt(v,"speed","Speed",25,200,5,"%")
        numberOpt(v,"brightness","Brightness",40,165,5,"%")
        numberOpt(v,"segments","Segments",0,20,1)
        toggle(v,"warning","Low warning")
        numberOpt(v,"threshold","Low at",0,90,5,"%")
        item("Other bar","Copy style",function() change(function() pair[3-index]=copy(v) end) end,"Copy to the other bar on this panel.",true)
        item("All panels","Copy this bar",function() change(function()
            for _,p in pairs(h.vitalFX) do p[index]=copy(v) end
        end) end,"Copy only this health or resource style to all five panels.",true)
        local fx=h.healFX
        selectOpt(fx,"mode","Healing numbers",{"Off","Done + received","Received","To others"})
        item("Preview heals","Play",function()
            EchoLedgerHealNotice("sample","Kora",false,780,140,false,"Healing Wave",true)
            EchoLedgerHealNotice("me",nil,true,1240,0,true,"Riptide",true)
        end,"Sample healing only. No meter data is recorded.",true)
        selectOpt(fx,"side","Heal position",{"Right of player","Left of player","Above center"})
        numberOpt(fx,"size","Heal text",11,30,1," px")
        toggle(fx,"motion","Float upward")
        selectOpt(fx,"tint","Heal color",colorsList)
        selectOpt(fx,"crit","Critical heal",colorsList)
        toggle(fx,"over","Show overheal","OH is healing beyond missing health.")
        toggle(fx,"spell","Spell names")
        numberOpt(fx,"duration","Heal duration",5,35,1," x 0.1s")
        numberOpt(fx,"merge","Combine ticks",0,10,1," x 0.1s")
        numberOpt(fx,"minimum","Minimum heal",1,1001,10)
        selectOpt(fx,"prediction","Incoming fill",colorsList)
        numberOpt(fx,"opacity","Incoming opacity",10,100,5,"%")
        note="Healing display applies across panels. OH = overheal."
    elseif shared.section=="Buffs" then
        local a=h.auraStyle
        toggle(h.original,"Buffs",h.replace and "Style buffs" or "Hide originals")
        selectOpt(a,"style","Borders",{"Accent","Outline","Dark","None"})
        local colors={"Theme"};for _,color in ipairs(colorsList) do colors[#colors+1]=color end
        selectOpt(a,"accent","Accent",colors)
        toggle(a,"timers","Time inside icon");toggle(a,"line","Duration line")
        toggle(a,"stacks","Stack count");toggle(a,"arrow","Collapse arrow")
        numberOpt(a,"size","Text size",8,15,1," px");numberOpt(a,"zoom","Icon crop",0,20,1,"%")
        item("Position","Reset",function() change(function() a.position=nil end) end,"Restore the original buff position.",true)
        selectOpt(a,"buffFlow","Buffs grow",{"Right","Left"})
        selectOpt(a,"debuffFlow","Debuffs grow",{"Right","Left"})
        numberOpt(a,"width","Box width",64,1200,8," px")
        numberOpt(a,"height","Box height",40,800,8," px")
        numberOpt(a,"iconSize","Max icon size",16,64,2," px")
        numberOpt(a,"gap","Icon gap",0,15,1," px")
        item("Reset box","Default size",function() change(function()
            a.width=248;a.height=88;a.gap=4;a.iconSize=30;a.scale=1
        end) end,"Restore the box dimensions.",true)
        note="Drag box edges to resize. Icons wrap to fit."
    elseif shared.section=="Style" then
        selectOpt(h,"accent","Accent",colorsList)
        selectOpt(h,"font","Typeface",{"Consolas","Friz Quadrata","Arial Narrow"})
        numberOpt(h,"size","Text size",10,14,1," px")
        selectOpt(h,"texture","Bar texture",themes);numberOpt(h,"opacity","Background",10,100,5,"%")
        toggle(h,"edge","Borders");numberOpt(h,"low","Low health",5,90,5,"%")
        toggle(h,"animations","Expiry pulse");toggle(h,"sound","Expiry sound")
        toggle(h,"minimal","Minimalist all","Reduce decoration across all Echo Ledger panels.")
        toggle(h,"grid","Alignment grid");numberOpt(h,"snap","Snap interval",0,32,1," px")
        local tints={"Automatic"}
        for _,label in ipairs(colorsList) do tints[#tints+1]=label end
        selectOpt(h,"healthTint","Stats health",tints)
        selectOpt(h,"powerTint","Resource color",tints)
        numberOpt(h,"hoverFade","Button fade",0,250,10," ms")
        note="Drag panels or use position controls on each tab."
    elseif shared.section=="Watch list" then
        for i,id in ipairs(h.watch) do
            local name=id>0 and GetSpellInfo(id)
            item("Spell "..i.."   "..id,name or "Set ID",function()
                local entry=shared.edit.entry
                entry.index=i;entry:ClearAllPoints();entry:SetPoint("CENTER",shared.edit.rows[i].value,"CENTER")
                entry:SetFrameLevel(shared.edit.rows[i].value:GetFrameLevel()+5)
                entry:SetText(tostring(id));entry:Show();entry:SetFocus();entry:HighlightText()
            end,"Enter spell ID or zero to clear",true)
        end
        item("Reset spells",UI.className,function() change(function() h.watch=UI.classWatch() end) end,"Restore the six class defaults.",true)
        note="Enter an ID, press Enter. Zero clears a slot."
    elseif shared.section=="Stat order" then
        selectOpt(shared.db,"page","Page",shared.pageNames())
        local order=h.order[shared.db.page]
        local hidden=h.hiddenStats[shared.db.page]
        for i,id in ipairs(order) do
            item(labels[id] or ("Stat "..id),hidden[id] and "Hidden" or shared.mint.."Visible",function(d)
                change(function()
                    if d==0 then hidden[id]=not hidden[id]
                    else local j=clamp(i+d,1,8);order[i],order[j]=order[j],order[i] end
                end)
            end,"Click to show or hide. Use - or + to reorder.")
        end
        note="Click visibility. Use - / + to reorder."
    elseif shared.section=="Presets" then
        UI.presetRows(item,items)
        note="Apply saves presets and layout. Cancel discards both."
    elseif shared.section=="Profiles" then
        item("First layout","Restore",function() restore(UI.saved.originalUI) end,"Preview original character layout",true)
        item("Applied layout","Restore",function() restore(UI.saved) end,"Discard draft changes",true)
        item("Class preset","Try layout",function()
            local v=layoutDefaults()
            UI.preserveActions(v.hud)
            for _,k in ipairs({"player","target","alerts","plates"}) do v.hud[k].hidden=false end
            v.hud.player.color=UI.classSpec[1];v.hud.classHUD.mode=2;v.hud.target.color=5
            v.hud.player.y=.61;v.hud.target.y=.61
            v.hud.alerts.y=.72
            restore(v)
        end,"Preview player, target, timers and debuffs",true)
        for i=1,3 do
            local v=UI.slots[i]
            item("Slot "..i,v and "Preview" or "Empty",function() if v then restore(v) end end,"Load this character's saved layout",true)
            item("Store draft",v and "Replace "..i or "Save "..i,function()
                UI.slots[i]=snapshot(shared.db);shared.render()
            end,"Writes only when you Apply. Cancel keeps old slots.",true)
        end
        note="Only this character. Slots save with Apply."
    end
    if shared.section=="Target" or shared.section=="Nameplates" or shared.section=="Debuffs" then
        item("Debuff priority","Edit list",function() UI.openPriority(false) end,"Rank effects by name or spell ID. Add from your target or use /ledger priority.",true)
        items[#items].topic="Debuff priority"
    end
    if shared.section=="Buffs" then
        item("Buff priority","Edit list",function() UI.openPriority(true) end,"Style and sort player buffs. Shortcut /ledger buffprio.",true)
        items[#items].topic="Buff priority"
    end
    if shared.section=="Target" or shared.section=="Focus" then rankOptions(false) end
    if shared.section=="Inventory" or shared.section=="Meter" or shared.section=="Minimap" then
        local label=shared.section=="Inventory" and "Anvil" or shared.section=="Meter" and "Echo impact" or "Portals"
        item("Astral settings",label,function() UI.astralSettings(label) end,"Jump to the matching Astral options.",true)
        items[#items].topic="Related settings"
    end
    return items,note
end

shared.panelSettings=panelSettings
end)
