EchoLedgerModule("Astral", function(UI,shared)
local F=UI.field
local text,fill,rect=shared.text,shared.fill,shared.rect
local tabs={{"portals","Portals"},{"farm","Tome atlas"},{"wishlist","Wishlist"},{"impact","Echo impact"},
    {"survival","Survival"},{"anvil","Anvil"},{"specs","Spec preview"},{"diagnostics","Diagnostics"}}
local gold,mint,violet,dim="|cffffce81","|cff67e5d1","|cffb7abff","|cff96abc7"
UI.astralTabs=tabs
local options=F.options
local cadence={.25,.5,1}
local f,guide,pin,refresh,open,updateGuide
local markers={}
local function hideMarkers()
    if not pin or not pin.target then return end
    for _,m in ipairs(markers) do m:Hide() end
    pin.target=nil;pin.list=nil
end
local function button(parent,x,y,w,label,fn)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(w,29);b:SetPoint("TOPLEFT",x,-y)
    b.bg=UI.chromeFill(b,"control")
    b.label=text(b,3,5,w-6,"CENTER");b.label:SetText(label)
    UI.highlight(b)
    b:SetScript("OnEnter",function(self) UI.hover(self,true) end)
    b:SetScript("OnLeave",UI.leaveButton)
    b:SetScript("OnClick",fn)
    return b
end
local function drag(frame)
    frame:SetMovable(true);frame:EnableMouse(true);frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
end
-- Screen-space bearing relative to character facing. The camera may
-- orbit independently. Reuse the last position between provider updates.
local function playerTrail()
    local t=guide.trail
    local c=options()
    local facing=F.point and c.playerTrail~=false and guide.north and GetPlayerFacing and GetPlayerFacing()
    if not facing then
        if t then t:Hide() end
        return
    end
    local n,w=F.point.north-guide.north,F.point.west-guide.west
    if t and t:IsShown() and t.n==n and t.w==w and t.facing==facing and
        t.height==(c.trailHeight or 100) and t.maxLength==(c.trailLength or 175) then return end
    local distance=math.sqrt(n*n+w*w)
    if distance<10 then
        if t then t:Hide() end
        return
    end
    if not t then
        t=CreateFrame("Frame",nil,UIParent)
        guide.trail=t
        t:SetSize(1,1);t:SetFrameStrata("LOW");t:EnableMouse(false)
        for i=1,9 do
            local dot=t:CreateTexture(nil,"ARTWORK")
            dot:SetTexture("Interface\\Cooldown\\star4")
            dot:SetVertexColor(.75,.49,1)
            if dot.SetBlendMode then dot:SetBlendMode("ADD") end
            local size=29-i
            dot:SetSize(size,size)
            local rim=rect(t,0,0,9,9,.16,.05,.31,.95)
            rim:SetDrawLayer("OVERLAY",1);rim:ClearAllPoints();rim:SetPoint("CENTER",dot,"CENTER")
            local core=rect(t,0,0,5,5,.96,.89,1,1)
            core:SetDrawLayer("OVERLAY",2);core:ClearAllPoints();core:SetPoint("CENTER",dot,"CENTER")
            t[i]=dot
        end
    end
    t.n,t.w,t.facing,t.maxLength=n,w,facing,c.trailLength or 175
    local co,si=math.cos(facing),math.sin(facing)
    local dx,dy=(n*si-w*co)/distance,(n*co+w*si)/distance
    local length=(c.trailLength or 175)*math.min(1,distance/35)
    local height=c.trailHeight or 100
    if t.height~=height then
        t.height=height
        t:ClearAllPoints();t:SetPoint("CENTER",UIParent,"CENTER",0,-height)
    end
    if not t.dx or math.abs(dx-t.dx)>.002 or math.abs(dy-t.dy)>.002 or length~=t.length then
        t.dx,t.dy,t.length=dx,dy,length
        for i=1,9 do
            local s=16+i*length/9
            local dot=t[i]
            dot:ClearAllPoints();dot:SetPoint("CENTER",t,"CENTER",s*dx,s*dy)
        end
    end
    if not t:IsShown() then t:Show() end
end
local function clearGuide()
    F.target=nil;F.source=nil;F.point=nil;F.checkPortal=false
    if UI.clearSearchTrail then UI.clearSearchTrail() end
    if UI.portalTrail then UI.portalTrail() end
    hideMarkers()
    if pin then pin:Hide();pin.px=nil end
    if guide then guide:Hide();playerTrail() end
end
local function placePin(x,y)
    local host=WorldMapButton or WorldMapDetailFrame
    if not host or not WorldMapFrame or not WorldMapFrame:IsShown() or not x or not y or x<0 or y<0 or x>1 or y>1 then
        if pin and pin.px then pin:Hide();pin.px=nil;hideMarkers() end
        return
    end
    if not pin then
        pin=CreateFrame("Frame",nil,host);pin:SetSize(22,22)
        pin:SetFrameLevel(host:GetFrameLevel()+15)
        local art=pin:CreateTexture(nil,"OVERLAY");art:SetAllPoints(pin)
        art:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        text(pin,-50,21,122,"CENTER"):SetText(gold.."Astral")
    end
    local w,h=host:GetWidth(),host:GetHeight()
    local px,py=w*x,h*y
    if px~=pin.px or py~=pin.py then
        pin.px,pin.py=px,py
        pin:ClearAllPoints();pin:SetPoint("CENTER",host,"TOPLEFT",px,-py);pin:Show()
    end
    if F.target and options().markers~=false then
        local list=F.read("Portals","Open")
        if pin.list~=list or pin.w~=w or pin.h~=h or pin.target~=F.target then
            hideMarkers()
            pin.list,pin.w,pin.h,pin.target=list,w,h,F.target
            local z=ProjectEbonhold.PortalData[F.point.area]
            local count=0
            for _,p in ipairs(list or {}) do
                if p.area==F.point.area and p.id~=F.target and p.map==F.point.map then
                    local u=(z.left-p.y)/(z.left-z.right)
                    local v=(z.top-p.x)/(z.top-z.bottom)
                    if u>=0 and u<=1 and v>=0 and v<=1 then
                        count=count+1
                        local dot=markers[count]
                        if not dot then
                            dot=host:CreateTexture(nil,"OVERLAY")
                            dot:SetSize(13,13)
                            dot:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_3")
                            markers[count]=dot
                        end
                        dot:ClearAllPoints();dot:SetPoint("CENTER",host,"TOPLEFT",u*w,-v*h);dot:Show()
                    end
                end
            end
        end
    else hideMarkers() end
end
updateGuide=function()
    if not F.point and not F.source then clearGuide();return end
    if F.source then
        local src=F.source
        local x,y=src.zx,src.zy
        local map=GetMapInfo and GetMapInfo()
        if map==src.zone then placePin(x,y) else placePin() end
        return
    end
    local p=F.point
    if F.target and F.checkPortal then
        local list,map=F.read("Portals","Open")
        F.checkPortal=false
        if list then
            local found=false
            for _,v in ipairs(list) do if v.id==F.target and v.map==map then found=true;break end end
            if not found then clearGuide();return end
        end
    end
    local pos,reason
    if p.file then
        pos,reason=UI.searchPosition(p)
        if reason=="entered" then clearGuide();return end
        if reason=="inside" then UI.trackSearch(p.nextPoint);return end
    else pos=F.read("Ebonhold","PlayerPosition") end
    local here=p.file and GetMapInfo and GetMapInfo()==p.file or p.area and GetCurrentMapAreaID and GetCurrentMapAreaID()==p.area
    if here and (not p.indoor or pos) then placePin(p.x,p.y) else placePin() end
    if UI.portalTrail then UI.portalTrail(p,pos,here and pin and pin.px and (WorldMapButton or WorldMapDetailFrame)) end
    if not pos or not pos.north or not pos.west or pos.serverMap~=p.map then
        local hint=reason or "Position unavailable on this map"
        if guide.north~=false or guide.hint~=hint then
            guide.north=false;guide.hint=hint;playerTrail();guide.note:SetText(dim..hint)
        end
        return
    end
    if guide.north==pos.north and guide.west==pos.west then return end
    guide.north,guide.west=pos.north,pos.west
    playerTrail()
    local n,w=p.north-pos.north,p.west-pos.west
    local d=math.sqrt(n*n+w*w)
    local ns=math.abs(n)>d*.38 and (n>0 and "N" or "S") or ""
    local ew=math.abs(w)>d*.38 and (w>0 and "W" or "E") or ""
    guide.note:SetText(d<10 and mint..(p.arrival or "At portal") or mint..ns..ew..("   %.0f yd   /   straight line"):format(d))
end
local function track(r)
    if not guide then
        guide=CreateFrame("Frame","EchoLedgerWaypoint",UIParent)
        guide:SetSize(330,54);guide:SetPoint("TOP",0,-115);drag(guide)
        UI.chromeFill(guide,"panel");rect(guide,0,0,3,54,.54,.44,1)
        guide.title=text(guide,12,6,278);guide.note=text(guide,12,28,292)
        button(guide,296,11,26,"X",clearGuide)
        local elapsed,turn=0,0
        guide:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            turn=turn+dt
            if turn>=.04 and F.point then turn=0;playerTrail() end
            if elapsed>=(cadence[options().guideSeconds] or .5) then elapsed=0;updateGuide() end
        end)
    end
    clearGuide()
    if r.waypoint then
        F.point=r.waypoint
        guide.north=nil
        guide.title:SetText(violet..F.point.title)
    elseif r.portal then
        local p=r.portal
        F.target=p.id;F.point={area=p.area,map=p.map,north=p.x,west=p.y,x=r.x,y=r.y,title=r.title}
        F.checkPortal=true
        guide.north=nil
        guide.title:SetText(violet..r.title..gold..("   %.1f, %.1f"):format(r.x*100,r.y*100))
    else
        F.source=r.src
        local x,y=r.src.zx,r.src.zy
        guide.title:SetText(violet..r.title)
        guide.note:SetText(mint..(r.src.zone or "Unknown")..(x and y and ("   %.1f, %.1f"):format(x*100,y*100) or ""))
    end
    guide:SetScale((options().guideScale or 100)/100)
    guide:Show();updateGuide()
