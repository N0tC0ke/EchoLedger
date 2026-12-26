EchoLedgerModule("ChatView", function(UI,shared)
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local text=shared.text
local caption=shared.caption
local button=shared.button
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local base=shared.base
local decorate=shared.decorate
local panelFont=shared.panelFont
local report=shared.report
local colors=shared.chatColors
local history=shared.history
local short=shared.short
local clean=shared.clean
local parts=shared.parts
local inTab=shared.inTab
local listen=shared.listen
local releaseInput=shared.releaseInput
local attachInput=shared.attachInput
local inputState=shared.inputState
local reveal=shared.reveal
local dim=shared.dim
local endItem=shared.endItem
local scrollChat=shared.scrollChat
local refreshItem=shared.refreshItem
local hoverItem=shared.hoverItem
local beginMessage=shared.beginMessage

local function routeMenu()
    if UI.saved or UI.unlocked or not shared.input then return end
    if not EasyMenu then say("The game channel menu is unavailable.");return end
    if not shared.view.dropdown then
        shared.view.dropdown=CreateFrame("Frame","EchoLedgerChatChannels",UIParent,"UIDropDownMenuTemplate")
    end
    local draft=shared.view.menuDraft or (shared.view.typing and shared.input.box:GetText())
    shared.view.menuDraft=nil
    local items={{text="Send to",isTitle=true,notCheckable=true}}
    local function option(title,kind,id,recipient)
        local checked=shared.view.routeKind==kind and (not id or tonumber(shared.view.routeTarget)==id)
            and (not recipient or shared.view.routeTarget==recipient)
        items[#items+1]={text=title,checked=checked,func=function()
            if CloseDropDownMenus then CloseDropDownMenus() end
            beginMessage(id,kind,recipient,draft)
        end}
    end
    option("Local (Say)","SAY");option("Yell","YELL");option("Emote","EMOTE")
    local raid=GetNumRaidMembers and GetNumRaidMembers()>0
    if raid or GetNumPartyMembers and GetNumPartyMembers()>0 then option("Party","PARTY") end
    if raid then
        option("Raid","RAID")
        if IsRaidLeader and IsRaidLeader() or IsRaidOfficer and IsRaidOfficer() then
            option("Raid warning","RAID_WARNING")
        end
    end
    if IsInGuild and IsInGuild() then
        option("Guild","GUILD")
        if IsGuildLeader and IsGuildLeader() or CanEditOfficerNote and CanEditOfficerNote() then
            option("Officer","OFFICER")
        end
    end
    if IsInInstance and select(2,IsInInstance())=="pvp" then option("Battleground","BATTLEGROUND") end
    local seen={}
    local function whisper(name)
        if name and name~="" and not seen[name] and name~=UnitName("player") then
            seen[name]=true;option("Whisper "..name,"WHISPER",nil,name)
        end
    end
    if UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") then whisper(UnitName("target")) end
    if shared.view.routeKind=="WHISPER" then whisper(shared.view.routeTarget) end
    if ChatEdit_GetLastTellTarget then whisper(ChatEdit_GetLastTellTarget()) end
    local channels={}
    if GetChannelList then
        local list={GetChannelList()}
        local i=1
        while i<=#list do
            local id,name=tonumber(list[i]),list[i+1]
            if id and id>0 and type(name)=="string" and name~="" then channels[id]=name end
            i=i+2
            if type(list[i])=="boolean" or list[i]==nil or type(list[i+1])=="number" then i=i+1 end
        end
    end
    if GetChannelName then
        for slot=1,(MAX_WOW_CHAT_CHANNELS or 10) do
            local id,name=GetChannelName(slot)
            if tonumber(id) and tonumber(id)>0 and name and name~="" then channels[tonumber(id)]=name end
        end
    end
    local ids={}
    for id in pairs(channels) do ids[#ids+1]=id end
    table.sort(ids)
    if #ids>0 then items[#items+1]={text="Joined channels",isTitle=true,notCheckable=true} end
    for _,id in ipairs(ids) do option(id..". "..channels[id],"CHANNEL",id) end
    if CloseDropDownMenus then CloseDropDownMenus() end
    EasyMenu(items,shared.view.dropdown,"cursor",0,0,"MENU")
end
local function segment(parent)
    local t=CreateFrame("ScrollingMessageFrame",nil,parent)
    t:SetFading(false);t:SetMaxLines(60);t:SetJustifyH("LEFT")
    if t.SetJustifyV then t:SetJustifyV("TOP") end
    if t.SetHyperlinksEnabled then t:SetHyperlinksEnabled(true) end
    -- 3.3.5 registers link scripts even on clients without the enable setter.
    t:SetScript("OnHyperlinkClick",function(self,link,label,button)
        local channel=link and link:lower():match("^channel:channel:(%d+)")
        if channel and button~="RightButton" and not (IsModifiedClick and IsModifiedClick("CHATLINK")) then
            local tag=(label or ""):lower()
            if tag:find("world",1,true) or tag:find("[w"..channel.."]",1,true) then
                shared.view.worldID=tonumber(channel)
            end
            beginMessage(channel);return
        end
        if link and link:match("^player:") and not (IsModifiedClick and IsModifiedClick("CHATLINK")) then
            local name,lineID=link:match("^player:([^:|]+):?(%d*)")
            if name then UI.playerMenu(name,lineID~="" and lineID or nil);return end
        end
        if link and link:match("^item:") and IsModifiedClick and IsModifiedClick("CHATLINK")
            and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then
            local item=label and label:match("(|c%x%x%x%x%x%x%x%x|Hitem:.-|h.-|h|r)") or
                label and label:match("(|Hitem:.-|h.-|h)")
            if not item and GetItemInfo then item=select(2,GetItemInfo(link)) end
            if item and ChatEdit_InsertLink(item) then return end
        end
        if ChatFrame_OnHyperlinkShow then ChatFrame_OnHyperlinkShow(ChatFrame1,link,label,button)
        elseif SetItemRef then SetItemRef(link,label,button,ChatFrame1) end
    end)
    pcall(t.SetScript,t,"OnHyperlinkEnter",hoverItem)
    local function leave(self) endItem(self) end
    pcall(t.SetScript,t,"OnHyperlinkLeave",leave)
    t:SetScript("OnHide",leave)
    t:EnableMouseWheel(true);t:SetScript("OnMouseWheel",scrollChat)
    return t
end
local function itemLinks(rec)
    if rec.links then return rec.links end
    local links={}
    for id,label in rec.msg:gmatch("|H(item:[^|]+)|h(.-)|h") do
        links[#links+1]={id=id,name=clean(label),raw="|H"..id.."|h"..label.."|h"}
    end
    rec.links=links
    return links
end
local function itemChip(f)
    local b=button(f,0,0,100,function(self)
        local link=self.link
        if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink and ChatEdit_InsertLink(link.raw) then return end
        if SetItemRef then SetItemRef(link.id,link.raw,"LeftButton",ChatFrame1)
        elseif ChatFrame_OnHyperlinkShow then ChatFrame_OnHyperlinkShow(ChatFrame1,link.id,link.raw,"LeftButton") end
    end)
    b.chipBG=fill(b,.055,.11,.17,.98)
    b.icon=rect(b,2,2,18,18,1,1,1);b.icon:SetDrawLayer("ARTWORK")
    b.label:ClearAllPoints();b.label:SetPoint("LEFT",24,0);b.label:SetJustifyH("LEFT")
    if b.label.SetWordWrap then b.label:SetWordWrap(false) end
    b:SetScript("OnEnter",function(self)
        hoverItem(self,self.link.id,self.link.raw,self.link.name)
    end)
    b:SetScript("OnLeave",endItem);b:SetScript("OnHide",endItem)
    b:SetFrameLevel(f:GetFrameLevel()+6)
    b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",scrollChat)
    return b
end
local function displayMessage(rec,c)
    local prefix,body=parts(rec.msg,c)
    local lead=""
    for _,v in ipairs(prefix) do
        if lead~="" and not lead:match("%s$") then lead=lead.." " end
        lead=lead..v
    end
    return lead..body
end
local function placeLink(f,line,b,c,full,start,label,width,height)
    local probe=f.senderMeasure or f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    f.senderMeasure=probe;probe:Hide();panelFont(probe,c,c.size,false)
    local prefix=clean(full:sub(1,start-1)):gsub("|H[^|]*|h(.-)|h","%1")
    probe:SetText(".");local dot=probe:GetStringWidth()
    probe:SetText(prefix..".");local left=math.max(0,probe:GetStringWidth()-dot)
    probe:SetText(clean(label));local span=probe:GetStringWidth()
    b:ClearAllPoints();b:SetPoint("TOPLEFT",line,"TOPLEFT",left,0)
    b:SetSize(math.max(1,math.min(span,width-left)),math.min(height,c.size+3))
    b:EnableMouse(true);show(b,left<width and span>0)
end
local function channelHit(f,line,c,full,width,height)
    local b=line.channel
    if b then b:Hide() end
    local start,_,number,label=full:find("|Hchannel:[Cc][Hh][Aa][Nn][Nn][Ee][Ll]:(%d+)[^|]*|h(.-)|h")
    local sender=full:find("|Hplayer:",1,true)
    if not start or (sender and start>sender) or not tonumber(number) or tonumber(number)<1 then return end
    if not b then
        b=CreateFrame("Button",nil,line);line.channel=b
        b:SetFrameLevel(math.max(line:GetFrameLevel(),f:GetFrameLevel())+12);b:RegisterForClicks("LeftButtonDown")
        UI.highlight(b);b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",scrollChat)
        b:SetScript("OnEnter",function(self) UI.hover(self,true) end)
        b:SetScript("OnLeave",function(self) UI.hover(self,false) end)
        b:SetScript("OnClick",function(self)
            local draft=shared.input and shared.view.typing and shared.input.box:GetText() or nil
            if self.world then shared.view.worldID=self.id end
            beginMessage(self.id,nil,nil,draft)
        end)
    end
    b.id=tonumber(number)
    b.world=label:lower():find("world",1,true) or label:lower():find("w"..number,1,true)
    placeLink(f,line,b,c,full,start,label,width,height)
end
local function drawRow(f,index,rec,bottom,c)
    local row=f.rows[index]
    if not row then row={};f.rows[index]=row end
    local full=displayMessage(rec,c)
    local width=c.width-20
    local m=f.measure
    m:SetWidth(width-2);m:SetText(full)
    local height=math.max(c.size+2,math.ceil(m:GetStringHeight())+2)
    local links=itemLinks(rec)
    local top=c.tabs and 29 or 6
    local strip=#links>0 and c.height-39-top>=c.size+26 and 24 or 0
    if bottom+height+strip>c.height-top and index>1 then return end
    if strip>0 then
        local pitch=math.min(235,math.floor(width/#links))
        for i,link in ipairs(links) do
            local chip=row[i+1] or itemChip(f);row[i+1]=chip
            chip.link=link;chip:ClearAllPoints();chip:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10+(i-1)*pitch,bottom)
            chip:SetWidth(pitch-3);chip.label:SetWidth(math.max(1,pitch-29))
            local info=GetItemInfo and {GetItemInfo(link.id)} or {}
            local raw,icon=info[2],info[10]
            local itemID=tonumber(link.id:match("^item:(%d+)"))
            chip.icon:SetTexture(icon or (itemID and GetItemIcon and GetItemIcon(itemID)) or "Interface\\Icons\\INV_Misc_Bag_08")
            chip.label:SetText((raw and raw:match("^|c%x%x%x%x%x%x%x%x") or shared.mint)..link.name.."|r")
            local a=palette[c.accent]
            local r,g,b=a[3],a[4],a[5]
            if info[3] and GetItemQualityColor then r,g,b=GetItemQualityColor(info[3]) end
            UI.itemEdge(chip,c.itemStyle,pitch-3,22,r,g,b)
            chip.chipBG:SetAlpha(c.itemStyle==6 and .18 or 1)
            chip:EnableMouse(true);chip:Show()
        end
        bottom=bottom+strip
    end
    height=math.min(height,c.height-39-top-strip)
    local line=row[1]
    if not line then
        line=segment(f);row[1]=line
        if line.SetInsertMode then line:SetInsertMode("TOP") end
    end
    line:Clear();line:ClearAllPoints()
    line:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",10,bottom)
    line:SetSize(width,height)
    panelFont(line,c,c.size,false)
    if line.SetShadowOffset then line:SetShadowOffset(c.shadow and 1 or 0,c.shadow and -1 or 0) end
    if line.SetShadowColor then line:SetShadowColor(0,0,0,c.shadow and .8 or 0) end
    local style=c.rowStyle
    if style>1 then
        line.band=line.band or rect(line,0,0,1,1,1,1,1)
        local band=line.band
        local a=palette[c.accent]
        band:ClearAllPoints();band:SetPoint("BOTTOMLEFT",line,"BOTTOMLEFT",-7,0)
        if style==2 then
            band:SetSize(width+14,height)
            band:SetTexture(.4,.55,.72,index%2==1 and .13 or .025)
        elseif style==3 then
            band:SetSize(3,math.max(1,height-1))
            band:SetTexture(rec.r or a[3],rec.g or a[4],rec.b or a[5],.95)
        elseif style==4 then
            band:SetSize(width+14,1);band:SetTexture(a[3],a[4],a[5],.32)
        else
            band:SetSize(width+14,math.max(1,height-1))
            band:SetTexture(rec.r or a[3],rec.g or a[4],rec.b or a[5],.115)
        end
        band:Show()
    elseif line.band then line.band:Hide() end
    line:AddMessage(full,rec.r,rec.g,rec.b)
    -- Some clients paint player hyperlinks but never dispatch OnHyperlinkClick.
    if line.sender then line.sender:Hide() end
    local start,_,link,name,label=full:find("|H(player:([^:|]+)[^|]*)|h(.-)|h")
    if start then
        local b=line.sender
        if not b then
            b=CreateFrame("Button",nil,line);line.sender=b
            b:SetFrameLevel(f:GetFrameLevel()+7);b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            UI.highlight(b)
            b:SetScript("OnEnter",function(self) UI.hover(self,true) end)
            b:SetScript("OnLeave",function(self) UI.hover(self,false) end)
            b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",scrollChat)
            b:SetScript("OnClick",function(self,mouse)
                if self.down and self.down~=self.link then self.down=nil;return end
                self.down=nil
                if IsModifiedClick and IsModifiedClick("CHATLINK") then
                    if ChatFrame_OnHyperlinkShow then ChatFrame_OnHyperlinkShow(ChatFrame1,self.link,self.label,mouse)
                    elseif SetItemRef then SetItemRef(self.link,self.label,mouse,ChatFrame1) end
                else UI.playerMenu(self.author,self.link:match("^player:[^:]+:(%d+)")) end
            end)
            b:SetScript("OnMouseDown",function(self) self.down=self.link end)
        end
        b.link=link;b.author=name;b.label=label
        placeLink(f,line,b,c,full,start,label,width,height)
    end
    channelHit(f,line,c,full,width,height)
    line:EnableMouse(strip>0 or not (UI.saved or UI.unlocked));line:Show()
    return bottom+height+c.spacing
end
shared.matchesTab=function(msg)
    if not shared.view.cfg.tabs or not shared.view.filter or shared.view.filter==1 then return true end
    if shared.view.filter==2 then
        local lower=msg:lower()
        return lower:find("%[%s*%d*%.?%s*world%s*%]") or lower:find("%[w%d+%]")
    end
    local name=msg:match("|Hplayer:([^:|]+)")
    if not name then return false end
    if shared.view.filter==3 then return shared.friends[short(name)] end
    return shared.guild[short(name)]
end
local function renderChat(now)
    local c=shared.view.cfg
    if shared.hover and (now>shared.hover.untilTime+25 or (shared.hover.owner.IsMouseOver and not shared.hover.owner:IsMouseOver())) then endItem(shared.hover.owner) end
    if shared.hover then
        if not shared.hover.ready and now>=shared.hover.due and now<shared.hover.untilTime then refreshItem() end
        return
    end
    if not shared.dirty and now<shared.expiry then return end
    shared.dirty=false;shared.expiry=now+3600
    for i,b in ipairs(shared.view.filters) do
        local selected=i==shared.view.filter
        caption(b,(selected and palette[c.accent][2] or muted)..b.title,b.tip,b.hint)
        show(b.mark,selected)
        if b.tabFill then show(b.tabFill,selected and c.rowStyle>1) end
    end
    for _,row in ipairs(shared.view.rows) do for _,part in pairs(row) do part:Hide() end end
    local bottom,index=39,1
    local list=history
    if UI.sample or c.ghost then
        list={{msg="|Hchannel:CHANNEL:6|h[6. World]|h |Hplayer:Kora|h[Kora]|h: Ready for another run? |Hitem:6948:0:0:0:0:0:0:0|h[Hearthstone]|h",time=now,r=.9,g=.9,b=.95},
            {msg="[Torment X] |Hplayer:Talun|h[Talun]|h: On my way.",time=now,r=.8,g=.9,b=1}}
    end
    -- Only scrollback needs the total match count and oldest-page measurements.
    local filtered
    if shared.offset>0 then
        filtered={}
        for i=#list,1,-1 do
            if inTab(list[i]) then filtered[#filtered+1]=list[i] end
        end
        local page,used=0,0
        local space=c.height-39-(c.tabs and 29 or 6)
        for i=#filtered,1,-1 do
            shared.view.measure:SetWidth(c.width-22);shared.view.measure:SetText(displayMessage(filtered[i],c))
            local need=math.max(c.size+2,math.ceil(shared.view.measure:GetStringHeight())+2)
            if #itemLinks(filtered[i])>0 and space>=c.size+26 then need=need+24 end
            if page>0 and used+need>space then break end
            used=used+need+c.spacing;page=page+1
        end
        shared.offset=clamp(shared.offset,0,math.max(0,#filtered-page))
    end
    local browsing=shared.offset>0 or now<(shared.view.browseUntil or 0) or UI.sample or shared.view.typing
    if browsing and shared.offset==0 and now<(shared.view.browseUntil or 0) then shared.expiry=shared.view.browseUntil end
    for i=1+shared.offset,#(filtered or list) do
        local rec=filtered and filtered[i] or list[#list-i+1]
        if filtered or inTab(rec) then
            if c.fade and not browsing then
                if now>=rec.time+c.seconds then break end
                shared.expiry=math.min(shared.expiry,rec.time+c.seconds)
            end
            bottom=drawRow(shared.view,index,rec,bottom,c)
            index=index+1
            if not bottom or bottom>=c.height-10 then break end
        end
    end
    if index==1 and browsing then
        drawRow(shared.view,1,{msg=muted.."No messages in this tab.",r=1,g=1,b=1},39,c)
    end
end
function UI.chatLayout(c)
    if shared.hover then endItem(shared.hover.owner) end
    if UI.peek and not c.enabled then
        c=setmetatable({enabled=true,hideOld=false,ghost=true},{__index=c,__newindex=c})
    end
    if not c.enabled then
        shared.offset=0;releaseInput();reveal()
        if shared.view then shared.view:Hide() end
        return
    end
    if not ChatFrame1 or not ChatFrame1.AddMessage then return end
    listen(ChatFrame1,1)
    if c.all then for i=3,(NUM_CHAT_WINDOWS or 10) do listen(_G["ChatFrame"..i],i) end end
    if not shared.view then
        shared.view=base("chat");UI.widgets.chat=nil
        shared.view.rows={};shared.view.measure=shared.view:CreateFontString(nil,"OVERLAY","GameFontNormal")
        shared.view.measure:Hide();if shared.view.measure.SetWordWrap then shared.view.measure:SetWordWrap(true) end
        shared.view:EnableMouseWheel(true);shared.view:SetScript("OnMouseWheel",scrollChat)
        shared.view.filters={};shared.view.filter=1
        shared.view.head=CreateFrame("Frame",nil,shared.view)
        shared.view.head:SetPoint("TOPLEFT");shared.view.head:SetPoint("TOPRIGHT");shared.view.head:SetHeight(24)
        shared.view.head.bg=fill(shared.view.head,.045,.072,.10,.95)
        for i,label in ipairs({"All","World","Friends","Guild"}) do
            local b=button(shared.view.head,0,1,62,function()
                if shared.hover then endItem(shared.hover.owner) end
                shared.view.filter=i;shared.offset=0;shared.view.browseUntil=GetTime()+30;shared.dirty=true
            end)
            b.title=label;b.mark=rect(b,0,21,62,2,.3,.85,.77)
            caption(b,label,i==1 and "All messages" or i==2 and "World channel" or "Messages from "..label)
            shared.view.filters[i]=b
        end
        shared.view.entry=CreateFrame("Button",nil,shared.view)
        local e=shared.view.entry
        e:SetPoint("BOTTOMLEFT",shared.view,"BOTTOMLEFT",0,0);e:SetPoint("BOTTOMRIGHT",shared.view,"BOTTOMRIGHT",0,0);e:SetHeight(32)
        e.bg=fill(e,.025,.045,.072,.85)
        e.rule=e:CreateTexture(nil,"ARTWORK");e.rule:SetPoint("TOPLEFT");e.rule:SetPoint("TOPRIGHT");e.rule:SetHeight(1)
        shared.view.prompt=text(e,12,7,210)
        shared.view.prompt:SetText(muted.."Click or press Enter to chat")
        shared.view.route=button(e,4,5,96,routeMenu,true)
        shared.view.route.keepColor=true
        shared.view.route:SetScript("OnMouseDown",function()
            shared.view.menuDraft=shared.input and shared.view.typing and shared.input.box:GetText() or nil
        end)
        fill(shared.view.route,.069,.136,.19,.98)
        caption(shared.view.route,shared.mint.."Local|r","Local Say","Choose a chat channel.")
        shared.view.route.arrow=text(shared.view.route,0,0,14,"CENTER")
        shared.view.route.arrow:ClearAllPoints();shared.view.route.arrow:SetPoint("RIGHT",-3,0)
        shared.view.route.arrow:SetText(muted.."v")
        e:SetScript("OnClick",function() beginMessage() end)
    end
    shared.view:SetSize(c.width,c.height);decorate(shared.view,c)
    shared.view.routeWidth=math.min(132,math.floor(c.width*.34))
    shared.view.route:SetWidth(shared.view.routeWidth);shared.view.route.label:SetWidth(shared.view.routeWidth-18)
    shared.view.entryAccent=nil;shared.view.routeKind=nil
    local free=c.width-shared.view.routeWidth-22
    shared.view.prompt:SetWidth(free)
    shared.view.prompt:SetText(muted..(free<225 and "Click to chat" or "Click or press Enter to chat"))
    shared.view.route:EnableMouse(not UI.saved and not UI.unlocked)
    shared.view.entry:EnableMouse(not UI.saved and not UI.unlocked)
    if c.ghost then releaseInput() else attachInput();inputState() end
    show(shared.view.head,c.tabs)
    local tint=palette[c.accent]
    local bg=c.theme==1 and UI.chromeColor("panel") or colors[c.theme]
    local header=UI.chromeColor("header")
    if c.rowStyle==1 then shared.view.head.bg:SetTexture(header[1],header[2],header[3],.95)
    else shared.view.head.bg:SetTexture(bg[1]+.025,bg[2]+.04,bg[3]+.055,.95) end
    for i,b in ipairs(shared.view.filters) do
        if c.rowStyle>1 then
            b.tabFill=b.tabFill or fill(b,1,1,1,1)
            b.tabFill:SetTexture(tint[3],tint[4],tint[5],.18)
        end
        local width=math.floor(c.width/4)
        b:ClearAllPoints();b:SetPoint("TOPLEFT",(i-1)*width,-1)
        b:SetWidth(width);b.label:SetWidth(width)
        b.mark:SetWidth(width);b.mark:SetTexture(tint[3],tint[4],tint[5],.95)
    end
    shared.view.bg:SetTexture(bg[1],bg[2],bg[3],c.alpha/100)
    local color=palette[c.accent]
    for _,edge in ipairs(shared.view.trim) do edge:SetTexture(color[3],color[4],color[5],.65) end
    panelFont(shared.view.measure,c,c.size,false)
    shared.view:Show();shared.dirty=true
    renderChat(GetTime())
    if not c.hideOld then reveal() end
end
function UI.chatTick()
    if not shared.view or not shared.view.cfg.enabled or not shared.view:IsShown() then return end
    local c=shared.view.cfg
    if not c.ghost then inputState() end;renderChat(GetTime())
    if c.hideOld and shared.input and shared.input.box:GetParent()==UIParent then
        dim(ChatFrame1);dim(ChatFrame1Tab);dim(ChatFrame1ButtonFrame);dim(ChatFrame1Background)
        dim(ChatFrameMenuButton)
        for i=2,(NUM_CHAT_WINDOWS or 10) do
            local f=_G["ChatFrame"..i]
            if f and f.isDocked then dim(_G["ChatFrame"..i.."Tab"]) end
        end
        dim(ChatFrame1UpButton);dim(ChatFrame1DownButton);dim(ChatFrame1BottomButton)
        dim(ChatFrame1 and ChatFrame1._dragonUIBgFrame)
    end
end
function UI.chatFailed(err)
    reveal();pcall(releaseInput)
    if shared.view then shared.view:Hide() end
    report("Chat",err)
end

end)
