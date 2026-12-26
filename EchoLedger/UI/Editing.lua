EchoLedgerModule("Editing", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local copy=shared.copy
local keys=shared.keys
local snapshot=shared.snapshot
local show=shared.show
local locked=shared.locked
local barSlots=shared.barSlots
local cfg=shared.cfg
local learnedTotems=shared.learnedTotems
local sourceButton=shared.sourceButton
local slotID=shared.slotID
local report=shared.report
local nativeGroups=shared.nativeGroups
local applyLayout=shared.applyLayout
local mapping=shared.mapping
local valid=shared.valid
local change=shared.change
local sampleData=shared.sampleData
local layoutGrid=shared.layoutGrid
local control=shared.control
local buildEditor=shared.buildEditor
local panelSettings=shared.panelSettings

-- Settings callbacks can edit a snapshot while combat keeps the real HUD, chat,
-- spell buttons and fight counters. Always restore the live database on error.
function UI.editorCall(fn,...)
    local d=UI.combatDraft
    if not d or UI.saved then return fn(...) end
    local live=shared.db
    UI.saved=live;shared.db=d.view
    local ok,result=pcall(fn,...)
    shared.db=live;UI.saved=nil
    if not UI.combatDraft then UI.finishQueuedLayout() end
    if not ok then error(result) end
    return result
end
local function values(source)
    local t=snapshot(source)
    t.saveCombat=source.saveCombat or false
    return t
end
-- Merge only edits. Changes made to the running HUD during combat win on
-- untouched fields (for example the selected meter period and active Call).
local function mergeEdits(dst,base,view)
    for k,v in pairs(view) do
        if type(v)=="table" and type(base[k])=="table" and type(dst[k])=="table" then
            mergeEdits(dst[k],base[k],v)
        elseif v~=base[k] then dst[k]=copy(v) end
    end
    for k in pairs(base) do if view[k]==nil then dst[k]=nil end end
end
function UI.finishQueuedLayout()
    local d=UI.queuedLayout
    if not d or locked() then return end
    UI.queuedLayout=nil
    mergeEdits(shared.db,d.base,d.view)
    shared.db.layoutSlots=d.slots;shared.db.namedPresets=d.presets
    if d.parts then EchoLedgerClassLayouts=d.parts end
    UI.pending=true
    if UI.astralApplied then UI.astralApplied(true) end
    say("Combat settings applied.")
end
local function endDraft(commit)
    local d=UI.combatDraft
    if not d then return end
    UI.combatDraft=nil
    if commit then
        d.slots=UI.slots;d.presets=UI.presets;d.parts=UI.classDraft
        UI.queuedLayout=d
    end
    UI.undo=nil;UI.slots=nil;UI.presets=nil;UI.classDraft=nil;UI.partPick=nil;UI.previewParts=nil
    UI.sample=false;UI.peek=false;UI.rankSample=nil;UI.groupPreview=nil;UI.groupPreviewActive=nil
    if shared.edit.scriptBox then shared.edit.scriptBox:Hide() end
    shared.edit.filter:ClearFocus();shared.edit.entry:ClearFocus();shared.edit.presetName:ClearFocus()
    shared.edit:Hide()
    if commit then
        if locked() then say("Settings queued for the end of combat.") end
        if not UI.saved then UI.finishQueuedLayout() end
    end
end
function UI.combatSettings()
    if not UI.saved or UI.combatDraft then return end
    local current=shared.db
    current.saveCombat=current.saveCombat or false
    local d={view=current,base=values(UI.saved)}
    local undo,slots,presets,parts=UI.undo,UI.slots,UI.presets,UI.classDraft
    local priority=UI.priorityPanel and UI.priorityPanel:IsShown()
    shared.close(false)
    UI.combatDraft=d;UI.undo=undo;UI.slots=slots;UI.presets=presets;UI.classDraft=parts
    shared.edit:Show();shared.render()
    if priority then UI.openPriority(UI.priorityPanel.buff) end
end
local function settings()
    local items,note=panelSettings()
    for _,v in ipairs(items) do
        if not v.choices and not v.switch then
            local plain=v.value:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            if plain=="On" or plain=="Off" then v.switch=true;v.on=plain=="On" end
        end
    end
    local key=mapping[shared.section]
    if shared.section=="Action bars" then
        key="bar"..(UI.barPick or 1)
        items[#items+1]={label="Quick bind",value="Start",action=true,fn=function() UI.quickBind() end,
            tip="Hover over a hotbar or class button and press a key. Also available with /ledger bind."}
    elseif shared.section=="Totems" then key="totem"..(UI.selected or 1)
    elseif shared.section=="Bags & menu" and UI.menuPick then key="menu"..UI.menuPick
    elseif shared.section=="Party & raid" then key=UI.groupKey or "party"
    elseif shared.section=="Clean panels" then key=UI.panelID==2 and "pet" or "progress"
    elseif shared.section=="Looks" then key=UI.lookTargets[UI.lookIndex or 1][1]
    elseif shared.section=="Inventory" then key="inventory"
    elseif shared.section=="Dungeons" then key="dungeons"
    elseif shared.section=="Chat" then key="chat"
    elseif shared.section=="Buffs" then key="buffs"
    elseif shared.section=="Style" then key="editor" end
    local tips=shared.db.hud.tooltips
    if key and tips[key]~=nil and key~="map" then
        local on=tips[key]
        items[#items+1]={label="Tooltips",value=on and shared.mint.."On" or muted.."Off",switch=true,on=on,
            tip="Show details on hover for this element only.",
            fn=function() change(function() tips[key]=not tips[key] end) end}
    end
    return items,note
end
shared.render=function()
    if UI.combatDraft and not UI.saved then return UI.editorCall(shared.render) end
    if not UI.saved then return end
    shared.edit.entry:Hide();shared.edit.entry:ClearFocus()
    shared.edit.presetName:Hide();shared.edit.presetName:ClearFocus();UI.confirmPreset=nil
    if not UI.combatDraft then
    UI.groupPreview=shared.section=="Party & raid" and (UI.groupKey or "party") or shared.section=="Looks" and UI.lookTargets[UI.lookIndex or 1][1] or nil
    UI.groupPreviewActive=UI.groupPreview=="party" or UI.groupPreview=="raid" or UI.groupPreview=="group"
    for _,k in ipairs({"group","party","raid"}) do UI.drawGroup(UI.widgets[k]) end
    layoutGrid()
    if shared.section~="Class UI" then UI.previewParts=nil;UI.partPick=nil end
    UI.classLayout()
    end
    local items,note=settings()
    shared.edit.items=items;shared.edit.picker:Hide();shared.edit.picker.current=nil
    local filter=shared.edit.filter
    if filter.section~=shared.section then
        filter.busy=true;filter.section=shared.section;filter:SetText("");filter:ClearFocus()
        filter.found=nil;filter.index=nil;filter.hint:Show();filter.busy=nil
    end
    show(filter,shared.section~="Home");show(shared.edit.clearFilter,shared.section~="Home")

    if not UI.combatDraft then
    UI.runPreview=shared.section=="Dungeons" or shared.section=="HUD tools" and UI.sample
    UI.drawRun()
    UI.previewPlate(shared.edit,shared.section=="Nameplates" or shared.section=="Debuffs" or shared.section=="HUD tools" and UI.sample)
    elseif shared.edit.plateDemo then shared.edit.plateDemo:Hide() end
    caption(shared.edit.looks,shared.section=="Looks" and gold.."Back" or shared.mint.."Looks",shared.section=="Looks" and "Return to panel settings" or "Customize one panel's appearance")
    show(shared.edit.looks,shared.section=="Looks" or shared.section=="Style" or shared.section=="Vitals" or shared.section=="Party & raid" or mapping[shared.section]
        or (shared.section=="Bags & menu" and UI.menuPick) or shared.section=="Inventory" or shared.section=="Chat" or shared.section=="Clean panels" or shared.section=="Totems" or shared.section=="Action bars")
    show(shared.edit.cooldownDemo,shared.section=="Cooldowns")
    UI.settingGroups(items)
    shared.edit.list:layout(items)
    for name,b in pairs(shared.edit.nav) do
        caption(b,(name==shared.section and shared.mint or muted)..name,name)
        UI.chrome(b.bg,name==shared.section and "selected" or "control")
    end
    UI.renderHome()
    shared.edit.heading:SetText(shared.section=="Home" and shared.mint.."Modules" or shared.mint..shared.section.."|r")
    shared.edit.live:SetText(UI.peek and gold.."PREVIEW" or UI.sample and gold.."SAMPLE" or shared.mint.."LIVE")
    shared.edit.identity:SetText((UnitName("player") or "").."   /   "..select(2,UnitClass("player")))
    for i,row in ipairs(shared.edit.rows) do
        local v=items[i]
        if not v then row.option=nil;row.fn=nil;row.top=nil end
        show(row,v~=nil)
        if v then
            row.value.keepColor=true;row.name:SetText(v.label);caption(row.value,v.value,v.label,v.tip)
            row.fn=v.fn;row.center=shared.section=="Stat order" and i>1
            row.option=v
            local wide=v.switch or v.action
            local w=wide and 258 or v.choices and 224 or 190
            row.value:ClearAllPoints();row.value:SetPoint("TOPLEFT",(wide or v.choices) and 216 or 250,-3)
            row.value:SetWidth(w);row.value.label:SetWidth(w)
            show(row.track,v.switch);show(row.knob,v.switch)
            if v.switch then
                UI.chrome(row.value.bg,"alt")
                row.knob:ClearAllPoints();row.knob:SetPoint("TOPLEFT",v.on and 235 or 221,-7)
                if v.on then
                    row.track:SetTexture(.06,.43,.37,1);row.knob:SetTexture(.65,1,.9,1)
                else
                    row.track:SetTexture(.16,.21,.27,1);row.knob:SetTexture(.57,.65,.74,1)
                end
            else UI.chrome(row.value.bg,v.swatch or "control") end
            show(row.pick,v.choices);show(row.found,filter.found==i)
            show(row.inc,not wide and not v.choices);show(row.dec,not wide and not v.choices)
        end
    end
    shared.edit.note:SetText(muted..note)
    caption(shared.edit.hiddenPreview,UI.peek and gold.."Hide previews" or "Show hidden","Dimmed panels stay hidden after Apply")
    local query=(filter:GetText() or ""):find("%S")
    shared.edit.status:SetText(query and (filter.found and gold.."Enter for next" or muted.."No match") or muted.."Click HUD to edit")
    caption(shared.edit.preview,UI.sample and gold.."Show live" or "Sample data","Switch preview data")
    caption(shared.edit.undo,#UI.undo>0 and "Undo" or muted.."Undo","Undo the last layout change")
    local draft=UI.combatDraft
    show(shared.edit.preview,not draft);show(shared.edit.hiddenPreview,not draft)
    caption(shared.edit.apply,draft and locked() and gold.."Queue" or shared.mint.."Apply")
    if draft then
        shared.edit.live:SetText(gold.."DRAFT")
        shared.edit.note:SetText(muted.."Edit settings here. Secure layout changes wait for combat to end.")
        shared.edit.status:SetText(gold.."HUD stays live")
    else UI.scaleControls() end
end
function UI.sync(inventoryOnly)
    if not inventoryOnly then UI.followDocks() end
    if UI.saved then shared.render() end
end
shared.close=function(commit)
    if UI.combatDraft then endDraft(commit);return end
    if UI.meterMenu then UI.meterMenu:Hide() end
    if UI.inventoryMenu then UI.inventoryMenu:Hide() end
    if UI.paperMenu then UI.paperMenu:Hide() end
    if UI.spellbookMenu then UI.spellbookMenu:Hide() end
    UI.hideTrees()
    if UI.bindingMode then UI.endBinding(false) end
    if shared.edit and shared.edit.scriptBox then shared.edit.scriptBox:Hide() end

    if not UI.saved then return end
    if commit and locked() then return end
    UI.hideScale()
    if UI.moving then UI.finishMove(UI.moving) end
    if shared.meter.sizing then shared.meter:finishResize() end
    shared.edit.filter.section=nil;shared.edit.filter:ClearFocus()
    if commit then
        if UI.classDraft then EchoLedgerClassLayouts=UI.classDraft end
        local result=snapshot(shared.db)
        for _,k in ipairs(keys) do UI.saved[k]=result[k] end
        UI.saved.saveCombat=shared.db.saveCombat==true
        UI.saved.layoutSlots=UI.slots
        UI.saved.namedPresets=UI.presets
    end
    UI.classDraft=nil;UI.partPick=nil;UI.previewParts=nil;UI.rankSample=nil
    if UI.priorityPanel then UI.priorityPanel:Hide() end
    shared.db=UI.saved;UI.saved=nil;UI.undo=nil;UI.slots=nil;UI.sample=false;UI.peek=false;UI.vitalTest=nil;UI.previewCrowd=nil
    UI.presets=nil;shared.edit.presetName:ClearFocus();shared.edit.presetName:Hide()
    shared.edit.entry:ClearFocus();shared.edit:Hide();layoutGrid();shared.scroll=0;shared.resetUntil=0
    UI.scaleControls()
    applyLayout()
    if UI.astralApplied then UI.astralApplied(commit) end
    if commit then say("Layout saved for "..UnitName("player")..".") end
end
-- Capture only while the temporary binding overlay is visible. The draft
-- belongs to the overlay until Save, including when launched from the editor.
do
    local overlay
    local function paintKeys()
        local q=overlay
        for _,cell in ipairs(q.cells) do
            if cell.active then
                local hot=cell==q.hover
                local claimed=cell.native and q.assigned[cell.native]
                local key=cell.extra or (not claimed and cell.native)
                if hot~=cell.hot or key~=cell.key then
                    if hot~=cell.hot then
                        cell.bg:SetTexture(hot and .04 or .01,hot and .42 or .04,hot and .43 or .08,hot and .94 or .74)
                    end
                    cell.key=key;cell.hot=hot
                    cell.label:SetText((hot and gold or shared.mint)..(key and UI.shortKey(key) or "-"))
                end
            end
        end
    end
    local function put(cell,key)
        if cell.extra then overlay.assigned[cell.extra]=nil end
        if key==cell.native then key=nil end
        cell.extra=key
        if key then overlay.assigned[key]=cell end
    end
    local function resetCell(cell)
        -- Release both ends of a swap, including longer key cycles.
        local seen={}
        local function release(c)
            if not c or seen[c] then return end
            seen[c]=true
            local prev=overlay.assigned[c.native]
            local nextCell=overlay.original[c.extra]
            put(c,nil)
            release(prev);release(nextCell)
        end
        release(cell)
        paintKeys()
    end
    function UI.endBinding(save)
        local q=UI.bindingMode
        if not q then return end
        UI.bindingMode=nil;q:EnableKeyboard(false);q:Hide();q.hover=nil
        if UI.saved then shared.edit:SetAlpha(1) end
        if not save or locked() then return end
        local changed=false
        for _,cell in ipairs(q.cells) do
            -- Preserve swap metadata for a partner outside the visible bars.
            if cell.active and cell.initial~=cell.extra then
                if not changed then UI.remember();changed=true end
                local c,i=cell.config,cell.index
                if cell.part then
                    shared.db.hud.classKeys=shared.db.hud.classKeys or {}
                    local keys=shared.db.hud.classKeys[cell.part] or {}
                    shared.db.hud.classKeys[cell.part]=keys
                    keys[i]=cell.extra
                else
                    c.bindings[i]=cell.extra
                    c.swapSource=c.swapSource or {}
                    local base=q.original[cell.extra]
                    c.swapSource[i]=base and {key=cell.extra,action=base.action} or nil
                end
            end
        end
        if not changed then return end
        applyLayout()
        if UI.saved then shared.render();say("Keys staged. Apply to save the layout.")
        else say("Shortcuts saved for this character.") end
    end
    local function capture(q,key)
        if not UI.bindingMode then return end
        if locked() or key=="ESCAPE" then UI.endBinding(false);return end
        if key=="ENTER" then UI.endBinding(true);return end
        local cell=q.hover
        if not cell or not cell.active or not key or key=="UNKNOWN" or key=="PRINTSCREEN"
            or key:match("^[LR]?SHIFT$") or key:match("^[LR]?CTRL$") or key:match("^[LR]?ALT$") then return end
        if key=="BACKSPACE" or key=="DELETE" then
            resetCell(cell);q.status:SetText(shared.mint.."Restored original keys");return
        end
        if IsShiftKeyDown and IsShiftKeyDown() then key="SHIFT-"..key end
        if IsControlKeyDown and IsControlKeyDown() then key="CTRL-"..key end
        if IsAltKeyDown and IsAltKeyDown() then key="ALT-"..key end
        local native=q.original[key]
        local current=GetBindingAction(key,true) or ""
        local base=GetBindingAction(key) or ""
        local from=q.assigned[key] or native
        if (cell.part and native) or (from and from.part and cell.key and q.original[cell.key]) then
            q.status:SetText(gold.."Use a free key for class actions.");return
        end
        if q.reserved[key] or (base~="" and (not native or base~=native.action))
            or (current~="" and current~=base and not current:match("^CLICK EchoLedgerAction_bar%d+_%d+:LeftButton$")
                and q.installed[key]~=current) then
            q.status:SetText("|cffff9977"..key.." is in use. Choose another key.");return
        end
        if from==cell then return end
        local old=cell.key
        if from then put(from,nil) end
        put(cell,key)
        if from and old then put(from,old) end
        paintKeys()
        q.status:SetText(shared.mint..cell.title.."   "..key..(from and old and "   Swapped with "..from.title or ""))
    end
    local function build()
        local q=CreateFrame("Frame","EchoLedgerQuickBind",UIParent)
        q:Hide();q:SetFrameStrata("FULLSCREEN_DIALOG");q:SetAllPoints(UIParent);q:EnableMouse(true)
        q.cells={};q:SetScript("OnKeyDown",capture)
        q:SetScript("OnHide",function() if UI.bindingMode==q then UI.bindingMode=nil;q:EnableKeyboard(false);if UI.saved then shared.edit:SetAlpha(1) end end end)
        local head=CreateFrame("Frame",nil,q);head:SetSize(458,84);head:SetPoint("TOP",0,-54)
        head:SetFrameLevel(q:GetFrameLevel()+5);head:EnableMouse(true)
        head:SetMovable(true);head:SetClampedToScreen(true);head:RegisterForDrag("LeftButton")
        head:SetScript("OnDragStart",function(self) self:StartMoving() end)
        head:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        UI.chromeFill(head,"header")
        rect(head,0,0,458,2,.28,.84,.83)
        text(head,10,6,438,"CENTER"):SetText(shared.mint.."QUICK BIND   |rHover a slot and press a key")
        q.status=text(head,6,27,446,"CENTER")
        q.save=control(head,8,55,138,"Enter  Save",function() UI.endBinding(true) end)
        q.reset=control(head,151,55,155,"Reset all",function()
            for _,b in ipairs(q.cells) do if b.active then put(b,nil) end end
            paintKeys();q.status:SetText(gold.."Original keys previewed. Esc cancels.")
        end)
        q.cancel=control(head,311,55,139,"Esc  Cancel",function() UI.endBinding(false) end)
        return q
    end
    function UI.quickBind()
        if UI.bindingMode then UI.endBinding(false);return end
        if locked() or UI.moving then say("Quick bind is available outside combat and dragging.");return end
        if not GetBindingAction or not SetOverrideBindingClick or not ClearOverrideBindings then
            say("Hotbar binding support is unavailable.");return
        end
        if UI.unlocked then UI.setLock(false) end
        if UI.saved then
            shared.edit.filter:ClearFocus();shared.edit.entry:ClearFocus();shared.edit.picker:Hide()
            if shared.edit.home.search then shared.edit.home.search:ClearFocus() end
        end
        local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        if focus and focus.ClearFocus then focus:ClearFocus() end
        overlay=overlay or build()
        local q=overlay
        q.original={};q.assigned={};q.reserved={};q.installed={};q.hover=nil
        for _,b in ipairs(q.cells) do b:Hide();b.active=false end
        local n=0
        local function addCell(slot)
            n=n+1
            local b=q.cells[n]
            if not b then
                b=CreateFrame("Frame",nil,q);q.cells[n]=b;b:EnableMouse(true)
                b.bg=fill(b,.02,.05,.09,.75)
                b.label=text(b,0,0,32,"CENTER");b.label:ClearAllPoints();b.label:SetAllPoints(b)
                b:SetScript("OnEnter",function(self)
                    q.hover=self;paintKeys()
                    q.status:SetText(self.title.."   "..(self.key or "Unbound").."   Backspace resets")
                end)
                b:SetScript("OnLeave",function(self) if q.hover==self then q.hover=nil;paintKeys() end end)
                b:SetScript("OnMouseDown",function(self,button)
                    if button=="MiddleButton" then capture(q,"BUTTON3")
                    elseif button:match("^Button%d+$") then capture(q,button:upper()) end
                end)
            end
            b.active=true;b.native=nil;b.action=nil;b.config=nil;b.part=nil
            b:ClearAllPoints();b:SetAllPoints(slot);b:Show()
            return b
        end
        for j=1,6 do
            local bar=UI.widgets["bar"..j]
            local c=cfg("bar"..j)
            local totem=shared.db.hud["totem"..j]
            if totem.bind~="" then q.reserved[totem.bind]=true end
            if not c.hidden and bar:IsShown() and not UI.barFallback[j] then
                for i=1,c.count do
                    local slot=bar.slots[i]
                    if slot and (not c.external or sourceButton(c,i)) then
                        local b=addCell(slot)
                        b.index=i;b.config=c;b.title="Bar "..j.." / "..i
                        b.action=UI.nativeActionKey(c,i,slotID(c,i))
                        b.native=b.action and GetBindingKey and GetBindingKey(b.action) or nil
                        b.extra=c.bindings[i]
                        if b.native then q.original[b.native]=b end
                        if b.extra then q.assigned[b.extra]=b end
                    end
                end
            end
        end
        for _,f in pairs(UI.classParts) do
            if f.activePart and f:IsShown() and f.spec[1]==UI.class and f.cfg.enabled and
                (f.part=="skills" or f.part=="resource" and not f.combo and not f.runes) then
                local keys=shared.db.hud.classKeys and shared.db.hud.classKeys[f.key]
                local function classCell(slot)
                    if not slot:IsShown() then return end
                    local b=addCell(slot)
                    b.part=f.key;b.index=slot.keyIndex
                    -- Overrides stay installed while the draft changes owners.
                    if slot.hit and slot.hit.bound then
                        q.installed[slot.hit.bound]="CLICK "..slot.actionName..":LeftButton"
                    end
                    b.title=(slot.command and "Pet "..slot.command or slot.castName or slot.name or f.label)
                    b.extra=keys and keys[b.index]
                    if b.extra then q.assigned[b.extra]=b end
                end
                for i=1,f.count do classCell(f.cells[i]) end
                for _,slot in ipairs(f.commands or {}) do classCell(slot) end
            end
        end
        for i=1,n do q.cells[i].initial=q.cells[i].extra end
        for j=1,6 do
            for _,key in pairs(cfg("bar"..j).bindings) do
                if not q.assigned[key] then q.reserved[key]=true end
            end
        end
        -- A hidden class row (or dismissed pet) can return later. Don't
        -- silently reuse its shortcuts while editing another row.
        for part,keys in pairs(shared.db.hud.classKeys or {}) do
            if part:match("^"..UI.class.."_") then
                for _,key in pairs(keys) do
                    if not q.assigned[key] then q.reserved[key]=true end
                end
            end
        end
        if n==0 then say("Show an action bar or enable your class controls first.");return end
        if UI.saved then shared.edit:SetAlpha(0) end
        q.status:SetText("Occupied hotbar keys swap. Backspace resets a slot.")
        UI.bindingMode=q;paintKeys();q:Show();q:EnableKeyboard(true)
    end
end
function UI.enableBars(reset)
        if locked() then say("Enable custom bars after combat.");return end
        if UI.saved then say("Apply or cancel settings first.");return end
        if shared.db.hud.replace then shared.db.hud.original["Main bar"]=true;shared.db.hud.original["Extra bars"]=true
        else shared.db.hud.barsOnly=true end
        if reset then
            for i=1,5 do
                local c=shared.db.hud.deck["bar"..i]
                c.flow=true;c.hidden=false;c.showEmpty=true;c.slot=barSlots[i];c.pins={}
                c.external=false;c.paged=i==1;c.scale=1;c.opacity=100
                c.columns=i>=4 and 1 or 12;c.count=12;c.size=i>=4 and 29 or 35;c.gap=2
            end
        end
        applyLayout()
        if not next(UI.barFallback) then say("Custom bars enabled. Use Action bars in /ledger to configure them.")
        else say("A row failed to load. Its original controls are available.") end
end
function UI.original(clean)
    if locked() then
        if clean then say("Enable clean view after combat.")
        else UI.restorePending=true;say("Restoring after combat.") end
        return
    end
    if UI.saved then shared.close(false) end
    if UI.unlocked then UI.setLock(false) end
    if UI.hudReport then UI.hudReport:Hide() end
    UI.betaHidden=nil;UI.betaRestore=nil
    shared.db.hud.original={};shared.db.hud.replace=clean;shared.db.hud.barsOnly=false
    shared.db.hud.nameplates.enabled=clean
    UI.collectionsEnabled(clean)
    shared.db.hud.map.hidden=true;shared.db.hud.run.hidden=true
    if not clean then shared.db.hud.auraStyle.position=nil end
    if clean then for _,g in ipairs(nativeGroups) do shared.db.hud.original[g[1]]=true end end
    applyLayout()
    say(clean and "Clean view on. Use /ledger restore to undo." or "Original HUD groups restored.")
end
local function nativeMoves(unlock)
    local d=DragonUI
    if unlock then
        local editor=d and not d.playerOff and d.EditorMode
        if not shared.db.hud.nativeMoves or not editor or not editor.ShowMovers or not editor.HideMovers then return end
        if editor.IsActive and editor:IsActive() then return end
        UI.nativeEditor=editor
        editor:ShowMovers()
    elseif UI.nativeEditor and not locked() then
        local editor=UI.nativeEditor
        if not editor.IsActive or editor:IsActive() then editor:HideMovers() end
        UI.nativeEditor=nil
    end
end
local function syncMoves(unlock)
    local ok,err=pcall(nativeMoves,unlock)
    if not ok then report("DragonUI handles",err) end
end
function UI.setLock(unlock)
    if UI.saved then say("Apply or cancel the layout preview first.");return end
    if unlock and locked() then say("Unlock after combat.");return end
    if UI.moving then UI.finishMove(UI.moving) end
    if shared.meter.sizing then shared.meter:finishResize() end
    UI.unlocked=unlock
    syncMoves(unlock)
    applyLayout()
    if unlock then say("Drag panels now. Lock again to use action and totem buttons.") end
end
function UI.toggle(start)
    if not shared.db then return end
    if UI.saved or UI.combatDraft then shared.close(false);return end
    if shared.shaman then learnedTotems() end
    if UI.meterMenu then UI.meterMenu:Hide() end
    if UI.inventoryMenu then UI.inventoryMenu:Hide() end
    if UI.paperMenu then UI.paperMenu:Hide() end
    if UI.spellbookMenu then UI.spellbookMenu:Hide() end
    UI.hideTrees()
    if not shared.edit then buildEditor() end
    if UI.unlocked then UI.setLock(false) end
    if EchoLedgerDungeons then EchoLedgerDungeons:Hide() end
    if locked() then
        local live=shared.db
        local q=UI.queuedLayout
        local base=values(live)
        local view=copy(base)
        if q then mergeEdits(view,q.base,q.view) end
        UI.combatDraft={base=base,view=setmetatable(view,{__index=live})}
        UI.undo={};UI.slots=copy(q and q.slots or live.layoutSlots or {})
        UI.presets=copy(q and q.presets or live.namedPresets or {})
        UI.classDraft=q and copy(q.parts) or nil
        UI.presetIndex=1;UI.scope=1;UI.styleIndex=1;UI.scrollRequest=0
        shared.section=start or "Home"
        shared.edit:Show();shared.render();return
    end
    UI.saved=shared.db;UI.undo={};UI.slots=copy(shared.db.layoutSlots or {});UI.scrollRequest=0;UI.sample=false
    UI.presets=copy(shared.db.namedPresets or {});UI.presetIndex=1;UI.scope=1;UI.styleIndex=1
    shared.db=setmetatable(snapshot(UI.saved),{__index=UI.saved})
    UI.demo=sampleData()
    UI.hideScale()
    shared.section=start or "Home"
    shared.edit:Show();applyLayout();shared.render()
end
function UI.openLife()
    if not shared.db then return end
    if locked() then UI.openPage("Life bar");return end
    UI.openPage("Life bar")
    if not valid() then return end
    local c=shared.db.hud.life
    if c.hidden then change(function()
        c.hidden=false
        if not UI.fitLife(c) then say("Drag the life bar into place or choose a direction and use Fit gap.") end
    end) end
end
function UI.openPage(name)
    if not UI.saved and not UI.combatDraft then UI.toggle(name)
    else shared.section=name;UI.scrollRequest=0;shared.render() end
end
function UI.openGroups()
    UI.groupKey="party";UI.openPage("Party & raid")
end
function UI.openPresets()
    UI.openPage("Presets")
end

shared.syncMoves=syncMoves
end)
