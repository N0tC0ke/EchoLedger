EchoLedgerModule("Meter", function(UI,shared)
local modes=shared.modes
local gold=shared.gold
local muted=shared.muted
local number=shared.number
local pct=shared.pct
local timeLabel=shared.timeLabel
local readSegment=shared.readSegment
local reset=shared.reset
local rect=shared.rect
local fill=shared.fill
local fontRoot=shared.fontRoot
local text=shared.text
local showButtonTip=shared.showButtonTip
local caption=shared.caption
local button=shared.button
local pos=shared.pos
local place=shared.place
local zoom=shared.zoom
local visibility=shared.visibility
local panel=shared.panel
local glass=shared.glass
local setLabel=shared.setLabel
local meterFallback=shared.meterFallback

do
-- Combat log order: Physical, Holy, Fire, Nature, Frost, Shadow, Arcane.
local tints={"ffd482","ffeb9a","ff854e","89e678","78ddff","c998ff","f89bdf"}
local function contains(mask,i) return math.floor(mask/2^(i-1))%2==1 end
-- Group by the exact impact mask. A multi-school hit has no per-school
-- split in the log and must contribute to just one row.
local labels,paints={},{}
local function schoolLabel(mask)
    if not labels[mask] then
        local name,paint="",nil
        for i,hex in ipairs(tints) do
            if contains(mask,i) then
                name=name..(name=="" and "" or " + ")..UI.schoolNames[i]
                paint=paint or {tonumber(hex:sub(1,2),16)/510,tonumber(hex:sub(3,4),16)/510,tonumber(hex:sub(5),16)/510}
            end
        end
        labels[mask]=mask==0 and "Unclassified" or name
        paints[mask]=paint or {.27,.33,.41}
    end
    return labels[mask],paints[mask]
end
function UI.schoolRows(s,selected)
    local cached=shared.meter.schoolCache
    if s==UI.data().total and cached and cached.source==s.rows[1] and cached.fights==s.fights and cached.selected==selected then
        return cached
    end
    local rows={}
    local function include(key,r,mask,amount)
        if amount<=0 or selected and selected~=mask then return end
        local id=selected and key or mask
        local row=rows[id]
        if not row then
            local name,paint=schoolLabel(mask)
            row={name=selected and r.name or name,kind=selected and r.kind or "Damage school",
                icon=selected and r.icon or nil,n=0,hits=0,extra=0,mask=mask,paint=paint,
                sourceName=selected and name or nil,spellId=selected and r.spellId or nil,schools=mask~=0 and {[mask]=amount} or nil}
            rows[id]=row
        end
        row.n=row.n+amount
    end
    for key,r in pairs(s.rows[1]) do
        local unknown=r.n
        if r.schools then
            for mask,n in pairs(r.schools) do
                include(key,r,mask,n);unknown=unknown-n
            end
        end
        if unknown>0 then include(key,r,0,unknown) end
    end
    local result={rows={rows},source=s.rows[1],fights=s.fights,selected=selected}
    if s==UI.data().total then shared.meter.schoolCache=result end
    return result
end
function UI.schoolTitle(mask) return mask and schoolLabel(mask) or "Elements" end
local function combined(amounts)
    local result=0
    if amounts then
        for mask in pairs(amounts) do
            if result==0 then result=mask
            elseif mask~=result then
                for i=1,7 do
                    if contains(mask,i) and not contains(result,i) then result=result+2^(i-1) end
                end
            end
        end
    end
    return result
end
function UI.elements(row,amounts)
    local mask=combined(amounts)
    if row.elementMask==mask then return false end
    row.elementMask=mask
    local n=0
    if mask~=0 then
        row.elements=row.elements or {}
        for i,hex in ipairs(tints) do
            if contains(mask,i) then
                n=n+1
                local mark=row.elements[n]
                if not mark then
                    mark=row:CreateTexture(nil,"ARTWORK");row.elements[n]=mark
                end
                mark:SetTexture(tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5),16)/255,1)
                mark:Show()
            end
        end
    end
    if row.elements then for i=n+1,#row.elements do row.elements[i]:Hide() end end
    row.elementCount=n
    return true
end
function UI.elementTip(r)
    if not r.schools or not shared.db.meter.elements then return end
    local known=0
    for mask,n in pairs(r.schools) do
        local title=""
        for i,hex in ipairs(tints) do
            if contains(mask,i) then
                title=title..(title=="" and "" or " + ").."|cff"..hex..UI.schoolNames[i].."|r"
            end
        end
        GameTooltip:AddLine(title.."   "..n.."   "..pct(100*n/math.max(1,r.n)),1,1,1)
        known=known+n
    end
    if known>0 and known<r.n then GameTooltip:AddLine("Unclassified   "..(r.n-known),.65,.72,.8) end
end
end
-- Resolve only the hovered source. Spell IDs are metadata, never part of damage totals.
local function sourceTip(r)
    if not shared.db.meter.descriptions or r.unknown or r.kind=="Damage school" then
        GameTooltip:SetText(r.name);return
    end
    if r.name=="Auto attack" or r.name=="Pet / Auto attack" or r.name=="Melee" then
        GameTooltip:SetText(r.name)
        local text=r.kind=="Incoming" and "Physical damage from enemy melee swings."
            or (r.kind=="Pet / totem" or r.name=="Pet / Auto attack") and "Automatic melee swings by your companion."
            or "Automatic melee swings with your equipped weapons. Weapon speed and haste affect the swing interval."
        GameTooltip:AddLine(text,1,.82,.4,true)
        return
    end
    local id=tonumber(r.spellId)
    if not id and GetSpellLink and r.kind~="Event" then
        local ok,link=pcall(GetSpellLink,(r.name:gsub("^Pet / ","")))
        if ok and type(link)=="string" then id=tonumber(link:match("spell:(%d+)")) end
    end
    if id and r.kind=="Echo" and UI.field and UI.field.read then
        local desc=UI.field.read("EchoCatalog","Description",id,1)
        if type(desc)=="string" and desc~="" then
            GameTooltip:SetText(r.name)
            GameTooltip:AddLine("Base effect (1 stack)",.65,.83,1)
            GameTooltip:AddLine(desc,1,.82,.4,true)
            return
        end
    end
    UI.spellTip(id,r.name)