end
-- Native Demonic Portal buttons are pooled and have no ID. Resolve the
-- current anchor at click time, using the same bounds as portal_pins.lua.
local function followNative(b,key)
    if key~="LeftButton" then return end
    local _,host,anchor,x,y=b:GetPoint(1)
    if not host or host~=WorldMapDetailFrame or anchor~="TOPLEFT" or not x or not y then return end
    local area=GetCurrentMapAreaID and GetCurrentMapAreaID()
    local z=ProjectEbonhold and ProjectEbonhold.PortalData and ProjectEbonhold.PortalData[area]
    if not z or z.left==z.right or z.top==z.bottom then return end
    F.connect()
    local list,map=F.read("Portals","Open")
    if map and map~=z.map then return end
    local best,distance=nil,2
    for _,p in ipairs(list or z.portals or {}) do
        if not list or (p.area==area and p.map==z.map) then
            local u,v=(z.left-p.y)/(z.left-z.right),(z.top-p.x)/(z.top-z.bottom)
            local d=(u*host:GetWidth()-x)^2+(v*host:GetHeight()+y)^2
            if d<distance then
                best={portal={area=area,map=z.map,id=p.id,x=p.x,y=p.y},x=u,y=v,title="Demonic Portal #"..p.id}
                distance=d
            end
        end
    end
    if not best then return end
    if best.portal.id==F.target then clearGuide() else track(best) end
    if f then f.dirty=true end
