EchoLedgerModule("Menu", function(UI,shared)
local fill=shared.fill
local text=shared.text
local place=shared.place
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local locked=shared.locked
local frame=shared.frame
local replacing=shared.replacing
local panelFont=shared.panelFont
local shortcuts=shared.shortcuts
local tiles=shared.tiles
local captions=shared.captions

local function well(f)
    local bg=fill(f,.018,.028,.046,.99)
    local icon=f:CreateTexture(nil,"ARTWORK")
    icon:SetPoint("TOPLEFT",3,-3);icon:SetPoint("BOTTOMRIGHT",-3,3)
    if icon.SetTexCoord then icon:SetTexCoord(.07,.93,.07,.93) end
    local stripe=f:CreateTexture(nil,"OVERLAY")
    stripe:SetPoint("BOTTOMLEFT",2,1);stripe:SetPoint("BOTTOMRIGHT",-2,1);stripe:SetHeight(2)
    return icon,stripe,bg
end
local function newTile(i,s)
    local f=frame("EchoLedgerMenuTile"..i)
    f:SetFrameStrata("MEDIUM");f:RegisterForDrag("LeftButton")
    f.icon,f.edge,f.back=well(f)
    f.bg=f.back;f.menuIndex=i
    f.hoverFill=fill(f,.25,.58,.9,.18);f.hoverFill:SetDrawLayer("BORDER")
    UI.highlight(f,f.edge,f.hoverFill)
    f.title=text(f,0,0,66,"CENTER")
    f.title:ClearAllPoints();f.title:SetPoint("BOTTOM",0,2)
    if f.title.SetWordWrap then f.title:SetWordWrap(false) end
    UI.fonts[f.title]=nil;f.title:SetText(captions[i])
    f.icon:SetTexture("Interface\\Icons\\"..s[3])
    f:SetScript("OnDragStart",function() UI.startMove(f) end)
    f:SetScript("OnDragStop",function() UI.finishMove(f) end)
    UI.bindSelect(f,"menu",function(_,key)
        if key=="RightButton" and (UI.unlocked or UI.saved) and not locked() then
            UI.remember();UI.setDock(f);shared.db.hud.shortcuts.offsets[i]=nil;UI.updateExtras(true);UI.sync()
        end
    end)
    local direct=i==1 and UI.togglePaper or i==2 and UI.toggleBook or i==10 and UI.gameWindow or i==3 and UI.talentShortcut
        or i==4 and function(_,mouse) UI.records(2,mouse) end
        or i==8 and function(_,mouse) UI.dungeonClick(mouse) end
        or i==12 and function() UI.toggleBags() end
        or i==13 and function() UI.toggleGroup() end
        or i==14 and function(_,mouse)
            if mouse=="RightButton" then UI.openAstral("portals")
            elseif EchoLedgerAstral and EchoLedgerAstral:IsShown() then EchoLedgerAstral:Hide()
            else UI.openAstral() end
        end
    local b=CreateFrame("Button",nil,UIParent,not direct and "SecureActionButtonTemplate" or nil)
    UI.hudRoots[b]="Menu "..i
    if direct then b:SetScript("OnClick",direct) end
    b:SetFrameStrata("MEDIUM");b:SetFrameLevel(f:GetFrameLevel()+3)
    b:SetClampedToScreen(true);b:RegisterForClicks("AnyUp")
    if not direct then b:SetAttribute("type","click") end
    local function hover(self)
        UI.hover(f,true)
        if UI.tips("menu"..i) then
            GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(s[2])
            if i==14 then GameTooltip:AddLine("Left-click to toggle Astral. Right-click for Portals.",.7,.85,1) end
            if i==8 then GameTooltip:AddLine("Left-click for Finder. Right-click for Ledger dungeons.",.7,.85,1) end
            GameTooltip:Show()
        end
    end
    local function leave(self) UI.hover(f,false);UI.clearHelp(self) end
    b:SetScript("OnHide",function() UI.hover(f,false,true);UI.clearHelp(b) end)
    b:SetScript("OnEnter",hover);b:SetScript("OnLeave",leave)
    f:SetScript("OnEnter",hover);f:SetScript("OnLeave",leave)
    if i==12 then
        f.count=text(f,1,1,32,"RIGHT")
        f.count:ClearAllPoints();f.count:SetPoint("TOPRIGHT",-2,0)
    end
    f.hit=b;f.direct=direct
    f.afterMove=function()
        shared.db.hud.shortcuts.offsets[i]={x=f.cfg.x,y=f.cfg.y}
        if UI.unlocked then b.cfg=f.cfg;place(b) end
    end
    tiles[i]=f
    return f
end
local function capacity()
    local free,total=0,0
    for bag=0,4 do
        if GetContainerNumFreeSlots then free=free+(GetContainerNumFreeSlots(bag) or 0) end
        if GetContainerNumSlots then total=total+(GetContainerNumSlots(bag) or 0) end
    end
    return free,total
end
-- Group only immediately neighboring manual tiles. Work on temporary
-- geometry so switching alignment off restores the original free positions.
local function alignMenu(layout,c,sw,sh,gap)
    if shared.db.hud.freePlacement or not c.align or shared.db.hud.edgeSnap<=0 then return end
    local tolerance=math.min(10,shared.db.hud.edgeSnap)
    local list={}
    for i,box in pairs(layout) do
        local pin=c.offsets[i]
        if pin and not pin.free and not c.muted[i] then
            box.pw=box.w*box.opt.scale;box.ph=box.h*box.opt.scale
            box.cx=box.x*sw;box.bottom=box.y*sh+box.ph
            list[#list+1]=box
        end
    end
    table.sort(list,function(a,b) return a.cx<b.cx end)
    for i,first in ipairs(list) do
        if not first.aligned then
            local row={first}
            local last=first
            local width=first.pw
            local bottom=first.bottom
            local height=first.ph
            for j=i+1,#list do
                local box=list[j]
                local dx=box.cx-last.cx-(box.pw+last.pw)/2
                if not box.aligned and math.abs(box.bottom-first.bottom)<=tolerance
                    and dx<=gap+tolerance and dx>=-math.max(tolerance,math.min(box.pw,last.pw)*.4) then
                    row[#row+1]=box;last=box
                    width=width+gap+box.pw;bottom=bottom+box.bottom;height=math.max(height,box.ph)
                end
            end
            if #row>1 and width<=sw then
                local edge=clamp(first.cx-first.pw/2,0,sw-width)
                bottom=clamp(math.floor(bottom/#row+.5),height,sh)
                for _,box in ipairs(row) do
                    box.aligned=true
                    box.x=(edge+box.pw/2)/sw;box.y=(bottom-box.ph)/sh
                    edge=edge+box.pw+gap
                end
            end
        end
    end
end
local function menu(force)
    local c=shared.db.hud.shortcuts
    local on=c.enabled and replacing("Bags and menu") and CharacterMicroButton and MainMenuBarBackpackButton and true or false
    if not force and on==UI.menuActive then return end
    local targets={}
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local rows,layout={},{}
    local gap=c.gap*c.scale
    for i,s in ipairs(shortcuts) do
        if (UI.peek or (on and not c.muted[i])) and (_G[s[1]] or i==8 or i==10 or i==3 or i==13 or i==14) then
            local opt=UI.tileOptions(c,i)
            local w=opt.style==2 and opt.size or math.max(opt.width,opt.style==1 and opt.size or 1)
            local h=opt.style==1 and opt.size+opt.labelSize+7 or opt.style==3 and math.max(opt.textHeight,opt.labelSize+6) or opt.size
            local pin=c.offsets[i]
            local box={opt=opt,w=w,h=h};layout[i]=box
            if pin then box.x=pin.x;box.y=pin.y
            else
                local row=rows[#rows]
                if not row or #row>=c.columns or row.w+gap+w*opt.scale>sw*.34 then
                    row={w=0,h=0};rows[#rows+1]=row
                end
                row[#row+1]=box
                row.w=row.w+(#row>1 and gap or 0)+w*opt.scale
                row.h=math.max(row.h,h*opt.scale)
            end
        end
    end
    local bottom=9
    for _,row in ipairs(rows) do
        local x=sw-9-row.w
        for _,box in ipairs(row) do
            local scale=box.opt.scale
            box.x=(x+box.w*scale/2)/sw;box.y=1-(bottom+box.h*scale)/sh
            x=x+box.w*scale+gap
        end
        bottom=bottom+row.h+gap
    end
    alignMenu(layout,c,sw,sh,gap)
    for i,s in ipairs(shortcuts) do
        local src=_G[s[1]]
        local f=tiles[i]
        if on and src then targets[src]=s[1] end
        local box=layout[i]
        if box then
            f=f or newTile(i,s)
            local opt=box.opt
            local width,height,scale,size=box.w,box.h,opt.scale,opt.size
            local tint=palette[opt.accent-1] or palette[shared.db.hud.accent]
            f.cfg={scale=scale,x=box.x,y=box.y}
            f:SetSize(width,height);f.title:SetSize(width-2,opt.labelSize+5);place(f);f:SetAlpha((not on or c.muted[i]) and .72 or opt.opacity/100)
            local fontSize=opt.labelSize
            if opt.style~=2 then
                fontSize=math.max(9,math.min(fontSize,math.floor((width-6)/(.58*#captions[i]))))
            end
            panelFont(f.title,opt,fontSize,opt.outline)
            local ink=UI.tint(opt.textColor)
            f.title:SetText((ink and ink[2] or UI.buttonColor or opt.colored and tint[2] or "|cffffffff")..captions[i].."|r")
            if f.icon.SetTexCoord then local z=opt.crop/100;f.icon:SetTexCoord(z,1-z,z,1-z) end
            UI.previewTag(f,not on or c.muted[i])
            local base=UI.chromeColor("row")
            f.back:SetTexture(base[1],base[2],base[3],.98)
            f.icon:ClearAllPoints();f.icon:SetPoint("TOP",0,-3);f.icon:SetSize(size-6,size-6)
            f.title:ClearAllPoints()
            if opt.style==3 then f.title:SetPoint("CENTER",0,1) else f.title:SetPoint("BOTTOM",0,2) end
            show(f.title,opt.style~=2);show(f.icon,opt.style~=3)
            if f.count then show(f.count,opt.style~=3 and opt.freeSpace) end
            UI.surface(f,"menu"..i)
            show(f.edge,opt.stripe and shared.db.hud.surfaces["menu"..i].preset==1)
            f.edge:SetTexture(tint[3],tint[4],tint[5],.95)
            f:EnableMouse(UI.unlocked or UI.saved~=nil);f:Show()
            local b=f.hit
            if b.preview then UnregisterStateDriver(b,"visibility");b.preview=nil end
            if UI.saved or UI.unlocked then
                if b.committed and RegisterStateDriver and UnregisterStateDriver then
                    RegisterStateDriver(b,"visibility","[combat] show; hide");b.preview=true
                else b:Hide() end
            else
                b.cfg=f.cfg;b:SetSize(width,height);place(b)
                if not f.direct then b:SetAttribute("clickbutton",src) end
                b:Show();b.committed=true
            end
        elseif f then
            if f.hit.preview then UnregisterStateDriver(f.hit,"visibility");f.hit.preview=nil end
            f:Hide();f.hit:Hide();f.hit.committed=nil
        end
    end
    UI.menuTargets=targets;UI.menuActive=on
end

shared.capacity=capacity
shared.menu=menu
end)