end
local function clearMeterTip(row)
    row.tipName=nil
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end
local function tooltip(row)
    if not UI.tips("meter") then clearMeterTip(row);return end
    local r=row.data
    if not r then return end
    GameTooltip:SetOwner(row,"ANCHOR_LEFT")
    row.tipName,row.tipId,row.tipDue=r.name,r.spellId,GetTime()+.32
    sourceTip(r)
    if shared.db.mode==7 then
        if r.kind=="Trigger" then
            GameTooltip:AddLine("Echo damage  "..r.n.."   Procs  "..(r.triggers>0 and r.triggers or "-"),1,1,1)
            GameTooltip:AddLine(r.unknown and "Missing, older or ambiguous events." or "Estimated from timing and target or cooldown changes.",1,.8,.45)
            GameTooltip:AddLine("Share of this Echo's damage. Right-click to return.",.68,.85,1)
            GameTooltip:Show();return
        end
        GameTooltip:AddLine("Click for estimated trigger skills",.55,1,.85)
        GameTooltip:AddLine("Echo damage  "..r.n.."   "..(row.value.ledgerText or ""),1,1,1)
        GameTooltip:AddLine("Casts  "..r.casts.."   Aura events  "..r.auras,.68,.85,1)
        GameTooltip:AddLine("Direct hits  "..(r.hits-r.extra).."   Ticks  "..r.extra,.68,.85,1)
        if r.estimated then GameTooltip:AddLine("~ Estimated from cooldowns, auras or direct hits.",1,.8,.45) end
        if r.partial then GameTooltip:AddLine("Some damage has no recorded activation count.",1,.8,.45) end
        UI.elementTip(r);GameTooltip:Show();return
    end
    if r.mask then
        GameTooltip:AddLine(r.sourceName and ((r.kind or "Skill").."  •  "..r.sourceName) or "Click to see contributing skills and Echoes",.65,.83,1)
        GameTooltip:AddLine(("Damage  %d   %s"):format(r.n,row.value.ledgerText or ""),1,1,1)
        if r.mask==0 then GameTooltip:AddLine("No damage school recorded.",.65,.72,.8) end
        GameTooltip:Show();return
    end
    GameTooltip:AddLine((r.kind or "Source").."  •  "..r.hits.." events",.65,.83,1)
    GameTooltip:AddLine(("Total  %d"):format(r.n),1,1,1)
    UI.elementTip(r)
    if r.kind=="Healing" then
        local raw=r.n+r.extra
        GameTooltip:AddLine(("Raw healing  %d   Overheal  %d"):format(raw,r.extra),.75,.82,.9)
        GameTooltip:AddLine("Effective  "..pct(100*r.n/math.max(1,raw)).."   Average  "..number(r.n/math.max(1,r.hits)),.45,1,.75)
    elseif r.extra>0 then
        local label=r.kind=="Echo" and "Ticks" or "Critical hits"
        GameTooltip:AddLine(label.."  "..r.extra)
    end
    GameTooltip:Show()
end
local function arrangeRows(f)
    f.layoutVersion=(f.layoutVersion or 0)+1
    local compact=f.cfg.compact
    local step=compact and 15 or 23
    local height=compact and 14 or 21
    f.step=step
    f.wrapTabs=f:GetWidth()<438 and not f.cfg.mini
    f.echoMode=shared.db.mode==7
    local top=f.wrapTabs and 52 or 28
    f.head:SetHeight(top);f.stripe:SetHeight(top)
    f.body:ClearAllPoints();f.body:SetPoint("TOPLEFT",0,-top);f.body:SetPoint("BOTTOMRIGHT")
    if f.echoMode then f.echoHeader:Show() else f.echoHeader:Hide() end
    f.reserved=top+42+(f.echoMode and 20 or 0)
    for i,row in ipairs(f.rows) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT",7,-(f.echoMode and 40 or 20)-(i-1)*step)
        row:SetHeight(height)
        row.bar:ClearAllPoints()
        row.bar:SetPoint(f.cfg.barStyle==2 and "BOTTOMLEFT" or "LEFT",0,0)
        row.bar:SetHeight(f.cfg.barStyle==2 and 2 or f.cfg.barStyle==3 and math.floor(height*.55) or height)
        row.icon:SetSize(height-2,height-2)
        row.name:ClearAllPoints();row.name:SetPoint("LEFT",height+5,0)
    end
