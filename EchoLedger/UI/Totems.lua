EchoLedgerModule("Totems", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local show=shared.show
local locked=shared.locked
local cfg=shared.cfg

local totemIDs={3599,8190,8227,30706,2894,8181,8075,8071,2484,5730,8143,2062,
    5394,5675,16190,8170,8184,8512,3738,8177,10595,6495,36936,66842,66843,66844}
local function learnedTotems()
    local known,byName={},{}
    for _,id in ipairs(totemIDs) do
        local name=GetSpellInfo(id)
        if name then byName[name]=id end
        if IsSpellKnown and IsSpellKnown(id) then known[id]=true end
    end
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellName then
        for tab=1,GetNumSpellTabs() do
            local _,_,offset,count=GetSpellTabInfo(tab)
            for i=offset+1,offset+count do
                local name=GetSpellName(i,BOOKTYPE_SPELL or "spell")
                if name and byName[name] then known[byName[name]]=true end
            end
        end
    end
    UI.known=known
end
local function bindingOptions(current)
    local list={""}
    if not SetOverrideBindingClick or not GetBindingAction then return list end
    for _,prefix in ipairs({"SHIFT-","CTRL-","ALT-",""}) do
        for i=1,12 do
            local k=prefix..(i<=9 and tostring(i) or i==10 and "0" or i==11 and "-" or "=")
            local action=GetBindingAction(k,true)
            if k==current or not action or action=="" or action:match("^CLICK EchoLedgerTotemKey") or action:match("^CLICK EchoLedgerAction_") then
                local used=false
                for j=1,6 do
                    local c=shared.db.hud["totem"..j]
                    if c.bind==k and current~=k then used=true end
                    local row=cfg("bar"..j)
                    if not row.hidden and current~=k then
                        for index,key in pairs(row.bindings) do
                            if key==k and index<=row.count then used=true end
                        end
                    end
                end
                if not used then list[#list+1]=k end
            end
        end
    end
    return list
end
local function bindTotem(panel,c,b)
    if c.bind=="" or not SetOverrideBindingClick or not GetBindingAction then return end
    local old=GetBindingAction(c.bind,true)
    if old and old~="" then
        say(c.bind.." is already in use. Totem button remains clickable.");return
    end
    SetOverrideBindingClick(panel,false,c.bind,b:GetName(),"LeftButton")
end
-- Resolve the element from the native slot, not its visible order. Low level
-- shamans can have gaps, and each Call spell selects a different action page.
do
local calls=TOTEM_MULTI_CAST_SUMMON_SPELLS or {66842,66843,66844}
local function pageFor(id)
    for page,spell in ipairs(calls) do if spell==id then return page end end
end
local function nativeAction(element)
    if not ActionButton_CalculateAction then return end
    for i=1,4 do
        local slot=_G["MultiCastSlotButton"..i]
        if slot and slot.GetID and slot:GetID()==element and slot.actionButton then
            return ActionButton_CalculateAction(slot.actionButton)
        end
    end
end
local function choices(i)
    if UI.rackCache and UI.rackCache[i] then return UI.rackCache[i] end
    local list={}
    if i<=4 then
        local spells={GetMultiCastTotemSpells(i)}
        for _,id in ipairs(spells) do
            if id>0 and GetSpellInfo(id) then list[#list+1]=id;UI.known[id]=true end
        end
    elseif i==5 then
        for page,id in ipairs(calls) do
            if UI.known[id] or (HasMultiCastActionPage and HasMultiCastActionPage(page)) then
                list[#list+1]=id;UI.known[id]=true
            end
        end
    elseif UI.known[36936] then list[1]=36936 end
    if UI.rackCache then UI.rackCache[i]=list end
    return list
end
function UI.usingRack()
    return shared.shaman and shared.db.hud.replace and shared.db.hud.original.Totems and shared.db.hud.rack
        and GetMultiCastTotemSpells and SetMultiCastSpell and ActionButton_CalculateAction
end
function UI.totemWidth(c)
    if c.look==2 then return c.nameWidth end
    if c.look==3 then return c.nameWidth+c.size end
    return c.size
end
local function rackWidth(i,c)
    local n=i==5 and c.allCalls and math.max(1,#choices(5)) or 1
    return (UI.totemWidth(c)+6)*n
end
function UI.rackConfig(i,c)
    local list=choices(i)
    local page=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
    local action=i<=4 and nativeAction(i)
    local id=c["page"..page]
    if action and GetActionInfo then
        local kind,n=GetActionInfo(action)
        if kind=="spell" and n and n>0 then id=n end
    end
    if i==5 then id=calls[page] elseif i==6 then id=36936 end
    local selected
    for _,spell in ipairs(list) do
        if spell==id or (id and id>0 and GetSpellInfo(spell)==GetSpellInfo(id)) then selected=spell end
    end
    -- Some client builds expose a spellbook index instead of the spell ID.
    if not selected and action and id~=0 and GetActionTexture then
        local art=GetActionTexture(action)
        for _,spell in ipairs(list) do
            if art and art==select(3,GetSpellInfo(spell)) then selected=spell;break end
        end
    end
    local suggested=not selected and id~=0 and i<=4
    if suggested then
        for _,spell in ipairs(list) do
            if spell==c.spell or GetSpellInfo(spell)==GetSpellInfo(c.spell) then selected=spell;break end
        end
    end
    if not selected and id~=0 then selected=list[1] end
    local display={hidden=#list==0,spell=selected or 0,rack=true,combat=false,suggested=suggested}
    if i==5 and selected then
        display.editPage=pageFor(selected)
        if c.allCalls and #list>1 then
            -- Button 5 and its binding always follow the edited page. Move its
            -- hit box, never the left-to-right order of the three Call spells.
            local buttons={}
            for position,spell in ipairs(list) do
                local cell={id=spell,page=pageFor(spell),x=3+(position-1)*(UI.totemWidth(c)+6)}
                if spell==selected then table.insert(buttons,1,cell) else buttons[#buttons+1]=cell end
            end
            display.callCells=buttons
            if c.rackMoved and not c.callCentered then
                display.x=c.x-(#list-1)*(UI.totemWidth(c)+6)*c.scale/(2*UIParent:GetWidth())
            end
        end
    end
    -- Legacy standalone button coordinates don't belong to the flyout row.
    if not c.rackMoved then
        local top=.86
        for n=1,3 do
            local bar=cfg("bar"..n)
            if not bar.hidden and bar.y>.55 then top=math.min(top,bar.y) end
        end
        local left,width,tall=0,0,0
        for n=1,6 do
            local t=cfg("totem"..n)
            if n==i then left=width end
            if not t.rackMoved and (UI.peek or #choices(n)>0) then
                width=width+rackWidth(n,t)*t.scale
                tall=math.max(tall,(t.size+6)*t.scale)
            end
        end
        local w=rackWidth(i,c)*c.scale
        display.x=.5+(left+w/2-width/2)/UIParent:GetWidth()
        display.y=math.max(.15,top-(tall+7)/UIParent:GetHeight())
    end
    return setmetatable(display,{__index=c,__newindex=c})
end
local function classRack()
    return shared.shaman and GetMultiCastTotemSpells and SetMultiCastSpell and ActionButton_CalculateAction
        and EchoLedgerClassLayouts and EchoLedgerClassLayouts.SHAMAN_skills and EchoLedgerClassLayouts.SHAMAN_skills.enabled
end
function UI.classTotem(i,fallback)
    if i<=4 and GetMultiCastTotemSpells then
        local c=UI.rackConfig(i,cfg("totem"..i))
        if not c.hidden then return c.spell,c.spell>0,classRack() and i or nil end
    elseif i>=5 and i<=7 then
        local id=calls[i-4]
        return id,UI.known[id] or HasMultiCastActionPage and HasMultiCastActionPage(i-4),classRack() and 5 or nil
    end
    return fallback,UI.known[fallback],nil
end
local queued,plans={},{}
local function pick(i,id)
    if UI.saved or UI.unlocked then return end
    local page=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
    if locked() then
        local old=queued[i]
        if old and old.id==id and old.page==page then
            queued[i]=nil;say("Totem change cancelled.")
        else
            if plans[page] and i<=4 then plans[page][i]=nil;if not next(plans[page]) then plans[page]=nil end end
            queued[i]={id=id,page=page}
            say((id==0 and "Clear slot" or GetSpellInfo(id)).." queued for after combat. Select again to cancel.")
        end
        return
    end
    if i==5 then
        local p=pageFor(id)
        if not p or not ChangeMultiCastActionPage or not MultiCastActionBarFrame
            or not pcall(ChangeMultiCastActionPage,p) or MultiCastActionBarFrame.currentPage~=p then
            say("Call set unavailable. No totems changed.");return
        end
    else
        local action=nativeAction(i)
        if not action then say("This totem slot is not ready yet.");return end
        local ok,result=pcall(SetMultiCastSpell,action,id)
        if not ok or result==false then say("The game declined this totem assignment.");return end
        cfg("totem"..i)["page"..page]=id
    end
    UI.pending=true;UI.recheck=.5
    return true
end
function UI.flushRack()
    if locked() or not (next(queued) or next(plans)) then return end
    if next(plans) and (UI.saved or UI.unlocked) then return end
    local page=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
    -- Apply explicit editor changes only to the requested learned Call, then restore the active set.
    if next(plans) then
        local skipped=0
        for p=1,3 do
            local plan=plans[p]
            if plan then
                plans[p]=nil
                local ready=false
                for _,id in ipairs(choices(5)) do
                    if calls[p]==id and (UI.usingRack() or classRack()) then ready=pick(5,id);break end
                end
                for i,id in pairs(plan) do
                    local known=id==0
                    if ready then for _,v in ipairs(choices(i)) do if v==id then known=true end end end
                    if not ready or not known or not pick(i,id) then skipped=skipped+1 end
                end
            end
        end
        if MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage~=page then pick(5,calls[page]) end
        if skipped>0 then say("Skipped "..skipped.." unavailable totem changes.") end
    end
    -- Apply assignments to the set the player was viewing, then switch sets.
    for i=1,5 do
        local job=queued[i]
        if job then
            queued[i]=nil
            local known=job.id==0
            for _,id in ipairs(choices(i)) do if id==job.id then known=true end end
            if known and (UI.usingRack() or classRack()) and (i==5 or page==job.page and MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage==page) then pick(i,job.id)
            else say("Skipped a queued change because the spell or Call set changed.") end
        end
    end
    UI.refreshCalls()
end
local fly
-- The client exposes the current native page. Read other pages only on
-- selection, never by cycling action pages while drawing the HUD.
local editor
local presets={
    {"Packs",{8190},{8071},{5394},{8512,8177}},
    {"Boss",{3599},{8075},{5675,5394},{3738,8512}},
    {"Survival",{8190},{2484,8071},{5394},{8177,8512}},
}
local function learnedPage(p)
    for _,id in ipairs(choices(5)) do if calls[p]==id then return true end end
end
local function currentPage()
    return MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
end
local function editable()
    return not UI.saved and not UI.unlocked and (UI.usingRack() or classRack())
end
local function selectPage(p)
    if not editable() or not learnedPage(p) then return end
    if locked() then return true end
    if currentPage()~=p and not pick(5,calls[p]) then return end
    return currentPage()==p
end
local function setSlot(p,i,id)
    if not editable() or not learnedPage(p) then return end
    if not locked() then return currentPage()==p and pick(i,id) end
    plans[p]=plans[p] or {}
    plans[p][i]=id
    if queued[i] and queued[i].page==p then queued[i]=nil end
    return true
end
local function shortName(id)
    if id==0 then return "Empty" end
    return id and (GetSpellInfo(id) or "?"):gsub(" Totem$","") or "Inspect"
end
local function manaLabel(id)
    if not id or id==0 then return "" end
    local _,_,_,cost=GetSpellInfo(id)
    return cost and "|cff86caff"..cost or ""
end
local function drawEditor()
    local e=editor
    for p=1,3 do
        local known=learnedPage(p)
        local active=p==currentPage()
        local name=(GetSpellInfo(calls[p]) or "Call"):gsub("^Call of the ","")
        caption(e.pages[p],(known and (active and shared.mint or gold) or muted)..p.."  "..name)
        caption(e.presets[p],known and "Preview "..presets[p][1] or muted.."Unlearned")
        for i=1,4 do
            local b=e.cells[p][i]
            local c=cfg("totem"..i)
            local id=c["page"..p]
            if active and known and not e.justSaved then
                local view=UI.rackConfig(i,c)
                if not view.suggested then id=view.spell end
            end
            local pending=plans[p] and plans[p][i]
            if pending then id=pending end
            if e.preview==p then id=e.plan[i] end
            b.id=known and id or nil
            local selected=e.page==p and e.element==i
            UI.chrome(b.bg,selected and "selected" or active and "control" or "row")
            caption(b,not known and muted.."-" or e.preview==p and gold..(id and shortName(id) or "Keep current")
                or (pending and gold or active and shared.mint or "|cffe4f2ff")..shortName(id))
            if b.id and b.id>0 then b.icon:SetTexture((select(3,GetSpellInfo(b.id))));b.icon:Show() else b.icon:Hide() end
        end
    end
    for _,b in ipairs(e.options) do b:Hide() end
    show(e.apply,e.preview~=nil);show(e.cancel,e.preview~=nil)
    local height=208
    if e.preview then
        e.status:SetText(gold.."Preview only  /  "..presets[e.preview][1].."  /  Set "..e.preview)
    elseif e.element then
        local i=e.element
        e.status:SetText(shared.mint..e.elements[i].."  /  Set "..e.page.."|r    Select to save   /   Blue = mana")
        local list={0}
        for _,id in ipairs(choices(i)) do list[#list+1]=id end
        for n,id in ipairs(list) do
            local b=e.options[n]
            if not b then
                b=button(e,14+(n-1)%3*191,204+math.floor((n-1)/3)*26,186,function(self)
                    if not setSlot(e.page,e.element,self.id) then
                        say("Could not save. Select the slot again.")
                    end
                    e.element=nil;e.justSaved=true;drawEditor()
                end)
                e.options[n]=b;b.bg=fill(b,.07,.14,.19)
                b.icon=rect(b,2,2,18,18,1,1,1);b.icon:SetDrawLayer("ARTWORK");UI.skinIcon(b,b.icon)
                b.label:ClearAllPoints();b.label:SetPoint("LEFT",23,0);b.label:SetWidth(123)
                b.cost=text(b,146,2,37,"RIGHT")
                b:SetScript("OnEnter",function(self)
                    UI.hover(self,true)
                    if self.id>0 and UI.tips("totem"..e.element) then
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT");UI.spellTip(self.id);GameTooltip:Show()
                    end
                end)
            end
            b.id=id
            local current=e.cells[e.page][i].id==id
            UI.chrome(b.bg,current and "selected" or "control")
            b.cost:SetText(manaLabel(id))
            if id>0 then b.icon:SetTexture((select(3,GetSpellInfo(id)))) end
            show(b.icon,id>0)
            caption(b,id==0 and gold.."Clear slot" or (current and shared.mint or "|cffe4f2ff")..shortName(id));b:Show()
        end
        height=height+math.ceil(#list/3)*26
    else
        e.status:SetText(locked() and gold.."Gold slots apply after combat. Click Undo to clear the queue." or "Click a slot to swap. Hover for details. Mint marks your active Call.")
    end
    show(e.clear,next(plans)~=nil);e:SetHeight(height);e.justSaved=nil
end
function UI.refreshCalls()
    if editor and editor:IsShown() then drawEditor() end
end
function UI.openCalls(element)
    if not editable() then say("Enable Shaman controls or Clean view totem flyouts. Lock the HUD to edit Calls.");return end
    UI.closeRack()
    if not editor then
        local e=CreateFrame("Frame","EchoLedgerCallEditor",UIParent)
        editor=e;e:SetSize(598,232);e:SetPoint("CENTER");e:SetFrameStrata("DIALOG")
        e:SetScale(math.min(1,UIParent:GetWidth()/610,UIParent:GetHeight()/390))
        e:SetClampedToScreen(true);e:EnableMouse(true);UI.chromeFill(e,"panel")
        e:SetMovable(true);e:RegisterForDrag("LeftButton")
        e:SetScript("OnDragStart",function(self) self:StartMoving() end)
        e:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerCallEditor") end
        e.pages={};e.cells={};e.presets={};e.options={};e.elements={"Fire","Earth","Water","Air"}
        text(e,14,9,500,"LEFT","GameFontNormal"):SetText(shared.mint.."TOTEM SETS")
        e.clear=button(e,428,4,110,function() plans={};drawEditor() end);caption(e.clear,"Undo queue")
        caption(button(e,545,6,40,function() e:Hide() end),"X")
        for i,name in ipairs(e.elements) do text(e,12,56+(i-1)*24,65):SetText(muted..name) end
        for p=1,3 do
            local x=78+(p-1)*170
            local header=button(e,x,29,165,function()
                if selectPage(p) then e.preview=nil;e.element=nil;drawEditor() end
            end)
            header.keepColor=true;e.pages[p]=header;e.cells[p]={}
            for i=1,4 do
                local b=button(e,x,53+(i-1)*24,165,function()
                    if selectPage(p) then e.preview=nil;e.element=i;e.page=p;drawEditor() end
                end)
                e.cells[p][i]=b;b.keepColor=true;b.bg=fill(b,.055,.105,.15)
                b.icon=rect(b,2,2,18,18,1,1,1);b.icon:SetDrawLayer("ARTWORK");UI.skinIcon(b,b.icon)
                b.label:ClearAllPoints();b.label:SetPoint("LEFT",24,0);b.label:SetWidth(139)
                b:SetScript("OnEnter",function(self)
                    UI.hover(self,true)
                    if self.id and self.id>0 and UI.tips("totem"..i) then
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT");UI.spellTip(self.id);GameTooltip:Show()
                    end
                end)
            end
            e.presets[p]=button(e,x,151,165,function()
                if not editable() or not learnedPage(p) then return end
                e.element=nil;e.preview=p;e.plan={}
                for i=1,4 do
                    for _,base in ipairs(presets[p][i+1]) do
                        local name=GetSpellInfo(base)
                        for _,id in ipairs(choices(i)) do
                            if id==base or (name and GetSpellInfo(id)==name) then e.plan[i]=id;break end
                        end
                        if e.plan[i] then break end
                    end
                end
                drawEditor()
            end)
        end
        e.status=text(e,14,181,570)
        e.apply=button(e,403,178,85,function()
            local p=e.preview
            if not p or not selectPage(p) then return end
            local count=0
            for i=1,4 do
                if e.plan[i] and setSlot(p,i,e.plan[i]) then count=count+1 end
            end
            say("Set "..p..(locked() and " queued " or " updated ")..count.." of 4 slots. Unavailable choices left unchanged.")
            e.preview=nil;e.justSaved=true;drawEditor()
        end)
        caption(e.apply,shared.mint.."Apply")
        e.cancel=button(e,492,178,90,function() e.preview=nil;drawEditor() end)
        caption(e.cancel,"Cancel")
    end
    editor.page=currentPage()
    editor.element=type(element)=="number" and element<=4 and learnedPage(editor.page) and element or nil
    editor.preview=nil;drawEditor();editor:Show()
end
function UI.closeCalls()
    if editor then editor:Hide() end
end
function UI.closeRack()
    if fly then fly:Hide();fly.owner=nil end
end
local function open(f)
    if UI.unlocked or UI.saved then return end
    if fly and fly.owner==f then UI.closeRack();return end
    if not fly then
        fly=CreateFrame("Frame","EchoLedgerTotemPicker",UIParent)
        fly:SetFrameStrata("DIALOG");fly:SetClampedToScreen(true);fly:EnableMouse(true)
        fly.buttons={};UI.chromeFill(fly,"panel")
        local close=button(fly,2,1,36,UI.closeRack)
        caption(close,gold.."v","Close")
        fly.setup=button(fly,42,1,178,function() UI.openCalls(fly.owner and fly.owner.index) end)
        caption(fly.setup,shared.mint.."Edit all sets")
    end
    local list=choices(f.index)
    if f.index<=4 then table.insert(list,1,0) end
    fly.page=MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1
    fly.owner=f;fly:ClearAllPoints();fly:SetPoint("BOTTOM",f.arrow,"TOP",0,1)
    local call=f.index==5
    local rows=math.min(8,math.max(1,#list))
    local width=224*math.max(1,math.ceil(#list/rows))
    show(fly.setup,true)
    caption(fly.setup,shared.mint.."Edit sets   /   Call "..fly.page)
    fly:SetSize(width,26+26*rows)
    fly:SetScale(math.min(math.max(.85,f:GetScale()),UIParent:GetWidth()/width,UIParent:GetHeight()/(26+26*rows)))
    for _,b in ipairs(fly.buttons) do b:Hide() end
    for j,id in ipairs(list) do
        local b=fly.buttons[j]
        if not b then
            b=CreateFrame("Button",nil,fly);fly.buttons[j]=b
            b:SetPoint("BOTTOMLEFT",2+math.floor((j-1)/8)*224,2+(j-1)%8*26)
            b.rim=fill(b,.1,.2,.17)
            b.art=rect(b,2,2,20,20,1,1,1);b.art:SetDrawLayer("ARTWORK");UI.skinIcon(b,b.art)
            b.title=text(b,27,3,150,"LEFT");b.cost=text(b,178,3,38,"RIGHT")
            UI.highlight(b)
            local function drawHelp(self)
                if not fly.owner or not UI.tips("totem"..fly.owner.index) then return end
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                UI.spellTip(self.id,self.id==0 and "Clear slot" or GetSpellInfo(self.id))
                if locked() then GameTooltip:AddLine("Queue for after combat. Select twice to cancel.",1,.78,.28,true) end
                GameTooltip:Show()
            end
            b:SetScript("OnEnter",function(self) UI.hover(self,true);drawHelp(self) end)
            b:SetScript("OnLeave",UI.leaveButton)
            b:SetScript("OnClick",function(self)
                local i=fly.owner.index
                UI.closeRack()
                if i<=4 and fly.page~=(MultiCastActionBarFrame and MultiCastActionBarFrame.currentPage or 1) then
                    say("Call set changed. Reopen the totem picker.");UI.pending=true;return
                end
                pick(i,self.id)
            end)
        end
        b.id=id
        b:SetSize(220,24)
        local pending=queued[f.index] and queued[f.index].id==id and queued[f.index].page==fly.page
        local current=f.cfg.spell==id and not f.cfg.suggested
        local title=call and (pageFor(id).."  "..(GetSpellInfo(id) or "Call"):gsub("^Call of the ","")) or id==0 and "Clear slot" or shortName(id)
        b.title:SetText((pending and gold or current and shared.mint or "|cffe4f2ff")..title)
        b.cost:SetText(pending and gold.."Next" or manaLabel(id))
        b.art:SetTexture(id==0 and "Interface\\Buttons\\UI-GroupLoot-Pass-Up" or select(3,GetSpellInfo(id)))
        if pending then b.rim:SetTexture(.35,.22,.03,1)
        elseif current then b.rim:SetTexture(.035,.29,.24,1) else b.rim:SetTexture(.05,.10,.15,1) end
        b:Show()
    end
    fly:Show()
end
function UI.classPicker(b)
    if not b.picker or not classRack() then return end
    b.index=b.picker;b.arrow=b
    b.cfg={spell=b.picker==5 and calls[currentPage()] or b.castID}
    open(b)
end
function UI.rackArrow(f,c)
    if not c.rack or f.index==6 or c.hidden or UI.unlocked or UI.saved then
        if f.arrow then f.arrow:Hide() end
        return
    end
    if not f.arrow then
        local b=button(f,0,0,32,function() open(f) end)
        f.arrow=b;b:ClearAllPoints();b:SetPoint("BOTTOM",f,"TOP",0,0)
        b:SetHeight(16);b.label:ClearAllPoints();b.label:SetPoint("CENTER")
        fill(b,.026,.067,.078,.98)
        caption(b,gold.."^",({"Fire","Earth","Water","Air","Call set"})[f.index],"Combat changes are queued until combat ends.")
    end
    if f.index==5 and c.callCells then
        local w=UI.totemWidth(c)
        local arrow=f.arrow
        arrow:SetWidth((w+6)*#c.callCells)
        caption(arrow,"","Mana per Call  /  Set "..c.editPage,"Click to change sets. A dash means cost unavailable.")
        arrow.costs=arrow.costs or {}
        for _,label in ipairs(arrow.costs) do label:Hide() end
        for i,cell in ipairs(c.callCells) do
            local label=arrow.costs[i] or text(arrow,0,0,w,"CENTER")
            arrow.costs[i]=label
            label:ClearAllPoints();label:SetPoint("TOPLEFT",cell.x,0);label:SetSize(w,16)
            if label.SetFont then label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",w<32 and 10 or 12,"OUTLINE") end
            local _,_,_,cost=GetSpellInfo(cell.id)
            if not cost or cost==0 then
                cost=0
                for n=1,4 do
                    local id=cfg("totem"..n)["page"..cell.page]
                    if cell.page==currentPage() then
                        local action=nativeAction(n)
                        if action and GetActionInfo then
                            local kind,spell=GetActionInfo(action)
                            if kind=="spell" then id=spell end
                        end
                    end
                    if not id then cost=nil;break end
                    if id>0 then
                        local _,_,_,mana=GetSpellInfo(id)
                        if not tonumber(mana) then cost=nil;break end
                        cost=cost+mana
                    end
                end
            end
            label:SetText((i==1 and shared.mint or "|cff86caff")..(cost or "-"));label:Show()
        end
    else
        if f.arrow.costs then for _,label in ipairs(f.arrow.costs) do label:Hide() end end
        if f.index==5 then caption(f.arrow,gold.."^","Call set") end
        f.arrow:SetWidth(math.min(32,UI.totemWidth(c)+4))
    end
    f.arrow:Show()
end
end

shared.totemIDs=totemIDs
shared.learnedTotems=learnedTotems
shared.bindingOptions=bindingOptions
shared.bindTotem=bindTotem
end)
