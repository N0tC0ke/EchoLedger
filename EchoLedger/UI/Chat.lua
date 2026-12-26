EchoLedgerModule("Chat", function(UI,shared)
local gold=shared.gold
local caption=shared.caption
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local panelFont=shared.panelFont

UI.itemStyles={"Classic","Outline","Corners","Side rail","Tinted","Minimal"}
UI.itemViews={"Icons","List","Details"}
-- Decorations live on the existing pooled visual, never on a new click target.
function UI.itemEdge(host,style,w,h,r,g,b)
    local edges=host.itemEdges
    if style==1 or style==6 or w<8 then
        if edges then for _,part in ipairs(edges) do part:Hide() end end
        return
    end
    if not edges then edges={};host.itemEdges=edges end
    local n=0
    local function part(x,y,width,height,opacity)
        n=n+1
        local t=edges[n]
        if not t then
            t=host:CreateTexture(nil,"ARTWORK");edges[n]=t
        end
        t:ClearAllPoints();t:SetPoint("TOPLEFT",host,"TOPLEFT",x,-y)
        t:SetSize(width,height);t:SetTexture(r,g,b,opacity);t:Show()
    end
    if style==2 then
        part(0,0,w,1,.95);part(0,h-1,w,1,.95)
        part(0,1,1,h-2,.95);part(w-1,1,1,h-2,.95)
    elseif style==3 then
        local d=math.min(8,math.floor(math.min(w,h)/3))
        for i=0,1 do
            local x=i*(w-d)
            part(x,0,d,2,1);part(x,h-2,d,2,1)
            part(i*(w-2),2,2,d-2,1);part(i*(w-2),h-d,2,d-2,1)
        end
    elseif style==4 then part(0,0,3,h,1)
    elseif style==5 then part(0,0,w,h,.14);part(0,h-2,w,2,.95) end
    for i=n+1,#edges do edges[i]:Hide() end
end
local colors={{.026,.041,.067},{.014,.105,.125},{.12,.071,.036},{.085,.044,.14},
    {.012,.022,.018},{.012,.012,.015},{.025,.064,.125},{.115,.023,.052},{.072,.075,.082}}
local history,watched,dimmed={}, {}, {}
shared.view,shared.offset,shared.dirty,shared.expiry=nil,0,true,0
shared.friends,shared.guild={},{}
local function short(name) return name and (name:match("^[^-]+") or name):lower() end
function UI.social()
    shared.friends={};shared.guild={}
    if GetNumFriends and GetFriendInfo then
        for i=1,GetNumFriends() do
            local name=GetFriendInfo(i)
            if name then shared.friends[short(name)]=true end
        end
    end
    if GetNumGuildMembers and GetGuildRosterInfo then
        for i=1,(GetNumGuildMembers(true) or 0) do
            local name=GetGuildRosterInfo(i)
            if name then shared.guild[short(name)]=true end
        end
    end
    shared.dirty=true
end
local function authorColor(name,c)
    local key=short(name)
    local n=17
    for i=1,#key do n=(n*131+key:byte(i))%65521 end
    local tone=shared.friends[key] and c.friendColor or shared.guild[key] and c.guildColor
    if tone then
        local p=palette[tone]
        local function tint(v,div)
            local d=c.unique and ((math.floor(n/div)%23)-11)*2 or 0
            return clamp(math.floor(v*255)+d,48,255)
        end
        return ("|cff%02x%02x%02x"):format(tint(p[3],1),tint(p[4],23),tint(p[5],529))
    end
    if not c.unique then return "|cffededef" end
    local function channel(phase) return math.floor(195+59*math.sin(n*2.39996323+phase)) end
    return ("|cff%02x%02x%02x"):format(channel(0),channel(2.094),channel(4.189))
end
local function clean(t) return (t:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")) end
local tierPattern="[Tt][Oo][Rr][Mm][Ee][Nn][Tt]%s+([IVXLCDMivxlcdm%d]+)%f[^%w]"
local function abbreviate(s)
    return (s:gsub(tierPattern,function(tier) return "T"..tier:upper() end))
end
local function parts(msg,c)
    local items={}
    local function add(s)
        if s and s:find("%S") then items[#items+1]=s end
    end
    local a,b,name=msg:find("|Hplayer:([^:|]+)[^|]*|h.-|h")
    if not a then
        -- Some channel formatters emit a colored [Name]: without a player link.
        local lead,rest=msg:match("^([^:]-)(:.*)$")
        if lead then
            local prefix,n=clean(lead):match("^(.-)%[([%a\128-\255][%a\128-\255%-]*)%]%s*$")
            if n and not prefix:gsub("%[[^%]]+%]",""):find("%S") then
                msg=prefix.."|Hplayer:"..n.."|h["..n.."]|h"..rest
                a,b,name=msg:find("|Hplayer:([^:|]+)[^|]*|h.-|h")
            end
        end
    end
    local before=a and msg:sub(1,a-1) or msg
    local x,y=before:lower():find("|hchannel:[^|]*|h%[[^%]]-world[^%]]*%]|h")
    if not x then x,y=before:lower():find("|hchannel:[^|]*|h%[w%d+%]|h") end
    if not x then x,y=before:lower():find("%[%s*%d*%.?%s*world%s*%]") end
    if not x then x,y=before:lower():find("^%s*w%d+%f[%W]") end
    if not x then
        local left,right=before:lower():find("%[w%d+%]")
        if left and not before:sub(1,left-1):find(":",1,true) then x,y=left,right end
    end
    if x then
        local prefix=clean(before:sub(1,x-1))
        add(c.shortTags and abbreviate(prefix) or prefix,false)
        local world=clean(before:sub(x,y))
        local channel=world:match("%[%s*(%d+)") or world:match("%[[Ww](%d+)%]") or world:match(":(%d+)[^|]*|h") or world:match("^%s*[Ww](%d+)")
        if not channel and GetChannelName then
            local ok,id=pcall(GetChannelName,"World")
            if ok and tonumber(id) and tonumber(id)>0 then channel=tostring(id) end
        end
        if c.shortTags then world=world:gsub("%[[^%]]+%]","[W"..(channel or "").."]",1) end
        if channel then
            world=world:gsub("|H[^|]+|h(.-)|h","%1")
            world="|Hchannel:CHANNEL:"..channel.."|h"..world.."|h"
        end
        add(palette[c.worldColor][2]..world.."|r",true)
        before=before:sub(y+1)
    end
    if c.shortTags and a then before=abbreviate(clean(before)) end
    if not a and x then
        local prefix,rest=before:match("^([^:]-)(:.*)$")
        if prefix and c.shortTags then
            local tag,tail=clean(prefix):match("^%s*(%[[Tt][Oo][Rr][Mm][Ee][Nn][Tt]%s+[%dIVXLCDMivxlcdm]+%])%s*(%[.-%])%s*$")
            if tag then add(abbreviate(tag));before=tail..rest end
        end
        local l,r,n=before:find("^%s*%[([^%]]+)%]")
        if l then
            if n:match("^[%a\128-\255][%a\128-\255%-]*$") and before:sub(r+1):match("^%s*:") then
                add(authorColor(n,c).."|Hplayer:"..n.."|h["..n.."]|h|r",true)
            else add(authorColor(n,c).."["..n.."]|r",true) end
            before=before:sub(r+1)
        end
    end
    if a then
        add(clean(before),false)
        local player=clean(msg:sub(a,b))
        if c.shortTags then
            player=player:gsub("(|h)(.-)(|h)$",function(start,label,stop) return start..abbreviate(label)..stop end)
        end
        add(authorColor(name,c)..player.."|r",true)
        before=msg:sub(b+1):gsub("^|r","")
        if c.shortTags then
            local p=before:match("^%s*:?%s*|c%x%x%x%x%x%x%x%x%["..tierPattern.."%]")
                or before:match("^%s*%["..tierPattern.."%]")
            if p then before=before:gsub(tierPattern,"T"..p:upper(),1) end
        end
    end
    return items,before
end
-- Initialized later in shared: matchesTab
local function inTab(rec)
    return (shared.view.cfg.all or not rec.id or rec.id==1) and shared.matchesTab(rec.msg)
end
local function remember(id,msg,r,g,b)
    if type(msg)~="string" or not shared.db or not shared.db.hud then return end
    local c=shared.db.hud.chat
    if not c.enabled or (id~=1 and not c.all) then return end
    -- Inline prestige textures can remain visible after their message fades.
    if msg:find("|T",1,true) then
        msg=msg:gsub("|T([^|]-)|t ?",function(texture)
            if texture:lower():find("projectebonhold\\assets\\ranks\\",1,true) then return "" end
        end)
    end
    local now=GetTime()
    local last=history[#history]
    if last and last.id~=id and last.msg==msg and now-last.time<.1 then return end
    history[#history+1]={msg=msg,r=r or 1,g=g or 1,b=b or 1,time=now,id=id}
    local evicted=#history>300 and table.remove(history,1)
    if not shared.view or not shared.view.cfg then shared.dirty=true;return end
    if inTab(history[#history]) then
        if shared.offset>0 then shared.offset=math.min(shared.offset+1,#history-1) end
        shared.dirty=true
    elseif evicted and inTab(evicted) then shared.dirty=true end
end
local function listen(f,id)
    if not f or watched[f] or not f.AddMessage then return end
    hooksecurefunc(f,"AddMessage",function(_,msg,r,g,b) remember(id,msg,r,g,b) end)
    watched[f]=true
    if id==1 and f.GetNumMessages and f.GetMessageInfo then
        local count=f:GetNumMessages()
        for i=math.max(1,count-99),count do remember(id,f:GetMessageInfo(i)) end
    end
end
-- Initialized later in shared: input
local function releaseInput()
    if not shared.input then return end
    local s=shared.input;shared.input=nil
    local e=s.box
    if s.initialized and e.SetAttribute and s.sticky then e:SetAttribute("stickyType",s.sticky) end
    e:ClearAllPoints()
    if s.parent and e:GetParent()~=s.parent then e:SetParent(s.parent) end
    for _,p in ipairs(s.points) do e:SetPoint(unpack(p)) end
    e:SetFrameStrata(s.strata);e:SetFrameLevel(s.level)
    e:SetAlpha(s.alpha);e:SetFont(unpack(s.font));e:SetTextColor(unpack(s.color))
    for tex,alpha in pairs(s.textures) do tex:SetAlpha(alpha) end
end
local function positionInput(e)
    e:ClearAllPoints()
    -- The patched client parents the edit box to its scrolling chat frame.
    -- Anchors alone cannot escape that frame's inherited alpha or visibility.
    if e:GetParent()~=UIParent then e:SetParent(UIParent) end
    e:SetPoint("TOPLEFT",shared.view.entry,"TOPLEFT",0,0)
    e:SetPoint("BOTTOMRIGHT",shared.view.entry,"BOTTOMRIGHT",-shared.view.routeWidth-6,0)
    e:SetFrameStrata("DIALOG");e:SetFrameLevel(shared.view:GetFrameLevel()+12)
    e:SetAlpha(1);e:SetTextColor(1,1,1,1)
    panelFont(e,shared.view.cfg,math.max(13,shared.view.cfg.size),false)
end
local function attachInput()
    -- Keep WoW's edit handlers, cursor, IME, history, channel parsing and secure send path.
    local e=ChatFrame1.editBox or ChatFrame1EditBox or ChatFrameEditBox
    local active=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if active and active.chatFrame and active.chatFrame.isDocked and not active.chatFrame.isTemporary then e=active end
    if not e then error("No chat edit box available") end
    if shared.input and shared.input.box~=e then releaseInput() end
    if not shared.input then
        local s={box=e,parent=e:GetParent(),points={},textures={},level=e:GetFrameLevel(),strata=e:GetFrameStrata(),
            sticky=e.GetAttribute and e:GetAttribute("stickyType"),
            alpha=e:GetAlpha(),font={e:GetFont()},color={e:GetTextColor()}}
        for i=1,e:GetNumPoints() do s.points[i]={e:GetPoint(i)} end
        if e.GetRegions then
            for _,r in ipairs({e:GetRegions()}) do
                if r:GetObjectType()=="Texture" then s.textures[r]=r:GetAlpha() end
            end
        end
        shared.input=s
        for tex in pairs(s.textures) do tex:SetAlpha(0) end
    end
    positionInput(e)
end
local routes={SAY="Local",PARTY="Party",PARTY_LEADER="Party",RAID="Raid",RAID_LEADER="Raid",
    GUILD="Guild",OFFICER="Officer",YELL="Yell",BATTLEGROUND="BG",RAID_WARNING="Raid warn",
    INSTANCE_CHAT="Instance",EMOTE="Emote"}
local function chatAttr(box,key)
    if box.GetAttribute then return box:GetAttribute(key) end
    return box[key]
end
local function destination(box,active)
    local kind=active and chatAttr(box,"chatType") or "SAY"
    local target=kind=="CHANNEL" and chatAttr(box,"channelTarget") or
        kind=="WHISPER" and chatAttr(box,"tellTarget") or nil
    if shared.view.routeKind==kind and shared.view.routeTarget==target then return end
    shared.view.routeKind=kind;shared.view.routeTarget=target
    local name=routes[kind] or kind
    local color=shared.mint
    if kind=="CHANNEL" then
        local id=tonumber(target)
        local title
        if target and GetChannelName then
            local ok,n,s=pcall(GetChannelName,id or target)
            if ok and tonumber(n) and tonumber(n)>0 then id=tonumber(n);title=s end
        end
        if not title and not tonumber(target) then title=target end
        if not title and id and id==shared.view.worldID then title="World" end
        if title and title:lower()=="world" then title="World" end
        name=id and (title and id..". "..title or "Channel "..id) or title or "Channel"
        color=palette[shared.view.cfg.worldColor][2]
    elseif kind=="WHISPER" then
        name=target and "To "..target or "Whisper";color=palette[4][2]
    elseif kind~="SAY" then color=gold end
    caption(shared.view.route,color..name.."|r","Sending to "..name,"Click to choose where to send your message.")
end
local function inputState()
    local current=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if not shared.input or (current and current~=shared.input.box and current.chatFrame and current.chatFrame.isDocked and not current.chatFrame.isTemporary)
        or (not current and ChatFrame1.editBox and shared.input.box~=ChatFrame1.editBox) then attachInput() end
    local box=shared.input.box
    local active=box:IsShown() and (current==box or (not current and box.HasFocus and box:HasFocus()) or (not ChatEdit_GetActiveWindow and not box.HasFocus))
    if box:GetParent()~=UIParent then positionInput(box) end
    if active then
        local _,relative=box:GetPoint(1)
        if relative~=shared.view.entry or not shared.view.typing then positionInput(box) end
        if box:GetAlpha()<1 then box:SetAlpha(1) end
        if box.GetEffectiveAlpha and box:GetEffectiveAlpha()<.1 then error("Chat input visibility blocked") end
        local r,g,b,a=box:GetTextColor()
        if (a and a<.99) or math.min(r,g,b)<.85 then box:SetTextColor(1,1,1,1) end
    end
    if not active and (shared.view.typing or not shared.input.initialized) and box.SetAttribute and not UI.saved then
        -- Only reset an idle composer. Native replies and slash commands keep their destination.
        box:SetAttribute("stickyType","SAY")
        box:SetAttribute("chatType","SAY")
        shared.input.initialized=true
    end
    destination(box,active)
    if shared.view.typing~=active then
        shared.dirty=true
        shared.view.entry:SetFrameStrata("DIALOG")
        shared.view.entry:SetFrameLevel(shared.view:GetFrameLevel()+(active and 1 or 14))
    end
    local field=UI.chromeColor("field")
    if shared.view.typing==active and shared.view.entryAccent==shared.view.cfg.accent and shared.view.entryField==field then return end
    shared.view.entryField=field
    shared.view.entryAccent=shared.view.cfg.accent
    shared.view.typing=active
    show(shared.view.prompt,not active)
    local bg=shared.view.cfg.theme==1 and UI.chromeColor("panel") or colors[shared.view.cfg.theme]
    if shared.view.cfg.rowStyle==1 then shared.view.entry.bg:SetTexture(field[1],field[2],field[3],active and .98 or .78)
    else shared.view.entry.bg:SetTexture(bg[1]+.015,bg[2]+.025,bg[3]+.035,active and .98 or .83) end
    local accent=palette[shared.view.cfg.accent]
    shared.view.entry.rule:SetTexture(accent[3],accent[4],accent[5],active and 1 or .4)
end
local function reveal()
    for f,state in pairs(dimmed) do
        f:SetAlpha(state.alpha)
        if state.mouse~=nil then f:EnableMouse(state.mouse) end
        if state.restoreShown then f:Show() end
        dimmed[f]=nil
    end
end
local function dim(f)
    if not f or not f.GetAlpha then return end
    if not dimmed[f] then
        local s={alpha=f:GetAlpha()}
        if f.IsMouseEnabled then s.mouse=f:IsMouseEnabled() and true or false;f:EnableMouse(false) end
        dimmed[f]=s
    end
    if f:GetAlpha()~=0 then f:SetAlpha(0) end
    -- The old client can draw inline icons even at zero frame alpha.
    -- Only hide the message frame after the edit box is independent.
    if f==ChatFrame1 and f:IsShown() then
        dimmed[f].restoreShown=true;f:Hide()
    end
end
-- Initialized later in shared: hover
local function endItem(owner)
    if not shared.hover or (owner and shared.hover.owner~=owner) then return end
    shared.hover=nil
    if GameTooltip.IsOwned and GameTooltip:IsOwned(owner or UIParent) then GameTooltip:Hide() end
end
local function scrollChat(_,d)
    if shared.hover then endItem(shared.hover.owner) end
    shared.offset=clamp(shared.offset+d*2,0,300)
    shared.view.browseUntil=GetTime()+30;shared.dirty=true
end
local function refreshItem()
    local h=shared.hover
    if not h then return end
    local id=h.id:match("^item:(%d+)")
    local info=GetItemInfo and {GetItemInfo(h.id)} or {}
    if not info[1] and id and GetItemInfo then info={GetItemInfo(tonumber(id))} end
    local tip=GameTooltip
    tip:SetOwner(h.owner,"ANCHOR_CURSOR")
    if tip.ClearLines then tip:ClearLines() end
    local function loadLink(value)
        if not value or not pcall(tip.SetHyperlink,tip,value) then return false end
        return not tip.NumLines or tip:NumLines()>0
    end
    local ok=loadLink(h.raw) or loadLink(h.id)
    if not ok and id then ok=loadLink("item:"..id) end
    if not ok and tip.SetText then
        tip:SetText(info[1] or h.name or "Item")
        tip:AddLine("Waiting for item details",.7,.85,1)
    end
    tip:Show()
    if h.owner.icon and info[10] then h.owner.icon:SetTexture(info[10]) end
    h.due=GetTime()+.25
    h.ready=ok and (info[1] or not GetItemInfo)
end
local function hoverItem(owner,id,raw,name)
    if not UI.tips("chat") then return end
    if not id or not id:match("^item:") then return end
    shared.hover={owner=owner,id=id,raw=raw,name=name,untilTime=GetTime()+5}
    refreshItem()
end
local function beginMessage(channel,kind,recipient,draft)
    if UI.saved or UI.unlocked then return end
    if not shared.input then attachInput() end
    if not shared.input then return end
    local e=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    local opening=not e or not e:IsShown()
    if opening then
        if ChatFrame_OpenChat then ChatFrame_OpenChat("",ChatFrame1) end
        e=ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() or shared.input.box
    end
    -- Focus handlers can restore the sticky Say route. Select the destination last.
    if opening and ChatEdit_ActivateChat and (not ChatEdit_GetActiveWindow or ChatEdit_GetActiveWindow()~=e) then
        ChatEdit_ActivateChat(e)
    end
    e:Show();e:SetFocus()
    if (channel or kind or opening) and e.SetAttribute then
        if channel then e:SetAttribute("channelTarget",tonumber(channel)) end
        if recipient then e:SetAttribute("tellTarget",recipient) end
        e:SetAttribute("chatType",channel and "CHANNEL" or kind or "SAY")
        if ChatEdit_UpdateHeader then ChatEdit_UpdateHeader(e) end
    end
    if draft and draft~="" and e:GetText()=="" then e:SetText(draft) end
    inputState()
end
-- Stage reports share the ordinary chat edit box. Never submit the edit
-- or replace an unrelated draft, including a partially typed slash command.

shared.chatColors=colors
shared.history=history
shared.short=short
shared.clean=clean
shared.parts=parts
shared.inTab=inTab
shared.listen=listen
shared.releaseInput=releaseInput
shared.attachInput=attachInput
shared.inputState=inputState
shared.reveal=reveal
shared.dim=dim
shared.endItem=endItem
shared.scrollChat=scrollChat
shared.refreshItem=refreshItem
shared.hoverItem=hoverItem
shared.beginMessage=beginMessage
end)