end
-- Native sizing keeps the opposite edge fixed even when the frame is scaled.
function UI.resizeEdges(f,begin,finish)
    f.edges={}
    local function edge(dir,a,x,y,b,u,v)
        local button=CreateFrame("Button",nil,f)
        f.edges[dir]=button
        button:SetFrameLevel(f:GetFrameLevel()+12)
        button:SetPoint(a,f,a,x,y)
        if b then
            button:SetPoint(b,f,b,u,v)
            if dir=="LEFT" or dir=="RIGHT" then button:SetWidth(6) else button:SetHeight(5) end
        else
            button:SetSize(11,11)
        end
        local light=fill(button,.32,.94,.81,.65);light:Hide()
        button:SetScript("OnEnter",function() light:Show() end)
        button:SetScript("OnLeave",function() light:Hide() end)
        button:SetScript("OnMouseDown",function(_,key)
            if key=="LeftButton" and not f.sizing and not f.moving and not UI.moving then begin(dir) end
        end)
        button:SetScript("OnMouseUp",function(_,key)
            if key=="LeftButton" and f.sizing then finish() end
        end)
        button:SetScript("OnHide",function()
            light:Hide()
            if f.sizing==dir then finish() end
        end)
    end
    edge("TOP","TOPLEFT",11,0,"TOPRIGHT",-11,0)
    edge("BOTTOM","BOTTOMLEFT",11,0,"BOTTOMRIGHT",-11,0)
    edge("LEFT","TOPLEFT",0,-11,"BOTTOMLEFT",0,11)
    edge("RIGHT","TOPRIGHT",0,-11,"BOTTOMRIGHT",0,11)
    for _,dir in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do edge(dir,dir,0,0) end
    f.grip=f.edges.BOTTOMRIGHT
    for i=0,2 do
        for j=0,2-i do
            local dot=rect(f.grip,7-i*3,7-j*3,2,2,.56,.81,.9,.95)
            dot:SetDrawLayer("ARTWORK")
        end
    end
end
do
-- 128px glyphs. One shared atlas, one quad per control.
local cells={cog=0,help=1,close=2,reset=3,minus=4,plus=5}
local fallback={cog="*",help="?",close="X",reset="R",minus="-",plus="+"}
local function symbol(b,kind)
    local base=kind=="help" and {1,.82,.39} or {.65,.82,.91}
    local over=(kind=="close" or kind=="reset") and {1,.44,.38} or {.43,1,.83}
    local cell=cells[kind]
    local x,y=cell%4,math.floor(cell/4)
    local t=b:CreateTexture(nil,"ARTWORK")
    local size=cell<2 and 21 or 18
    t:SetSize(size,size);t:SetPoint("CENTER")
    local loaded=t:SetTexture("Interface\\AddOns\\EchoLedger\\Controls")
    t:SetTexCoord(x/4,(x+1)/4,y/2,(y+1)/2)
    if loaded==false or (t.GetTexture and not t:GetTexture()) then
        t:Hide();caption(b,fallback[kind],b.tip,b.hint)
    end
    b.glyph=t
    local light=fill(b,.13,.31,.36,.48)
    UI.highlight(b,nil,light)
    local function tint(rgb)
        t:SetVertexColor(rgb[1],rgb[2],rgb[3],1)
    end
    tint(base)
    b:SetScript("OnEnter",function(self)
        tint(over);UI.hover(self,true);showButtonTip(self)
    end)
    b:SetScript("OnLeave",function(self)
        tint(base);UI.leaveButton(self)
    end)
    b:SetScript("OnHide",function() tint(base);UI.hover(b,false,true);UI.clearHelp(b) end)
    return b
end
function UI.iconButton(parent,x,y,w,kind,fn,tip,hint)
    local b=button(parent,x,y,w,fn,true,true)
    caption(b,"",tip,hint)
    return symbol(b,kind)
end
local guidePages={
    {"Pins","Open Pins to filter items. Done returns to the bag.",
        {"Left-click","Toggle every copy of this item"},
        {"Shift + click","Remove this item from Fav"},
        {"Middle-click item","Favorites and item actions"},
        {"Fav","View pins hidden from Main"},
        {"New pickups","Match only the same item ID"},
        {"Right-click item","Use, equip, open or sell"},
        {"Unpinned","Find items to add"},
        {"Search","Find a name, type or item ID"}},
    {"Bags","Affixes   ! unknown    + higher rank    A learned",
        {"Order button","Cycle display order"},
        {"Right-click order","Show newest pickups first"},
        {"Click Auto / Sort","Sort carried items now"},
        {"Right-click sort","Toggle sorting on open"},
        {"Slots","See actual bag positions"},
        {"Drop bag on 1-4","Equip or replace a bag"},
        {"Wheel items / top","Change page / zoom bags"},
        {"Drag an edge","Resize the inventory"}},
    {"Meter","Quick reset clears totals and keeps fight history.",
        {"Right-click tab","Switch overall / one fight"},
        {"Hover a source","Inspect the breakdown"},
        {"Wheel over rows","Browse more sources"},
        {"Arrow beside gear","Reset all tabs immediately"},
        {"Click scale %","Return to 100%"},
        {"Compact / Standard","Change row density"},
        {"Drag an edge","Resize the meter"},
        {"Gear","Open meter settings"}},
    {"Layout","Use Apply to save your layout or Cancel to revert.",
        {"/ledger","Open the module menu"},
        {"Click a HUD panel","Edit it while in the editor"},
        {"Unlock / Lock","Move panels or resume clicks"},
        {"Alt + drag","Skip snapping on release"},
        {"Drag buff edges","Wrap icons inside the box"},
        {"/ledger tools","Drag utilities onto a bar"},
        {"/ledger group","Open the party and raid menu"},
        {"/ledger home","Recover meter and character"}},
    {"Scale","Open /ledger for the teal diagonal arrows.",
        {"Click the arrows","Open the scale slider"},
        {"Drag the slider","Preview the new size"},
        {"Scroll the arrows","Change by 5%"},
        {"Shift + scroll","Change by 1%"},
        {"Right-click arrows","Reset to 100%"},
        {"Right-click bag %","Open slider during play"},
        {"Right-click DPS %","Open slider during play"},
        {"Apply / Cancel","Save or discard editor changes"}}
}
local function makeGuide(owner)
    local g=CreateFrame("Frame",nil,owner)
    g:SetFrameStrata("DIALOG");g:SetFrameLevel(owner:GetFrameLevel()+50)
    g:SetSize(418,314);g:SetClampedToScreen(true);g:EnableMouse(true)
    UI.chromeFill(g,"panel")
    rect(g,0,0,418,2,.34,.86,.75)
    local function label(p,x,y,w,s)
        local t=text(p,x,y,w,"LEFT","GameFontNormal")
        UI.fonts[t]=nil;t:SetText(s or "");return t
    end
    label(g,14,10,360,shared.mint.."ECHO LEDGER|r   /   Shortcuts")
    g.close=UI.iconButton(g,9,8,24,"close",function() g:Hide() end,"Close shortcuts")
    g.tabs={};g.rows={}
    for i,page in ipairs(guidePages) do
        local tab=button(g,12+(i-1)*79,39,76,function() g:selectPage(i) end,false,true)
        tab.bg=fill(tab,.06,.10,.14,1);UI.fonts[tab.label]=nil
        caption(tab,page[1],page[1].." shortcuts");g.tabs[i]=tab
    end
    g.note=label(g,14,69,392,"")
    for i=1,8 do
        local y=94+(i-1)*26
        if i%2==1 then rect(g,11,y,396,25,.045,.077,.11,1) end
        g.rows[i]={label(g,18,y+3,151),label(g,171,y+3,234)}
    end
    function g:selectPage(i)
        self.page=i
        local page=guidePages[i]
        self.note:SetText(muted..page[2])
        for j,t in ipairs(self.tabs) do
            UI.chrome(t.bg,i==j and "selected" or "control")
            caption(t,(i==j and shared.mint or muted)..guidePages[j][1],guidePages[j][1].." shortcuts")
        end
        for j,pair in ipairs(self.rows) do
            local row=page[j+2]
            pair[1]:SetText(gold..row[1]);pair[2]:SetText(row[2])
        end
    end
    if owner.HookScript then owner:HookScript("OnHide",function() g:Hide() end) end
    return g