end
local hooked
local function bindPortals()
    local tip=ProjectEbonholdPortalTooltip
    if not tip or hooked==tip or not tip.HookScript then return end
    hooked=tip
    tip:HookScript("OnShow",function(self)
        local b=self:GetOwner()
        if not b or not b.GetScript or not b.IsObjectType or not b:IsObjectType("Button") then return end
        if not b.ledgerPortal then
            if b:GetScript("OnClick") then return end
            b:HookScript("OnClick",followNative)
            b.ledgerPortal=true
        end
        self:AddLine("Echo Ledger  /  Click to track or stop",.72,.62,1)
    end)
end
bindPortals()
function UI.trackSearch(p)
    if not p then clearGuide();return end
    track({waypoint=p})
end
function UI.trackPortal(id)
    local list,map=F.read("Portals","Open")
    for _,p in ipairs(list or {}) do
        if p.id==id and p.map==map then
            local z=ProjectEbonhold and ProjectEbonhold.PortalData and ProjectEbonhold.PortalData[p.area]
            if z and z.left~=z.right and z.top~=z.bottom then
                track({portal=p,title="Demonic Portal #"..id,x=(z.left-p.y)/(z.left-z.right),y=(z.top-p.x)/(z.top-z.bottom)})
                return
            end
        end
    end
    clearGuide();shared.say("Portal no longer available.")
end
local function mapOpen()
    if InCombatLockdown and InCombatLockdown() then
        if UI.zoneMap(true) then f:Hide() else F.notice="No destination map available" end
        return
    end
    if F.source then
        if not F.read("ClientData","OpenMap",F.source.zone) then F.notice="Map unavailable for this source" end
    elseif F.target and SetMapByID and WorldMapFrame and ShowUIPanel then
        if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
        SetMapByID(F.point.area)
    else F.notice="Track a destination first";return end
    updateGuide()
    if WorldMapFrame and WorldMapFrame:IsShown() then f:Hide() end