end
function UI.helpButton(owner,parent,x,y,page)
    local b
    b=UI.iconButton(parent,x,y,24,"help",function()
        if owner.guide and owner.guide:IsShown() then owner.guide:Hide();return end
        if UI.shortcutGuide then UI.shortcutGuide:Hide() end
        local g=owner.guide or makeGuide(owner)
        owner.guide=g;UI.shortcutGuide=g
        if owner.GetEffectiveScale and UIParent.GetEffectiveScale then
            local fit=math.min(1,UIParent:GetWidth()/426,UIParent:GetHeight()/322)
            g:SetScale(fit*UIParent:GetEffectiveScale()/owner:GetEffectiveScale())
        end
        g:ClearAllPoints();g:SetPoint("TOP",b,"BOTTOM",0,-4)
        g:selectPage(page);g:Show()
    end,"Shortcut guide","Click for pin, bag, meter and layout controls.")
    return b
end
end
local function buildMeter()
    shared.meter=panel("EchoLedgerMeter","meter",346,250,.84,.55)
    local f=shared.meter
    glass(f,"Combat")
    local b=f.body
    f.settings=UI.iconButton(b,0,0,24,"cog",function() UI.meterSettings() end,
        "Meter settings","Adjust the combat meter without entering layout mode.")
    f.settings:ClearAllPoints();f.settings:SetPoint("BOTTOMRIGHT",-94,0)
    f.quickReset=UI.iconButton(b,0,0,24,"reset",function() reset(true) end,
        "Quick reset","One click clears all meter tabs. Archived fights are kept.")
    f.quickReset:ClearAllPoints();f.quickReset:SetPoint("BOTTOMRIGHT",-120,0)
    f.tabs={}
    for i,name in ipairs(modes) do
        local t=button(f.head,0,2,60,function(_,mouse)
            if mouse=="RightButton" then shared.db.overall=not shared.db.overall else shared.db.mode=i;f.schoolView=nil;f.echoView=nil end
            shared.scroll=0;shared.refresh()
        end,false,true)
        t:RegisterForClicks("LeftButtonUp","RightButtonUp")
        t:RegisterForDrag("LeftButton")
        t:SetScript("OnDragStart",function() UI.startMove(f) end)
        t:SetScript("OnDragStop",function() UI.finishMove(f) end)
        UI.bindSelect(t,"meter")
        f.tabs[i]=t
        t.selected=UI.chromeFill(t,"selected")
        t.line=rect(t,0,21,60,2,.38,.96,.80)
    end
    f.back=button(b,5,0,55,function() f.schoolView=nil;f.echoView=nil;shared.scroll=0;shared.refresh() end,true)
    f.back:SetHeight(18);UI.chromeFill(f.back,"control")
    caption(f.back,shared.mint.."< Back","All elements")
    local header=CreateFrame("Frame",nil,b);f.echoHeader=header
    header:SetPoint("TOPLEFT",7,-19);header:SetPoint("TOPRIGHT",-7,-19);header:SetHeight(19)
    UI.chromeFill(header,"header")
    f.echoSource=text(header,6,0,90)
    for i,name in ipairs({"Damage","Procs","% total"}) do
        local label=text(header,0,0,58,"RIGHT")
        label:ClearAllPoints();label:SetPoint("RIGHT",({-119,-60,-6})[i],0)
        label:SetText(muted..name)
        if i==3 then f.echoShare=label end
        label.fixed=true
        if not label:SetFont(fontRoot.."consolab.ttf",11,"") then label:SetFontObject(GameFontHighlightSmall) end
    end
    f.summary=text(b,9,0,300)
    f.report=button(b,5,0,55,function() UI.openReport() end,true)
    f.report:SetHeight(18)
    caption(f.report,shared.mint.."Report","Combat reports","Browse stages and draft a chat summary.")
    UI.chromeFill(f.report,"control")
    local function tool(x,w,action,right,kind,tip,hint)
        local t=kind and UI.iconButton(b,0,0,w,kind,action,tip,hint) or button(b,0,0,w,action)
        t:ClearAllPoints()
        t:SetPoint(right and "BOTTOMRIGHT" or "BOTTOMLEFT",x,0)
        return t
    end
    f.down=tool(4,22,function() zoom(f,f:GetScale()-.05) end,false,"minus","Scale down","Reduce meter size by 5%")
    f.size=tool(26,42,function() zoom(f,1) end)
    UI.permanentScale(f.size,"meter","Meter",function() zoom(f,1) end)
    f.up=tool(68,22,function() zoom(f,f:GetScale()+.05) end,false,"plus","Scale up","Increase meter size by 5%")
    f.density=tool(-20,75,function()
        UI.remember();f.cfg.compact=not f.cfg.compact
        arrangeRows(f);shared.refresh()
    end,true)
    f.footer=text(b,0,0,120,"CENTER")
    f.footer:ClearAllPoints();f.footer:SetPoint("BOTTOMLEFT",91,2)
    f.rows={}
    for i=1,29 do
        local row=CreateFrame("Frame",nil,b)
        fill(row,.075,.106,.145,i%2==1 and .94 or .56)
        row.bar=rect(row,0,0,1,21,.1,.4,.7);row.bar:SetDrawLayer("BORDER")
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetPoint("LEFT",2,0);row.icon:SetSize(19,19)
        row.name=text(row,26,1,120)
        local function numericColumn(offset,w)
            local col=text(row,0,1,w,"RIGHT")
            col:ClearAllPoints();col:SetPoint("RIGHT",-offset,0)
            return col
        end
        row.value=numericColumn(6,47)
        row.rate=numericColumn(60,53)
        row.amount=numericColumn(119,53)
        UI.bindSelect(row,"meter",function(self,mouse)
            if UI.unlocked or UI.saved or not self.data then return end
            if shared.db.mode==7 then
                if mouse=="LeftButton" and not f.echoView and self.downEcho and self.downEcho==self.data.echoKey then
                    f.echoView=self.downEcho;f.echoName=self.data.name
                elseif mouse=="RightButton" and f.echoView then f.echoView=nil
                else return end
                shared.scroll=0;shared.refresh();return
            end
            if shared.db.mode~=6 or self.downMask~=self.data.mask then return end
            if mouse=="LeftButton" and not f.schoolView then
                f.schoolView=self.data.mask
            elseif mouse=="RightButton" and f.schoolView then
                f.schoolView=nil
            else return end
            shared.scroll=0;shared.refresh()
        end)
        row:SetScript("OnMouseDown",function(self)
            UI.dragged=false;self.downMask=self.data and self.data.mask;self.downEcho=self.data and self.data.echoKey
        end)
        row:EnableMouse(true);row:SetScript("OnEnter",tooltip)
        row:SetScript("OnLeave",clearMeterTip);row:SetScript("OnHide",clearMeterTip)
        f.rows[i]=row
    end
    if f.cfg.compact==nil then f.cfg.compact=true end
    arrangeRows(f)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel",function(_,d) shared.scroll=math.max(0,shared.scroll-d);shared.refresh() end)
    f:SetResizable(true)
    if f.SetMinResize then f:SetMinResize(320,f.cfg.mini and 28 or 170);f:SetMaxResize(1000,800) end
    function f:finishResize()
        if not self.sizing then return end
        self.sizing=nil;self:StopMovingOrSizing()
        self.cfg.height=math.max(170,math.min(800,math.floor(self:GetHeight()+.5)))
        self.cfg.width=math.max(320,math.min(1000,math.floor(self:GetWidth()+.5)))
        self:SetSize(self.cfg.width,self.cfg.height);pos(self);place(self);shared.refresh();UI.sync()
    end
    UI.resizeEdges(f,function(dir)
        if f.cfg.mini then return end
        UI.remember();UI.dragged=true;f.sizing=dir;f:StartSizing(dir)
    end,function() f:finishResize() end)
    visibility(f)