end
local function selectRow(b)
    local r=b.entry
    if not r then return end
    F.notice=nil
    if r.portal then track(r)
    elseif r.src then
        track(r)
        F.notice=F.read("AffixLoot","TomeEnemy",r.src) or (r.src.vendor and "Vendor source" or "No confirmed enemy data")
    elseif r.family then F.family=r.family;open("farm");return
    elseif r.link then
        F.bag,F.slot=r.bag,r.slot
        F.notice=r.title.."   /   "..r.value
    elseif r.icon and GetSpellInfo then
        local desc=F.read("EchoCatalog","Description",r.icon,1)
        F.notice=type(desc)=="string" and desc or r.title
    else return end
    refresh()
end
local function displayValue(r)
    if r.portal and r.dist then return ("%.0f yd"):format(r.dist) end
    return r.value
end
local function drawRows()
    local rows=f.filtered
    f.offset=math.min(math.max(0,f.offset),math.max(0,#rows-8))
    if f.tab=="portals" then F.order(rows,f.offset+8) end
    for i,b in ipairs(f.rows) do
        local r=rows[i+f.offset]
        b.entry=r
        if r then
            local selected=r==F.selected or r.portal and r.portal.id==F.target or r.src and r.src==F.source
            UI.chrome(b.bg,selected and "selected" or "row")
            local art=r.icon and GetSpellInfo and select(3,GetSpellInfo(r.icon)) or r.link and GetItemIcon and GetItemIcon(r.link)
            if art then b.art:SetTexture(art);b.art:Show();b.index:Hide()
            else b.art:Hide();b.index:Show();b.index:SetText(violet..(i+f.offset)) end
            b.label:SetText(r.title);b.detail:SetText(dim..r.detail)
            b.value:SetText((r.protected and gold or mint)..displayValue(r))
            if r.ratio and r.ratio>0 then b.bar:SetWidth(604*math.min(1,r.ratio));b.bar:Show() else b.bar:Hide() end
            b:Show()
        else b:Hide() end
    end
    f.count:SetText(dim..(#rows==0 and "0 results" or ("%d-%d / %d"):format(f.offset+1,math.min(#rows,f.offset+8),#rows)))
    f.empty:SetText(#rows==0 and (f.query~="" and "No results. Try a shorter search." or f.emptyHint) or "")
end
local function filter()
    if f.query=="" then f.filtered=f.data;drawRows();return end
    f.filtered={}
    for _,r in ipairs(f.data) do
        if (r.title.." "..r.detail.." "..displayValue(r)):lower():find(f.query,1,true) then
            f.filtered[#f.filtered+1]=r
        end
    end
    drawRows()
end
local function actions()
    local tab=f.tab
    local labels={}
    if tab=="portals" then labels={"Refresh",F.localOnly and "All areas" or "This area","Closest","Map","Stop"}
    elseif tab=="farm" then labels={"Show all","Map","Stop","Refresh"}
    elseif tab=="anvil" then labels={"Extract cost","Apply cost","Upgrade",options(true).guard==false and "Set guard" or F.allowSale and "Guard off" or "Guard on","Sync"}
    elseif tab=="specs" then labels={"Spec 1","Spec 2","Spec 3","Spec 4","Spec 5"}
    elseif tab=="diagnostics" then labels={UI.perf and "End capture" or "Record 90s","Lag report","Refresh"}
    elseif tab=="impact" then labels={"Refresh","Clear view"}
    else labels={"Refresh"} end
    for i,b in ipairs(f.actions) do
        if labels[i] then
            b.label:SetText((tab=="specs" and F.spec==i and mint or "")..labels[i]);b:Show()
        else b:Hide() end
    end
end
refresh=function()
    f.dirty=false;f.data={};F.selected=nil
    local ok,summary,cached=pcall(F[f.tab],f.data)
    if ok and cached then f.data=cached end
    if not ok then
        f.failure=tostring(summary)
        f.data={};summary="Provider data incomplete. Refresh to retry."
    end
    f.message=F.notice or summary
    f.info:SetText((F.notice and gold or dim)..tostring(f.message))
    f.emptyHint=not EbonAPI and "EbonAPI unavailable. Local diagnostics and fight history still work." or
        ({portals="No open portals reported for this area.",farm="No mapped tome sources found.",wishlist="No active wishlist entries.",
        anvil="No affixes or legendary items found.",impact="Finish a fight with Echoes to see their contribution.",
        specs="Choose a spec above to preview its ranks."})[f.tab] or "No data received yet."
    actions();filter()
end
local function action(i)
    local tab=f.tab
    F.notice=nil
    if tab=="specs" then
        if not F.request then F.spec=i;F.preview=nil end
        F.query(1300,"PreviewSpecTalents",F.spec)
    elseif tab=="portals" then
        if i==1 then F.query(nil,"RequestPortals")
        elseif i==2 then F.localOnly=not F.localOnly;f.offset=0
        elseif i==3 then
            local r=f.filtered[1]
            if r and r.dist then track(r) else F.notice="Waiting for your position" end
        elseif i==4 then mapOpen()
        else clearGuide() end
    elseif tab=="farm" then
        if i==1 then F.family=nil;F.wantedOnly=false;f.offset=0 elseif i==2 then mapOpen() elseif i==3 then clearGuide() end
    elseif tab=="anvil" then
        if i<=3 then F.price(({511,514,516})[i])
        elseif i==4 then
            if options(true).guard==false then UI.astralSettings();return end
            F.allowSale=not F.allowSale;UI.affixChanged()
        else F.query(nil,"ListLearnedAffixes") end
    elseif tab=="survival" then F.query(nil,"RequestRunData")
    elseif tab=="impact" and i==2 then F.history={}
    elseif tab=="diagnostics" then
        if i==1 then if UI.perf then UI.endPerf() else UI.startPerf() end
        elseif i==2 then UI.stallReport() end
    end
    refresh()
end

local function build()
    f=CreateFrame("Frame","EchoLedgerAstral",UIParent)
    f:SetSize(816,612);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");drag(f)
    if UISpecialFrames then table.insert(UISpecialFrames,"EchoLedgerAstral") end
    UI.chromeFill(f,"panel")
    UI.chromeBand(f,48)
    UI.chromeBand(f,2,"accent"):SetDrawLayer("ARTWORK")
    rect(f,172,54,1,541,.17,.22,.33)
    text(f,18,18,150,"LEFT","GameFontNormal"):SetText(violet.."ASTRAL")
    f.title=text(f,190,17,150,"LEFT","GameFontNormal")
    f.settings=button(f,348,10,92,"Settings",function() UI.astralSettings() end)
    button(f,774,10,30,"X",function() f:Hide() end)
    f.query="";f.data={};f.offset=0
    local holder=CreateFrame("Frame",nil,f);holder:SetSize(302,29);holder:SetPoint("TOPLEFT",451,-10)
    UI.chromeFill(holder,"field")
    local box=CreateFrame("EditBox",nil,holder);f.box=box
    box:SetSize(280,24);box:SetPoint("LEFT",9,0);box:SetAutoFocus(false)
    box:SetFontObject(GameFontHighlightSmall);box:SetMaxLetters(64)
    local hint=text(holder,9,5,280);hint:SetText(dim.."Search this view")
    box:SetScript("OnEscapePressed",function(self) self:SetText("");self:ClearFocus() end)
    box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged",function(self)
        f.query=(self:GetText() or ""):lower();f.offset=0
        if f.query=="" then hint:Show() else hint:Hide() end
        filter()
    end)
    f.nav={};f.rows={};f.actions={}
    for i,tab in ipairs(tabs) do
        local key=tab[1]
        local b=button(f,12,54+(i-1)*44,148,tab[2],function() F.family=nil;open(key) end)
        b:SetHeight(34);f.nav[key]=b
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",12,0);b.label:SetWidth(132);b.label:SetJustifyH("LEFT")
    end
    text(f,18,457,142):SetText(dim.."ECHO LEDGER")
    text(f,18,480,142):SetText(violet.."/ledger astral")
    button(f,12,556,148,"Close",function() f:Hide() end)
    for i=1,5 do
        local n=i
        f.actions[i]=button(f,190+(i-1)*123,54,117,"",function() action(n) end)
    end
    f.info=text(f,190,92,610)
    f.empty=text(f,190,264,610,"CENTER")
    for i=1,8 do
        local b=button(f,190,120+(i-1)*54,608,"",selectRow)
        f.rows[i]=b;b:SetHeight(50)
        b.label:ClearAllPoints();b.label:SetPoint("TOPLEFT",48,-5);b.label:SetWidth(347);b.label:SetJustifyH("LEFT")
        b.index=text(b,2,15,42,"CENTER");b.detail=text(b,48,25,550)
        b.value=text(b,397,5,200,"RIGHT")
        b.art=b:CreateTexture(nil,"ARTWORK");b.art:SetSize(30,30);b.art:SetPoint("LEFT",8,0)
        b.bar=rect(b,2,48,604,2,.55,.49,.95)
        b:SetScript("OnEnter",function(self)
            UI.hover(self,true)
            local r=self.entry
            if not r or not GameTooltip or options().tips==false then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if r.link and GameTooltip.SetHyperlink then GameTooltip:SetHyperlink(r.link)
            elseif r.icon and GameTooltip.SetHyperlink then pcall(GameTooltip.SetHyperlink,GameTooltip,"spell:"..r.icon)
            else GameTooltip:SetText(r.title);GameTooltip:AddLine(r.detail,1,1,1,true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function(self) UI.leaveButton(self);if GameTooltip then GameTooltip:Hide() end end)
    end
    f.count=text(f,190,561,190)
    button(f,584,556,104,"Previous",function() f.offset=f.offset-8;drawRows() end)
    button(f,694,556,104,"Next",function() f.offset=f.offset+8;drawRows() end)
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d) f.offset=f.offset-d*2;drawRows() end)
    f:SetScript("OnHide",function() box:ClearFocus() end)
    local elapsed,poll=0,0
    f:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        poll=poll+dt
        if poll<.25 then return end
        poll=0
        if F.request and GetTime()>F.request.untilTime then F.request=nil;F.notice="Reply timed out. Retry when ready.";f.dirty=true end
        if f.dirty then elapsed=0;refresh()
        elseif elapsed>=(f.tab=="diagnostics" and options().diagnosticSeconds or options().portalSeconds or 2) then
            elapsed=0
            if f.tab=="diagnostics" or (f.tab=="portals" and F.moved()) then refresh() end
        end
    end)
    f:RegisterEvent("BAG_UPDATE");f:RegisterEvent("PLAYER_ENTERING_WORLD");f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent",function(self,event,name)
        if event=="ADDON_LOADED" then if name=="EbonAPI" then F.connect();self.dirty=true end
        elseif event=="BAG_UPDATE" then
            if self.tab=="anvil" then self.dirty=true;F.notice=nil end
        else
            if F.point and F.point.file then updateGuide() else clearGuide() end
            self.dirty=true
        end
    end)
end
function F.changed(tab)
    if tab=="portals" then F.checkPortal=true end
    if f and f.tab==tab then f.dirty=true end
end
open=function(tab,bag,slot)
    local cfg=options()
    if not tab then tab=(tabs[cfg.start] or tabs[1])[1];F.family=nil end
    if tab=="portals" then bindPortals();F.localOnly=cfg.localOnly end
    if tab=="farm" then F.wantedOnly=cfg.wantedOnly end
    if not f then build() end
    F.connect()
    F.bag,F.slot=bag,slot;F.notice=nil
    if F.request and GetTime()>F.request.untilTime then F.request=nil end
    f.tab=tab;f.offset=0;f.query="";f.data={};f.box:SetText("");f.box:ClearFocus()
    for _,v in ipairs(tabs) do
        local active=tab==v[1]
        UI.chrome(f.nav[v[1]].bg,active and "selected" or "control")
        if active then f.title:SetText(mint..v[2]) end
    end
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if w and h and w>0 and h>0 then f:SetScale(math.min((cfg.scale or 100)/100,w/836,h/632)) end
    f:Show();if f.Raise then f:Raise() end
    if tab=="portals" and cfg.autoRequest~=false and not F.read("Portals","Open") and (not F.last or GetTime()-F.last>10) then
        F.last=GetTime();F.query(nil,"RequestPortals")
    end
    refresh()
end
function UI.astralSettings(label)
    if f then f:Hide() end
    UI.openPage("Astral")
    if label and shared.edit and shared.edit.list then shared.edit.list:findLabel(label) end
end
function UI.astralApplied(commit)
    bindPortals()
    if f then f:Hide() end
    if guide then guide:SetScale((options().guideScale or 100)/100) end
    if commit then UI.affixChanged() end
end
function UI.astralCommand(cmd)
    if cmd=="astral" then open();return true end
    for _,tab in ipairs(tabs) do if tab[1]==cmd then F.family=nil;open(cmd);return true end end
end
UI.openAstral=open
end)