end
local rates={"DPS","HPS","DTPS","/min",[6]="DPS",[7]="DPS"}
local function rank(a,b) if a.n==b.n then return a.name<b.name end return a.n>b.n end
-- Index just Echo sources once per completed fight. Live updates touch
-- the active fight plus those sources, never the entire skill history.
function UI.echoList(s,history)
    local list,byKey={},{}
    local all,echo=0,0
    local function include(key,r)
        if r.n<=0 and (r.triggers or 0)<=0 then return end
        local row=byKey[key]
        if not row then
            row={echoKey=key,spellId=r.spellId or tonumber(key:sub(2)),name=r.name,kind="Echo",icon=r.icon,n=0,hits=0,extra=0}
            list[#list+1]=row;byKey[key]=row
        end
        row.n=row.n+r.n;row.hits=row.hits+r.hits;row.extra=row.extra+r.extra
        UI.echoSignals(row,r,1)
        if key==shared.meter.echoView then UI.mergeLinks(row,r,1) end
        if not r.triggers then row.partial=true end
        if r.schools then UI.mergeSchools(row,r.schools,1) end
        echo=echo+r.n
    end
    if s==UI.data().total then history=s end
    if history then
        local cache=shared.meter.echoCache
        if not cache or cache.source~=history.rows[1] or cache.fights~=history.fights then
            cache={source=history.rows[1],fights=history.fights,sum=0,rows={}}
            for key,r in pairs(cache.source) do
                cache.sum=cache.sum+r.n
                if r.kind=="Echo" then cache.rows[key]=r end
            end
            shared.meter.echoCache=cache
        end
        all=cache.sum
        for key,r in pairs(cache.rows) do include(key,r) end
    end
    if s~=history then
        if s.echoDamageTotal then all=all+s.echoDamageTotal end
        for key,r in pairs(s.rows[1]) do
            if not s.echoDamageTotal then all=all+r.n end
            if r.kind=="Echo" then include(key,r) end
        end
    end
    if shared.meter.echoView then
        local selected=byKey[shared.meter.echoView]
        if not selected then return {},0,0,0 end
        list={}
        local damage,procs=selected.n,selected.triggers or 0
        local function source(name,n,count,unknown,id)
            if n<=0 and count<=0 then return end
            list[#list+1]={name=name,n=n,triggers=count,kind="Trigger",spellId=id,estimated=not unknown,
                unknown=unknown,hits=0,extra=0,icon=unknown and selected.icon or nil}
        end
        for name,x in pairs(selected.links or {}) do
            local n,count=x.damage or 0,x.triggers or 0
            source(name,n,count,false,x.spellId)
            damage=damage-n;procs=procs-count
        end
        source("Unattributed",math.max(0,damage),math.max(0,procs),true)
        echo=selected.n;all=echo
    end
    table.sort(list,rank)
    return list,echo,all,#list
end
-- User actions always redraw. Periodic ticks can reuse the previous ranking
-- until the selected tab receives another event. Threat is sampled separately.
local revisions={"hits","healCount","takenCount","procCount"}
-- Overall results can contain hundreds of old sources. Sort that history
-- once per tab/fight and merge only enough rows to fill the scrolled view.
local function historyFor(saved,mode)
    local h=shared.meter.history
    local old=saved.rows[mode]
    if h and h.saved==saved and h.fights==saved.fights and h.mode==mode and h.source==old then return h end
    h={saved=saved,fights=saved.fights,mode=mode,source=old,keys={},sum=0,over=0}
    for key,r in pairs(old) do
        if r.n>0 or mode==2 and r.extra>0 then
            h.keys[#h.keys+1]=key
            h.sum=h.sum+r.n
            if mode==2 then h.over=h.over+r.extra end
        end
    end
    table.sort(h.keys,function(a,b) return rank(old[a],old[b]) end)
    shared.meter.history=h
    return h
end
local function rankedRows(rows,mode,saved,limit)
    local history=saved and historyFor(saved,mode)
    local old=saved and saved.rows[mode]
    local changed={}
    local total,over,count=0,0,0
    if history then total,over,count=history.sum,history.over,#history.keys end
    for key,r in pairs(rows) do
        total=total+r.n
        if mode==2 then over=over+r.extra end
        local prev=old and old[key]
        if prev then
            -- Only mutate the current capture. Saved rows must survive resets.
            if prev.n>0 or mode==2 and prev.extra>0 then count=count-1 end
            r.n=r.n+prev.n;r.hits=r.hits+prev.hits;r.extra=r.extra+prev.extra
            if prev.schools then UI.mergeSchools(r,prev.schools,1) end
        end
        if r.n>0 or mode==2 and r.extra>0 then changed[#changed+1]=r end
    end
    count=count+#changed
    if limit==0 then return changed,total,over,count end
    table.sort(changed,rank)
    if not history or #history.keys==0 then return changed,total,over,count end
    local list,i,j={},1,1
    while #list<limit do
        local key=history.keys[j]
        if key and rows[key] then j=j+1
        else
            local a,b=changed[i],key and old[key]
            if not a and not b then break end
            if a and (not b or rank(a,b)) then list[#list+1]=a;i=i+1
            else list[#list+1]=b;j=j+1 end
        end
    end
    return list,total,over,count
end
local function advanceMeter(f,view)
    local seconds=math.max(0,GetTime()-view.origin)
    local rate=(shared.db.mode==4 and 60 or 1)/EchoLedgerRateSeconds(seconds)
    local summary=number(view.total*rate).." "..rates[shared.db.mode]
    if f.cfg.mini then setLabel(f.title,shared.mint..summary);return end
    setLabel(f.summary,shared.mint..summary.."|r  "..view.detail.."  "..muted..timeLabel(seconds).."  |cff72e7aeLIVE")
    if f.cfg.rate and shared.db.mode~=6 then
        for i=1,view.visible do
            local row=f.rows[i]
            setLabel(row.rate,number(row.data.n*rate))
        end
    end
end
shared.refresh=function(periodic)
    if not shared.meter or shared.meter.cfg.hidden then return end
    if not periodic and UI.meterMenu and UI.meterMenu:IsShown() then UI.meterMenu:paint() end
    local f,mode=shared.meter,shared.db.mode
    local current=EchoLedgerCurrentFight()
    local active=current and not current.stop and current or nil
    local sourceMode=mode>=6 and 1 or mode
    local revision=active and mode~=5 and active[revisions[sourceMode]]
    local totals=UI.data().total
    local view=f.rendered
    if periodic and view and not UI.saved and not f.sizing and view.mode==mode and view.overall==shared.db.overall
        and view.width==f:GetWidth() and view.height==f:GetHeight() and view.mini==f.cfg.mini
        and view.totalSet==totals and view.fights==totals.fights and view.active==active
        and view.source==totals.rows[sourceMode] then
        if not active then return end
        if mode==5 and view.threat then
            local same=true
            for i=2,16 do
                if active.roles[i]~=view.threat[i] then same=false;break end
            end
            if same then
                if not f.cfg.mini then
                    local seconds=math.max(0,GetTime()-view.origin)
                    setLabel(f.summary,view.threatPrefix..timeLabel(seconds).."  |cff72e7aeLIVE")
                end
                return
            end
        end
        if revision and revision==view.revision and (mode~=7 or view.procCount==active.procCount) then
            if mode~=7 then advanceMeter(f,view) end
            return
        end
    end
    local s,live,history=readSegment(sourceMode,mode==7 and shared.meter.echoView,mode==7)
    if UI.saved and UI.sample then s,live,history=UI.demo,false,nil end
    view=view or {}
    f.rendered=view
    view.mode=mode;view.overall=shared.db.overall;view.active=active;view.revision=revision
    view.procCount=active and active.procCount
    view.totalSet=totals;view.fights=totals.fights;view.mini=f.cfg.mini;view.source=totals.rows[sourceMode]
    view.width=f:GetWidth();view.height=f:GetHeight()
    local width=f:GetWidth()-14
    if f.wrapTabs~=(f:GetWidth()<438 and not f.cfg.mini) or f.echoMode~=(mode==7) then arrangeRows(f) end
    local count=math.min(f.cfg.maxRows,#f.rows,math.max(1,math.floor((f:GetHeight()-f.reserved)/f.step)))
    local list,total,over,numRows,allDamage
    local rate=(mode==4 and 60 or 1)/EchoLedgerRateSeconds(s.seconds)
    local summary
    if mode==5 then
        list={}
        local r=s.roles
        local cur=live and EchoLedgerCurrentFight().roles
        if cur then
            view.threat=view.threat or {}
            for i=2,16 do view.threat[i]=cur[i] end
            view.origin=GetTime()-s.seconds
        else view.threat=nil end
        local valid=cur and cur[13]>0
        summary=valid and ("Threat  "..pct(cur[14]/10)) or "No live threat"
        local function line(label,value) list[#list+1]={name=label,value=value} end
        line("Target status",valid and (cur[16]==1 and "Tanking" or "Off target") or "–")
        line("Raw threat",valid and number(cur[15]) or "–")
        line("Time tanking",pct((r[12] or 0)>0 and 100*(r[11] or 0)/r[12] or nil))
        line("Blocked",number(r[2]));line("Resisted",number(r[3]));line("Absorbed",number(r[4]))
        line("Dodges",number(r[5]));line("Parries",number(r[6]));line("Misses",number(r[7]))
        line("Healing received",number(r[10]))
        numRows=#list
    elseif mode==7 then
        list,total,allDamage,numRows=UI.echoList(s,history)
        view.total=total;view.allDamage=allDamage
        summary=f.echoView and ("~ "..f.echoName) or number(total).." echo dmg"
        setLabel(f.echoSource,muted..(f.echoView and "~ Skill" or "Echo"))
        setLabel(f.echoShare,muted..(f.echoView and "% Echo" or "% total"))
    else
        local data=s
        if mode==6 then
            data=UI.schoolRows(s,f.schoolView)
            if history then history=UI.schoolRows(history,f.schoolView) end
        end
        if s==totals then
            -- Post-combat scrolling, resizing and the next pull share one ranking.
            local h=historyFor(data,sourceMode)
            if not h.ordered then
                h.ordered={}
                for i,key in ipairs(h.keys) do h.ordered[i]=data.rows[sourceMode][key] end
            end
            list,total,over,numRows=h.ordered,h.sum,h.over,#h.keys
        else
            list,total,over,numRows=rankedRows(data.rows[sourceMode],sourceMode,history,f.cfg.mini and 0 or shared.scroll+count)
        end
        view.total=total;view.origin=GetTime()-s.seconds
        summary=number(total*rate).." "..rates[mode]
    end
    if f.cfg.mini then
        f.title:SetWidth(f:GetWidth()-44);setLabel(f.title,shared.mint..summary);f.title:Show()
        return
    end
    f.title:Hide()
    local period=shared.db.overall and "Overall" or live and "Current fight" or "Last fight"
    caption(f.size,shared.mint..math.floor(f:GetScale()*100+.5).."%","Scale meter","Right-click for slider. Left-click resets. Scroll to scale.")
    caption(f.density,(f.cfg.compact and shared.mint.."Compact" or muted.."Standard"),
        f.cfg.compact and "Use taller rows" or "Show more sources","Click to switch row spacing")
    local tabX=7
    for i,t in ipairs(f.tabs) do
        local second=f.wrapTabs and i>4
        if second and i==5 then tabX=7 end
        local span=f.wrapTabs and (second and width/3 or (width-22)/4) or (width-22)*(#modes[i]+2)/57
        local w=span-2
        if t.tabWidth~=w or t.tabX~=tabX or t.second~=second then
            t.tabWidth=w;t.tabX=tabX;t.second=second
            t:SetWidth(w);t.label:SetWidth(w);t.line:SetWidth(w)
            t:ClearAllPoints();t:SetPoint("TOPLEFT",tabX,second and -26 or -2)
        end
        tabX=tabX+span
        if not periodic or t.fontWidth~=w then
            t.fontWidth=w
            local size=math.min(shared.db.hud.size,math.floor(w*1.65/#modes[i]))
            local path=shared.db.hud.font==1 and fontRoot.."consolab.ttf" or shared.db.hud.font==2 and "Fonts\\FRIZQT__.TTF" or "Fonts\\ARIALN.TTF"
            if not t.label:SetFont(UI.skinFont(path),size,"") then
                if not t.label:SetFont("Fonts\\FRIZQT__.TTF",math.max(9,size-1),"") then t.label:SetFontObject(GameFontNormal) end
            end
        end
        if not periodic or t.meterPeriod~=period or t.meterMode~=mode then
            t.meterPeriod=period;t.meterMode=mode
            caption(t,(i==mode and shared.mint or muted)..modes[i],modes[i],period..". Right-click to switch period. Drag when unlocked.")
            if i==mode then
                t.selected:Show();t.line:Show()
            else
                t.selected:Hide();t.line:Hide()
            end
        end
    end
    f.summary:SetWidth(width-57)
    local detail=mode==5 and "Target" or number(total).." total"
    if mode==6 and f.schoolView or mode==7 and f.echoView then
        caption(f.back,shared.mint.."< Back",mode==7 and "All Echoes" or "All elements")
        f.back:Show();f.report:Hide()
    else f.back:Hide();f.report:Show() end
    if mode==7 then detail=f.echoView and number(total).." dmg" or pct(100*total/math.max(1,allDamage)).." of "..number(allDamage) end
    if mode==6 then detail=UI.schoolTitle(f.schoolView).."  "..number(total).." total" end
    if mode==2 then
        detail=number(total).." healed  "..number(over).." OH"
        if width>=450 and total+over>0 then detail=detail.."  "..pct(100*total/(total+over)).." effective" end
    end
    view.detail=detail
    if mode==5 then view.threatPrefix=shared.mint..summary.."|r  "..detail.."  "..muted end
    local stamp=mode==7 and (shared.db.overall and "Overall" or live and "Live" or "Last") or timeLabel(s.seconds)..(live and "  |cff72e7aeLIVE" or "")
    setLabel(f.summary,(UI.saved and UI.sample and gold.."Sample|r " or "")..shared.mint..summary.."|r  "..detail.."  "..muted..stamp)
    shared.scroll=math.min(shared.scroll,math.max(0,numRows-count))
    view.visible=math.min(count,numRows-shared.scroll)
    local color=mode==7 and {.37,.26,.66} or UI.meterColor(sourceMode)
    for i,row in ipairs(f.rows) do
        local r=i<=count and list[i+shared.scroll]
        if r then
            if not row:IsShown() then row:Show() end
            setLabel(row.name,mode==6 and r.kind=="Echo" and ("Echo • "..r.name) or r.name)
            if mode==6 then color=r.paint end
            local changed=UI.elements(row,(mode==6 or (mode==1 or mode==7) and f.cfg.elements) and r.schools)
            if changed or not periodic or row.layoutMode~=mode or row.layoutWidth~=width or row.layoutVersion~=f.layoutVersion then
                row.layoutWidth=width;row.layoutMode=mode;row.layoutVersion=f.layoutVersion
                row:SetWidth(width);row.value:SetWidth(mode==5 and 90 or 47)
                if mode==5 then
                    row.name:SetWidth(width-125);row.name:ClearAllPoints();row.name:SetPoint("LEFT",7,0)
                    row.value:Show();row.value:ClearAllPoints();row.value:SetPoint("RIGHT",-6,0)
                    row.bar:Hide();row.icon:Hide();row.rate:Hide();row.amount:Hide()
                else UI.columns(row,width,mode==6,mode==7) end
            end
            if mode==5 then
                if row.data then clearMeterTip(row);row.data=nil end
                setLabel(row.value,gold..r.value)
            else
                row.data=r
                local c=f.cfg
                if c.bars then
                    local w=math.max(1,width*r.n/math.max(1,c.barBasis==2 and (allDamage or total) or list[1].n))
                    if row.fillWidth~=w then row.fillWidth=w;row.bar:SetWidth(w) end
                    local alpha=(c.barAlpha or 78)/100
                    if not periodic or row.fillR~=color[1] or row.fillG~=color[2] or row.fillB~=color[3]
                        or row.fillAlpha~=alpha or row.finish~=shared.db.hud.texture or row.skin~=UI.themeBars then
                        row.skin=UI.themeBars
                        UI.paint(row.bar,color[1],color[2],color[3],alpha)
                        row.fillR,row.fillG,row.fillB=color[1],color[2],color[3]
                        row.fillAlpha,row.finish=alpha,shared.db.hud.texture
                    end
                end
                if row.icon:IsShown() then
                    local icon=r.icon
                    if not icon and GetSpellTexture then
                        if row.lookupName~=r.name or not periodic or GetTime()>=row.lookupDue then
                            row.lookupName=r.name;row.lookupIcon=GetSpellTexture(r.name)
                            row.lookupDue=GetTime()+(row.lookupIcon and 30 or 1)
                        end
                        icon=row.lookupIcon
                    end
                    icon=icon or meterFallback[sourceMode]
                    if icon~=row.art then row.icon:SetTexture(icon);row.art=icon end
                end
                setLabel(row.amount,number(r.n))
                if mode==7 then
                    local count=r.triggers>0 and ((r.estimated and "~" or "")..number(r.triggers)..(r.partial and "+" or "")) or "-"
                    setLabel(row.rate,muted..count)
                else setLabel(row.rate,number(r.n*rate)) end
                local efficiency=mode==2 and shared.db.hud.healFX.efficiency
                setLabel(row.value,(efficiency and shared.mint or gold)..pct(100*r.n/math.max(1,efficiency and r.n+r.extra or allDamage or total)))
                if GameTooltip:IsOwned(row) and (not periodic or row.tipName~=r.name or row.tipId~=r.spellId
                    or GetTime()>=(row.tipDue or 0)) then tooltip(row) end
            end
        elseif row:IsShown() then
            UI.elements(row,nil);row.data=nil;row:Hide()
        end
    end
    local footer=numRows==0 and "No data yet" or ("%d–%d of %d"):format(shared.scroll+1,math.min(shared.scroll+count,numRows),numRows)
    local space=f:GetWidth()-238
    if numRows>0 and space>=255 and mode~=5 and mode~=7 then footer=footer.."   "..(mode==6 and "Damage / Share" or UI.columnLabels(mode)) end
    if mode==7 and numRows==0 then footer=f.echoView and "No sources" or "No Echoes" end
    f.footer:SetWidth(space);setLabel(f.footer,muted..footer)
end

shared.arrangeRows=arrangeRows
shared.buildMeter=buildMeter
shared.rates=rates
end)
