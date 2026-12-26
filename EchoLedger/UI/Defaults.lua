EchoLedgerModule("Defaults", function(UI,shared)
local colors=shared.colors
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local fontRoot=shared.fontRoot
local text=shared.text
local caption=shared.caption
local button=shared.button
local place=shared.place
local visibility=shared.visibility
local statsLayout=shared.statsLayout
local arrangeRows=shared.arrangeRows
local rates=shared.rates

-- Customization start
local function copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=copy(v) end
    return out
end
local keys={"stats","meter","mode","page","overall","hud"}
local function snapshot(source)
    local result={}
    for _,k in ipairs(keys) do result[k]=copy(source[k]) end
    return result
end
local function loadView(v)
    for _,k in ipairs(keys) do shared.db[k]=copy(v[k]) end
end
local function defaults(t,d)
    for k,v in pairs(d) do
        if t[k]==nil then t[k]=copy(v)
        elseif type(v)=="table" and type(t[k])=="table" then defaults(t[k],v) end
    end
end
UI.bindStyles={"Labels","Letters","Dots"}
UI.bindAnchors={"Top left","Top","Middle","Bottom"}
UI.ahModes={"Unbound","BoE only"}
UI.ahGrades={"Any","Common","Uncommon","Rare","Epic","Legendary"}
local palette={
    {"Mint","|cff76ebce",.36,.91,.77},{"Glacier","|cff8bcdff",.45,.75,1},
    {"Amber","|cffffce7d",1,.77,.39},{"Orchid","|cffcfacff",.8,.61,1},
    {"Rose","|cffff97ac",1,.5,.61},{"Lime","|cffb2ed78",.65,.91,.36},
    {"Coral","|cffff856e",1,.38,.28},{"Tangerine","|cffffac57",1,.52,.11},
    {"Sun","|cffffe985",1,.86,.27},{"Jade","|cff50e497",.09,.77,.44},
    {"Lagoon","|cff40d6e5",.05,.73,.85},{"Cobalt","|cff769fff",.22,.46,1},
    {"Iris","|cffa492ff",.52,.38,1},{"Fuchsia","|cffff78de",1,.29,.78},
    {"Ruby","|cffff697d",.93,.12,.24},{"Sand","|cffe3c799",.88,.73,.49},
    {"Silver","|cffb4c6de",.65,.73,.84},{"Snow","|cfff5faff",.96,.98,1},
    {"Custom","|cff80deee",.5,.87,.93},
    {"Peach","|cffffbb94",1,.69,.52},{"Copper","|cffe59968",.90,.50,.29},
    {"Blush","|cffffb9d1",1,.65,.79},{"Berry","|cffea75a9",.85,.29,.55},
    {"Lavender","|cffd2c2ff",.77,.67,1},{"Periwinkle","|cff9faeff",.55,.61,1},
    {"Arctic","|cff9beaf9",.50,.87,.96},{"Seafoam","|cff82f5ca",.39,.93,.72},
    {"Pistachio","|cffcef19a",.78,.92,.52},{"Lemon","|cfffff49b",1,.94,.46}
}
do
local source=copy(palette)
local grades={{1,1,1},{1.15,1,.78},{.80,1,1.18},{1.13,.86,1.15},{.85,1.12,.93},{1,1,1}}
function UI.grade(h,r,g,b)
    local tint=grades[h.grade] or grades[1]
    local y=.2126*r+.7152*g+.0722*b
    local sat=h.grade==6 and 0 or h.saturation/100
    local function channel(v,i)
        local x=(y+(v-y)*sat)*tint[i]
        return math.max(0,math.min(1,((x-.5)*h.contrast/100+.5)*h.brightness/100))
    end
    return channel(r,1),channel(g,2),channel(b,3)
end
function UI.refreshColors(h)
    for i,p in ipairs(palette) do
        local raw=source[i]
        local r,g,b=raw[3],raw[4],raw[5]
        if i==19 then r,g,b=h.red/255,h.green/255,h.blue/255 end
        r,g,b=UI.grade(h,r,g,b)
        p[3],p[4],p[5]=r,g,b
        if i~=19 and h.grade==1 and h.saturation==100 and h.brightness==100 and h.contrast==100 then p[2]=raw[2]
        else
            local function hex(v) return math.floor((.22+.78*v)*255+.5) end
            p[2]=string.format("|cff%02x%02x%02x",hex(r),hex(g),hex(b))
        end
    end
    UI.refreshChrome(h,palette[h.accent] or palette[1])
    local ink=palette[(h.buttonText or 1)-1]
    local color=ink and ink[2]
    if color~=UI.buttonColor then
        UI.buttonColor=color
        for b in pairs(UI.buttons) do UI.paintLabel(b) end
    end
end
end
local themes={"Flat","Satin","Gradient","Prism","Aurora"}
local finishes={[4]="Interface\\AddOns\\EchoLedger\\Prism",[5]="Interface\\AddOns\\EchoLedger\\Aurora"}
function UI.tint(index) return palette[(index or 1)-1] end
local function paint(t,r,g,b,a)
    if UI.skinBar(t,r,g,b,a) then return end
    local style=shared.db.hud and shared.db.hud.texture or 1
    if style==1 or not t.SetVertexColor then
        t:SetTexture(r,g,b,a)
        if t.SetVertexColor then t:SetVertexColor(1,1,1,1) end
    elseif finishes[style] then
        if t:SetTexture(finishes[style])==false then t:SetTexture(1,1,1,1) end
        t:SetVertexColor(r,g,b,a)
    elseif style==3 and t.SetGradientAlpha then
        t:SetTexture(1,1,1,1);t:SetVertexColor(1,1,1,1)
        t:SetGradientAlpha("HORIZONTAL",r*.6,g*.6,b*.6,a,r,g,b,a)
    else
        t:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        t:SetVertexColor(r,g,b,a)
    end
end
local function show(f,yes) if yes then f:Show() else f:Hide() end end
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function locked() return InCombatLockdown and InCombatLockdown() end
-- Initialized later in shared: rogue, shaman
UI.schoolNames={"Physical","Holy","Fire","Nature","Frost","Shadow","Arcane"}
UI.schools={SHAMAN={3,4,5},MAGE={3,5,7},PRIEST={2,6,7},WARLOCK={6,3,7},PALADIN={2,3,6},DRUID={4,7,5}}
-- Class defaults use base ranks. Live timers resolve the learned rank by spell name.
UI.classDefaults={
    SHAMAN={2,403,{324,8050,17364,16166,16188,30823}},
    ROGUE={1,1752,{5277,13877,13750,14278,1033043,1036038}},
    HUNTER={6,3044,{3044,19503,19263,5384,781,19574}},
    WARLOCK={13,686,{172,348,17962,6789,5484,47241}},
    MAGE={11,133,{122,1953,2139,12051,45438,12042}},
    PRIEST={18,585,{17,139,586,8122,10060,47585}},
    DRUID={8,5176,{774,8936,22812,29166,1850,5217}},
    PALADIN={5,35395,{642,633,1022,1044,31884,853}},
    WARRIOR={16,100,{100,6552,871,12975,1719,23920}},
    DEATHKNIGHT={15,45477,{49576,47528,48792,48707,42650,49028}}
}
-- Match the localized name as well as the base ID for different ranks.
UI.classAuras={
    SHAMAN={53817,16246,324,52127,974,30823},
    ROGUE={1784,5171,13877,13750,5277,31224},
    HUNTER={13165,34074,3045,19574,5384,19263},
    WARLOCK={17941,71165,63167,47241,5697,28176},
    MAGE={48108,44544,57761,44401,12042,45438},
    PRIEST={17,139,15286,15473,10060,47585},
    DRUID={16870,48517,48518,22812,5217,29166},
    PALADIN={31884,642,48952,20216,54428,31801},
    WARRIOR={46916,60503,12328,1719,871,12975},
    DEATHKNIGHT={59052,51124,49222,48792,48707,51271}
}
function UI.classWatch()
    return copy(UI.classSpec[3])
end
function UI.formName()
    local i=GetShapeshiftForm and GetShapeshiftForm()
    if i and i>0 and GetShapeshiftFormInfo then
        local _,name=GetShapeshiftFormInfo(i)
        if type(name)=="string" then return name end
    end
end
local labels={}
local barSlots={1,61,49,25,37,13}
local barNames={"Main","Bottom left","Bottom right","Right","Left","Extra"}
local barKeys={"ACTIONBUTTON","MULTIACTIONBAR1BUTTON","MULTIACTIONBAR2BUTTON","MULTIACTIONBAR3BUTTON","MULTIACTIONBAR4BUTTON"}
local function barGroup(key)
    return key=="bar1" and "Main bar" or "Extra bars"
end
local function customBar(key)
    local h=shared.db.hud
    return h.barsOnly or (h.replace and h.original[barGroup(key)])
end
-- Visual layers never delay the value, prediction or actual fill.
UI.vitalLooks={
    {"Classic",1,1,0,55},{"Glass",2,2,0,36},{"Segments",3,3,10,42},
    {"Neon",4,4,0,68},{"Frost",2,5,5,55},{"Ember",4,3,8,72},
    {"Pulse",5,6,0,58},{"Minimal",1,1,0,35}
}
function UI.makeVital(index)
    local p=UI.vitalLooks[index]
    return {preset=index,finish=p[2],motion=p[3],segments=p[4],strength=p[5],speed=100,
        tint=1,brightness=index==8 and 65 or 100,warning=index~=8,threshold=0}
end
UI.vitalLayers={}
function UI.vitalPaint(owner,t,key,i,ratio,width,r,g,b,rankTint)
    local config=shared.db.hud.vitalFX[key][i]
    local limit=config.threshold>0 and config.threshold or (i==1 and shared.db.hud.low or 20)
    local warn=(not rankTint or shared.db.hud.rankHealth.low) and config.warning and ratio>0 and ratio<=limit/100
    local tint=not rankTint and UI.tint(config.tint)
    if tint then r,g,b=tint[3]*.58,tint[4]*.58,tint[5]*.58 end
    if warn and i==1 then r,g,b=.71,.10,.14 elseif warn then r,g,b=.72,.34,.06 end
    local bright=config.brightness/100
    r,g,b=math.min(1,r*bright),math.min(1,g*bright),math.min(1,b*bright)
    paint(t,r,g,b,.98)
    if config.finish==1 and config.motion==1 and config.segments<2 then
        UI.hideVital(t);return
    end
    local fx=UI.vitalLayers[t]
    if not fx then
        fx={ticks={},source=t};UI.vitalLayers[t]=fx
        for _,id in ipairs({"trail","gloss","spark","light"}) do
            local layer=rect(owner,0,0,1,1,1,1,1,0)
            layer:SetDrawLayer("ARTWORK");layer:ClearAllPoints()
            layer:SetPoint("TOPLEFT",t,"TOPLEFT",0,0);fx[id]=layer
        end
        fx.spark:ClearAllPoints();fx.spark:SetPoint("RIGHT",t,"RIGHT")
    end
    local h=t:GetHeight()
    local w=width*ratio
    local now=GetTime()
    local guid=key=="stats" and "stats" or UnitGUID(key)
    local delta=fx.ratio and fx.guid==guid and ratio-fx.ratio or 0
    if fx.guid~=guid or fx.cfg~=config or fx.width~=width then fx.change=nil;delta=0 end
    if math.abs(delta)>.001 then
        fx.change=now;fx.loss=delta<0;fx.before=fx.ratio
    end
    fx.off=false;fx.guid=guid;fx.cfg=config;fx.width=width;fx.ratio=ratio;fx.warn=warn
    fx.height=h;fx.r=r;fx.g=g;fx.b=b
    local style=config.finish
    local gloss=style==2 or style==4 or style==5
    show(fx.gloss,gloss)
    if gloss then
        fx.gloss:SetSize(math.max(1,w),style==2 and h*.4 or style==4 and 2 or 1)
        fx.gloss:SetTexture(1,1,1,style==2 and .13 or .46)
    end
    show(fx.spark,style==4 or style==3 or style==5)
    fx.spark:SetSize(math.min(2,math.max(1,w)),h);fx.spark:SetTexture(.85,.98,1,.75)
    for n=1,math.max(#fx.ticks,config.segments-1) do
        local tick=fx.ticks[n]
        if not tick then
            tick=rect(owner,0,0,1,h,0,.01,.03,.7);tick:SetDrawLayer("ARTWORK");fx.ticks[n]=tick
        end
        local on=n<config.segments and n/config.segments<ratio
        show(tick,on)
        if on then
            tick:ClearAllPoints();tick:SetPoint("TOPLEFT",t,"TOPLEFT",math.floor(width*n/config.segments),0)
            tick:SetSize(style==3 and 2 or 1,h)
        end
    end
    fx.trail:Hide();fx.light:Hide()
    if config.motion>1 and config.strength>0 then UI.animateVital(fx,now) end
end
function UI.animateVital(fx,now)
    local c=fx.cfg
    local w,h=fx.width*fx.ratio,fx.height
    local motion=c.motion
    local speed=c.speed/100
    local age=fx.change and (now-fx.change)*speed or 2
    local intensity=c.strength/100
    local trail=fx.loss and age<.75 and (motion==2 or motion==5)
    show(fx.trail,trail)
    if trail then
        fx.trail:ClearAllPoints();fx.trail:SetPoint("TOPLEFT",fx.source,"TOPLEFT",w,0)
        fx.trail:SetSize(math.max(1,(fx.before*fx.width-w)*(1-age/.75)^2),h)
        fx.trail:SetTexture(1,.66,.42,intensity*(1-age/.75))
    end
    local alpha,offset,span=0,0,w
    if motion==4 or motion==5 then
        local phase=(now*speed/2.5)%1
        span=math.min(w,math.max(3,w*.09));offset=phase*(w-span)
        alpha=.35*math.sin(phase*math.pi)
    elseif motion==6 or (motion==2 and fx.warn) then
        alpha=(fx.warn and .32 or .17)*(.5+.5*math.sin(now*speed*4))
    elseif age<.5 then alpha=.45*(1-age*2) end
    show(fx.light,alpha>0)
    if alpha>0 then
        fx.light:ClearAllPoints();fx.light:SetPoint("TOPLEFT",fx.source,"TOPLEFT",offset,0)
        fx.light:SetSize(math.max(1,span),h)
        fx.light:SetTexture(1,fx.warn and .44 or 1,fx.warn and .22 or 1,alpha*intensity)
    end
end
function UI.vitalTick(dt)
    UI.vitalClock=(UI.vitalClock or 0)+dt
    if UI.vitalClock<.025 then return end
    UI.vitalClock=0
    local now=GetTime()
    for t,fx in pairs(UI.vitalLayers) do
        if not fx.off and fx.cfg.motion>1 and fx.cfg.strength>0 and (not t.IsVisible or t:IsVisible()) then
            UI.animateVital(fx,now)
        end
    end
end
function UI.vitalDemo(key)
    if not UI.saved or UI.vitalTest~=key or not UI.vitalStart then return end
    local phase=GetTime()-UI.vitalStart
    if phase>=6 then UI.vitalTest=nil;return end
    if phase<1 then return .96,.88 elseif phase<2.8 then return .21,.14 end
    return math.min(1,.21+(phase-2.8)*.32),math.min(1,.14+(phase-2.8)*.29)
end
function UI.hideVital(t)
    local fx=UI.vitalLayers[t]
    if not fx or fx.off then return end
    fx.off=true;fx.ratio=nil;fx.change=nil
    fx.light:Hide();fx.spark:Hide();fx.gloss:Hide();fx.trail:Hide()
    for _,tick in ipairs(fx.ticks) do tick:Hide() end
end
-- Shared surface styles leave individual panel contents and click targets alone.
UI.lookTargets={
    {"party","Party","Groups"},{"raid","Raid","Groups"},{"group","Group menu","Groups"},
    {"player","Player","Units"},{"stats","Character","Character"},{"meter","Combat meter","Meter"},
    {"target","Target","Units"},{"focus","Focus","Units"},{"pet","Pet","Units"},
    {"run","Torment","Torment"},{"map","Minimap","Minimap"},{"progress","XP and rep","XP and rep"},
    {"quests","Quests","Quests"},{"chat","Chat","Chat"},{"inventory","Inventory","Inventory"},
    {"alerts","Timers","Timers"},{"plates","Debuffs","Timers"},{"life","Life bar","Units"},
    {"classHUD","Class tools","Units"},{"petCommands","Pet actions","Units"},{"formCommands","Forms","Units"}
}
for i=1,6 do
    table.insert(UI.lookTargets,{"bar"..i,"Action bar "..i,"Action bars"})
    table.insert(UI.lookTargets,{"totem"..i,"Totem "..i,"Totems"})
end
UI.surfaces={
    {"Original",0,0,0,1,1,1,1,0},
    {"Nightglass",.026,.046,.09,3,4,1,2,78},
    {"Astral",.068,.036,.13,5,3,2,3,91},
    {"Jade",.012,.075,.075,2,2,2,1,92},
    {"Ember",.102,.045,.02,4,5,2,2,94},
    {"Crimson",.104,.026,.057,6,3,2,2,95},
    {"Lime",.036,.068,.036,7,4,2,3,84},
    {"Graphite",.033,.036,.047,1,1,1,1,97},
    {"Ghost",.012,.019,.035,1,2,1,1,36},
    {"Harbor",.016,.063,.105,12,4,2,3,87},
    {"Copper",.10,.049,.026,9,5,3,1,96},
    {"Violet",.07,.041,.14,14,2,2,2,86},
    {"Ivory",.083,.076,.065,17,3,1,1,94},
    {"Verdant",.021,.067,.036,11,4,2,1,91},
    {"Ruby",.086,.018,.026,16,5,2,2,88}
}
function UI.surfaceConfig(i)
    local s=UI.surfaces[i]
    return {preset=i,accent=s[5],edge=s[6],weight=s[7],motion=s[8],shade=s[9],strength=70,speed=100,trigger=1}
end
UI.animatedPanels={}
function UI.panelLight(f,now)
    local layer=f.lookLayer
    local c=layer.spec
    local active=c.trigger==1 or (c.trigger==2 and UnitAffectingCombat and UnitAffectingCombat("player"))
        or (c.trigger==3 and ((f.IsMouseOver and f:IsMouseOver()) or (MouseIsOver and MouseIsOver(f))))
        or (c.trigger==4 and UnitHealth("player")<=UnitHealthMax("player")*shared.db.hud.low/100)
    local phase=now*c.speed/300%1
    local pulse=c.motion==2 and active and .72+.28*math.cos(phase*math.pi*2) or 1
    layer:SetAlpha(c.strength/100*pulse)
    local sweep=c.motion==3 and active
    show(layer.ray,sweep)
    if sweep then
        local w=f:GetWidth()
        local len=math.min(w*.23,50)
        layer.ray:ClearAllPoints();layer.ray:SetPoint("TOPLEFT",(w-len)*phase,0)
        layer.ray:SetSize(len,c.weight+1)
        layer.ray:SetAlpha(math.sin(math.pi*phase))
    end
end
function UI.surface(f,key)
    local c=shared.db.hud.surfaces[key]
    local layer=f.lookLayer
    local small=key:match("^menu%d") or key:match("^bar%d") or key=="run" or key=="progress"
    local alpha=shared.db.hud.opacity/100
    if key=="inventory" then alpha=shared.db.hud.inventory.opacity/100
    elseif key=="chat" then alpha=shared.db.hud.chat.alpha/100 end
    local minimal=f.cfg and UI.minimal(f.cfg)
    if key=="player" or key=="target" or key=="focus" or key=="pet" or key=="life" then
        UI.motionHost(f,"units",f.bg)
    elseif key:match("^bar%d") then UI.motionHost(f,"bars",f.bg)
    elseif key=="stats" or key=="meter" or key=="chat" or key=="quests" or key=="run"
        or key=="party" or key=="raid" or key=="progress" or key=="map" then UI.motionHost(f,"panels",f.bg)
    elseif key=="inventory" then UI.motionHost(f,"windows",f.bg) end
    local themed=UI.skinPanel(f,minimal and .14 or alpha,small and "header" or "panel")
    if f==shared.stats or f==shared.meter then
        UI.skinPanel(f.head,minimal and .25 or 1,"header")
    end
    UI.animatedPanels[f]=nil
    if themed and f.trim then for _,line in ipairs(f.trim) do line:Hide() end end
    if themed or not c or c.preset==1 then
        if layer then layer:Hide() end
        return
    end
    local s=UI.surfaces[c.preset]
    local a=palette[c.accent-1] or palette[shared.db.hud.accent]
    local r,g,b=UI.grade(shared.db.hud,s[2],s[3],s[4])
    f.bg:SetTexture(r,g,b,c.shade/100)
    if f==shared.stats or f==shared.meter then
        f.head.bg:SetTexture(s[2]+.04,s[3]+.045,s[4]+.055,.95)
        f.stripe:SetTexture(a[3],a[4],a[5],.9)
    end
    if f.trim then for _,line in ipairs(f.trim) do line:Hide() end end
    if not layer then
        layer=CreateFrame("Frame",nil,f);f.lookLayer=layer
        layer:EnableMouse(false);layer:SetAllPoints(f);layer:SetFrameLevel(f:GetFrameLevel()+10)
        for i=1,8 do layer[i]=rect(layer,0,0,1,1,1,1,1) end
        layer.ray=rect(layer,0,0,1,1,1,1,1);layer.ray:SetDrawLayer("ARTWORK")
    end
    layer.spec=c;layer:Show()
    local w=c.weight
    for i,point in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
        local h,v=layer[i],layer[i+4]
        h:ClearAllPoints();v:ClearAllPoints()
        h:SetPoint(point);v:SetPoint(point)
        h:SetTexture(a[3],a[4],a[5],1);v:SetTexture(a[3],a[4],a[5],1)
        local length=math.min(13,f:GetWidth()/3,f:GetHeight()/3)
        if c.edge==4 then
            h:SetSize(length,w);v:SetSize(w,length);h:Show();v:Show()
        else
            h:SetHeight(w);v:SetWidth(w)
            h:SetPoint(i<=2 and "TOPRIGHT" or "BOTTOMRIGHT")
            v:SetPoint(i%2==1 and "BOTTOMLEFT" or "BOTTOMRIGHT")
            show(h,i==1 and (c.edge==2 or c.edge==3) or i==3 and c.edge==3)
            show(v,i==1 and (c.edge==3 or c.edge==5) or i==2 and c.edge==3)
        end
    end
    if c.motion>1 then UI.animatedPanels[f]=true end
    UI.panelLight(f,GetTime())
end
function UI.panelTick(dt)
    if not next(UI.animatedPanels) then return end
    UI.panelClock=(UI.panelClock or 0)+dt
    if UI.panelClock<.033 then return end
    UI.panelClock=0
    local now=GetTime()
    for f in pairs(UI.animatedPanels) do
        if not f.IsVisible or f:IsVisible() then UI.panelLight(f,now) end
    end
end
UI.astralDefaults={start=1,scale=100,tips=true,guideScale=100,playerTrail=true,trailHeight=100,trailLength=175,markers=true,autoRequest=true,
    localOnly=false,portalSeconds=2,guideSeconds=2,wantedOnly=false,showCompleted=true,
    showAvoid=true,capture=true,fights=60,zero=true,sort=1,resources=true,revives=true,
    guard=true,shortcut=true,reviewOnly=false,changesOnly=false,diagnosticSeconds=2}
local function layoutDefaults()
    local h={fullTheme=0,themeRims=true,themeFrames=true,themeGauges=true,themeType=true,themeAccent=true,
        windowStyle=1,accent=UI.classSpec[1],font=1,size=13,texture=1,opacity=96,edge=true,low=30,snap=8,grid=true,
        buttonText=1,grade=1,saturation=100,brightness=100,contrast=100,red=128,green=222,blue=238,
        original={},replace=false,cleanTimers=true,nativeMoves=true,chat={enabled=false,hideOld=true,inputDocked=true,tabs=true,width=440,height=202,x=.135,y=.78,scale=1,opacity=100,spacing=0,unique=true,friendColor=1,guildColor=6,worldColor=2,theme=1,font=1,size=14,alpha=70,accent=1,fade=true,seconds=60,all=false,outline=true},
        order={},hiddenStats={},animations=true,sound=false,watch={},filter=1,
        healthTint=1,powerTint=1,pulseSpeed=10,warning=3,flashTime=16}
    h.animateThemes=true;h.motionQuality=2;h.motionCombat=2;h.motionAdaptive=true
    h.themeMotion={}
    for i=1,#UI.skins do h.themeMotion[i]=UI.motionDefaults() end
    h.astral=copy(UI.astralDefaults)
    h.enemyIcons={enabled=true,plates=true,target=true,focus=true,neutral=false,selectedOnly=false,
        size=16,unitSize=17,side=1,gap=3,opacity=100,iconsOnly=false,mono=false,
        boss=true,add=true,trash=true,rare=true,rareelite=true,elite=true,minor=true,danger=false,
        bossColor=7,addColor=8,trashColor=17,rareColor=2,rareeliteColor=14,eliteColor=3,
        minorColor=17,dangerColor=15,levelGap=3}
    h.buffPriority={enabled=false,rules={}}
    h.debuffPriority={enabled=false,target=true,plates=true,nearby=false,only=false,personal=false,unknown=true,rules={}}
    h.rankHealth={enabled=true,plates=true,target=true,focus=true,neutral=false,selectedOnly=false,
        low=true,threat=false,boss=true,add=true,trash=true,rare=true,rareelite=true,elite=true,
        minor=true,danger=false,levelGap=3,bossColor=15,addColor=8,trashColor=7,rareColor=2,
        rareeliteColor=14,eliteColor=3,minorColor=17,dangerColor=5}
    h.tooltips={buffs=true,dungeons=true,editor=true}
    for _,entry in ipairs(UI.lookTargets) do
        local id=entry[1]
        h.tooltips[id]=not id:match("^menu")
    end
    h.surfaces={}
    for _,entry in ipairs(UI.lookTargets) do h.surfaces[entry[1]]=UI.surfaceConfig(1) end
    h.healFX={mode=2,side=1,size=18,tint=1,crit=9,over=false,spell=false,duration=12,minimum=1,
        merge=3,motion=true,efficiency=false,prediction=10,opacity=65}
    h.vitalFX={}
    for _,key in ipairs({"player","target","focus","pet","stats"}) do
        h.vitalFX[key]={UI.makeVital(1),UI.makeVital(1)}
    end
    h.editor={scale=1}
    h.auraStyle={scale=1,width=248,height=88,iconSize=30,gap=4,buffFlow=1,debuffFlow=1,style=1,accent=1,timers=true,stacks=true,line=true,arrow=false,size=11,zoom=7}
    for i=1,9 do h.order[i]={1,2,3,4,5,6,7,8};h.hiddenStats[i]={} end
    local function module(x,y)
        return {x=x,y=y,scale=1,hidden=true,opacity=100,combat=false}
    end
    h.dungeons={x=.66,y=.22,scale=1,compact=false,level=false,pins=true,eye=1,
        tracker={x=.73,y=.27,scale=1,enabled=true,collapsed=false,rewards=true,questSlot=true}}
    h.group=module(.75,.35);h.group.hidden=false
    for _,key in ipairs({"party","raid"}) do
        local raid=key=="raid"
        local c=module(raid and .26 or .17,raid and .30 or .36)
        c.hidden=false;c.mode=1;c.width=raid and 126 or 188;c.height=raid and 30 or 40
        c.columns=raid and 4 or 1;c.gap=3;c.power=true;c.classColor=true;c.values=1
        c.fontSize=raid and 11 or 13;c.typeface=1;c.low=30;c.tags=true;c.target=true;c.replace=true
        if not raid then
            c.dps=true;c.dpsWidth=68;c.dpsLast=true;c.leaveButton=true;c.resourceText=true;c.resourceHeight=15;c.auraCount=4;c.auraSize=18
            c.benefits=true;c.harmful=true;c.auraTimers=true;c.current=true
        end
        h[key]=c
    end
    for i,key in ipairs({"player","target","focus"}) do
        local c=module(({.35,.65,.77})[i],i==3 and .39 or .65)
        c.width=226;c.portrait=true;c.power=true;c.percent=true;c.cast=true;c.shield=true;c.color=1;c.heals=true
        c.headerCast=key=="player"
        c.hpHeight=18;c.mpHeight=16;c.rowGap=0;c.powerFirst=false;c.trackOpacity=0
        c.hpFormat=1;c.mpFormat=1;c.hpAlign=2;c.mpAlign=2;c.hpInk=18;c.mpInk=18
        c.hpSize=13;c.mpSize=12;c.outlineBars=false;c.compactBars=false;c.mpTint=1
        c.hpLabel=false;c.mpLabel=false;c.dynamicHP=false;c.typeface=1
        h[key]=c
    end
    defaults(h.target,{sideDebuffs=true,debuffBelow=true,sideCount=4,sideSize=24,sideMine=false,sidePriority=true,sideTimers=true,
        danger=true,dangerGap=3,rankBadge=true})
    h.life=module(.368,.86)
    defaults(h.life,{direction=1,length=128,thickness=30,color=10,resource=12,power=true,
        numbers=true,shield=true,marks=true,warning=true,typeface=1})
    h.pet=copy(h.focus);h.pet.x=.24;h.pet.y=.49
    h.pet.petTarget=true;h.pet.mood=true
    for i,key in ipairs({"classHUD","petCommands","formCommands"}) do
        local c=module(i==1 and .35 or .5,({.59,.66,.61})[i])
        c.mode=i==1 and not shared.shaman and 1 or 3
        c.width=264;c.size=30;c.gap=3;c.columns=i==2 and 10 or 6;c.accent=1
        c.labels=true;c.timers=true;c.keys=true;c.petInfo=true;c.outline=true;c.typeface=1
        c.fontSize=12;c.minimal=false
        h[key]=c
    end
    h.classHUD.auraMode=1
    h.map=module(.92,.015)
    defaults(h.map,{miniHD=true,ledgerM=true,mapTerrain=false,zoneRouteLine=true,miniRouteLine=true,bossRoutes=true,learnRoutes=true,autoBoss=true,miniBossPins=true,miniBossSize=15,bossArrow=true,bossOpenMap=true,mapObjectives=true,mapPortraits=true,mapLockouts=true,raidRooms=true,mapBossPins=true,mapInstances=true,mapFlights=true,mapWidth=600,mapOpacity=98,mapParty=true,mapGuide=true,mapPin=14,mapKey=false,cleanButtons=true,calendar=true,mail=true,tools=true,hideIcons=true,size=164,zone=true,coords=true,clock=true,shape=1,accent=1,border=true,fontSize=12})
    h.run=module(.92,.225)
    defaults(h.run,{width=226,dock=true,ash=true,shards=true,rez=true,bonus=true,gauge=true,compact=true,coins=true,
        accent=1,fontSize=13,border=true,buttons=true,barHeight=6,labels=true})
    h.progress=module(.5,.57)
    defaults(h.progress,{width=300,rowHeight=19,padding=4,gap=2,secondary=1,restOverlay=true,
        xpTint=1,repTint=1,restTint=2,fillAlpha=78,bg=88,border=true,reverse=false,ticks=0,
        labels=true,level=true,amount=1,percent=true,remaining=false,fontSize=13,typeface=1,align=2,outline=false})
    h.quests=module(.875,.245);h.quests.width=274
    local q=h.quests
    q.countTint=1;q.gradient=false;q.lowTint=7;q.midTint=9;q.highTint=10
    q.targets=false;q.rows=8;q.spacing=19;q.level=true;q.objectives=true;q.group=true;q.complete=true;q.hideEmpty=false
    q.titleColor=3;q.doneColor=1;q.taskColor=2;q.fontSize=13;q.header=true;q.log=true
    q.bg=88;q.indent=12;q.outline=false;q.typeface=1;q.border=true
    h.rack=true;h.textMenuInitialized=true
    h.chat.shortTags=true;h.chat.rowStyle=1;h.chat.itemStyle=1
    h.cooldownFx={floor=23,curve=1,glow=true,color=1,strength=65,length=600}
    h.paper={scale=95,opacity=98,levels=true,durability=true,quality=true,model=true,accent=1,stats=1,
        width=636,height=468,coded=true,statIcons=true,baseTint=1,combatTint=1,gearScore=true,gearSize=42,ink=1,valueTint=1,levelTint=1,skin=1,typeface=1,fontSize=13,stripes=true}
    for _,key in ipairs({"talents","passives"}) do
        h[key]={width=key=="talents" and 710 or 840,height=626,scale=95,opacity=98,accent=1,ink=1,skin=1,
            typeface=1,fontSize=13,view=1,icon=34,zoom=85,gap=5,links=true,ranks=true,dim=true,details=true,
            learnedTint=1,fullTint=1,emptyTint=1,pinTint=1,linkTint=1,marks={},labels=false,cards=true}
    end
    h.collections={enabled=true,scale=100,icons=true,filter=1,order=1,stars={},accent=0,dense=false,dim=true,tips=true,manage=false,typeface=1,fontSize=13}
    h.spellbook={width=620,height=466,scale=95,opacity=98,accent=1,ink=1,rankTint=1,passiveTint=1,skin=1,
        typeface=1,fontSize=13,iconSize=36,gap=5,columns=0,style=1,order=1,highest=true,ranks=true,
        passive=true,timers=true,school=true,stripes=true,stars=true,favorites={},rail=true,details=true,casting=true,progress=true}
    h.inventory={itemMenu=true,allowDelete=true,boe=true,bop=true,soul=true,boeTint=11,bopTint=3,soulTint=18,
        bindStyle=1,bindAnchor=1,bindSize=10,ahTab=true,ahMode=1,ahQuality=1,ahPinned=false,protectBoe=true,
        tabOrder="128A345679",tabHidden={},tabTint={},tabCompact={},tabFirst=1,tabGap=2,tabStyle=1,
        tabWidth=54,tomeFilter=1,separateTomes=true,affixMarks=true,autoSort=true,separate=true,enabled=true,scale=90,opacity=96,empty=12,fit=true,accent=1,grid=true,gap=3,
        view=1,itemStyle=1,size=39,columns=0,order=1,skin=1,emptySlots=false,quality=true,levels=false,match=true,capacity=true,
        x=.72,y=.16,width=520,height=510}
    h.shortcuts={textColor=1,enabled=true,scale=1,size=32,gap=4,columns=12,accent=1,opacity=100,items={},width=82,textHeight=25,labelSize=13,typeface=1,outline=false,colored=false,crop=7,stripe=true,freeSpace=true,offsets={},muted={},anchor=true,style=3}
    h.classKeys={};h.deck={};h.edgeSnap=12;h.barGap=3;h.hoverFade=110;h.shortcuts.align=false
    h.freePlacement=true;h.linkEdges=false;h.dockLinks={};h.dockOff={}
    for i=1,6 do
        local c=module(.5,.75+(i-1)*.056)
        c.slot=1+(i-1)*12;c.count=12;c.columns=12;c.gap=3;c.size=32;c.timer=true;c.numbers=true
        c.bindings={};c.pins={};c.keys=true;c.stacks=true;c.showEmpty=true;c.zoom=6;c.shade=85;c.stroke=true
        c.progress=true;c.usable=true;c.snap=true;c.accent=1;c.editSlots=true;c.reverse=false
        h["bar"..i]=c
        local clean=copy(c)
        clean.hidden=i==6 and not DragonUI_ExtraBarButton1
        clean.slot=barSlots[i];clean.paged=i==1;clean.external=i==6 and DragonUI_ExtraBarButton1~=nil
        clean.flow=true;clean.gap=2;clean.size=(i==4 or i==5) and 29 or 35
        clean.columns=(i==4 or i==5) and 1 or 12
        clean.numbers=false;clean.shade=64
        h.deck["bar"..i]=clean
    end
    for i,id in ipairs({3599,8075,5394,8512,2484,36936}) do
        local c=module(.5+(i-3.5)*.043,.68)
        c.spell=id;c.size=42;c.motion=true;c.timer=true;c.bind="";c.columns=1;c.count=1;c.gap=0
        c.look=1;c.nameWidth=104;c.keyText=true
        if i==5 then c.allCalls=true end
        h["totem"..i]=c
    end
    h.alerts=module(.5,.53);h.alerts.flow=1;h.alerts.limit=6;h.alerts.size=35;h.alerts.gap=4
    h.alerts.totems=true;h.alerts.buffs=true;h.alerts.cooldowns=true;h.alerts.procs=true;h.alerts.casts=true
    h.nameplates={enabled=true,priority=1,engaged=true,window=6,neutral=false}
    for k=1,4 do h.nameplates[k]=UI.plateDefaults(k) end
    h.plates=module(.5,.29);h.plates.flow=1;h.plates.limit=5;h.plates.size=24;h.plates.gap=3
    h.plates.attach=true;h.plates.mine=true;h.plates.yOffset=12;h.plates.nearby=false;h.plates.watchOnly=false
    defaults(h.plates,{level=true,delta=true,rank=true,commonRanks=true,weak=true,buffs=true,debuffs=true,times=true,clean=true,nearbyClean=true})
    defaults(h.plates,{iconMode=1,goodMax=2,badMax=3,targetEffects=1,otherEffects=1,stacks=false,
        expire=3,buffTint=10,badTint=7,zoom=8,timedOnly=false,dimIcons=85,badFirst=true})
    h.watch=UI.classWatch()
    return {hud=h,page=1,mode=1,overall=true,
        stats={layout=1,vitals=true,percent=true,stripes=true,spacing=24,x=.15,y=.25,width=274,height=182,scale=1,opacity=100},
        meter={descriptions=true,resetDungeon=false,resetRaid=false,resetPvP=false,resetGroup=false,x=.84,y=.55,width=346,height=250,scale=1,opacity=100,compact=true,icons=true,bars=true,elements=true,
            amount=true,rate=true,share=true,color=1,maxRows=29,barStyle=1,barAlpha=78,barBasis=1}}
end
local function cfg(key)
    if shared.db.hud.deck[key] and customBar(key) then return shared.db.hud.deck[key] end
    return shared.db.hud[key] or shared.db[key]
end
local function arrangeBars()
    local h=shared.db.hud
    local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
    local bottom,right=12,8
    local rows={}
    for pass=1,UI.peek and 2 or 1 do
      for i=1,6 do
        local source=cfg("bar"..i)
        if source.flow and (not source.hidden and pass==1 or source.hidden and pass==2) then
            local c=source
            if pass==2 then
                -- Keep automatic preview positions out of the saved layout.
                c=setmetatable({hidden=false,ghost=true,x=source.x,y=source.y},{__index=source,__newindex=source})
                rows[i]=c
            end
            local cols=math.min(c.columns,c.count)
            local w=(6+cols*(c.size+c.gap)-c.gap)*c.scale
            local height=(6+math.ceil(c.count/cols)*(c.size+c.gap)-c.gap)*c.scale
            if i==4 or i==5 then
                c.x=1-(right+w/2)/sw;c.y=math.max(.03,1-(height+100)/sh)
                right=right+w+h.barGap
            else
                c.x=.5;c.y=math.max(.02,1-(bottom+height)/sh)
                bottom=bottom+height+h.barGap
            end
        end
      end
    end
    return rows
end
function UI.slot(index,name)
    labels[index]=name
    local h=shared.db.hud
    if not h then return index end
    local slot=0
    for _,id in ipairs(h.order[shared.db.page]) do
        if not h.hiddenStats[shared.db.page][id] then
            slot=slot+1
            if id==index then return slot end
        end
    end
end
function UI.meterColor(mode)
    local k=shared.db.meter.color
    if not k or k==1 then return colors[mode] end
    local a=palette[k-1]
    return {a[3]*.68,a[4]*.68,a[5]*.68}
end
function UI.columnLabels(mode)
    local c,cols=shared.db.meter,{}
    if c.amount then cols[#cols+1]="Total" end
    if c.rate then cols[#cols+1]=rates[mode] end
    if c.share then cols[#cols+1]=mode==2 and shared.db.hud.healFX.efficiency and "Eff." or "Share" end
    return table.concat(cols," / ")
end
function UI.columns(row,width,schools,echoes)
    local c=shared.db.meter
    local icons=c.icons and not UI.minimal(c) and (not schools or shared.meter.schoolView)
    show(row.icon,icons);show(row.bar,c.bars)
    local off=6
    local function column(t,enabled,w)
        show(t,enabled)
        if enabled then
            t:ClearAllPoints();t:SetPoint("RIGHT",-off,0);off=off+w
        end
    end
    column(row.value,echoes or schools or c.share,54);column(row.rate,echoes or not schools and c.rate,59);column(row.amount,echoes or schools or c.amount,59)
    local left=icons and (c.compact and 19 or 26) or 6
    local n=row.elementCount or 0
    if n>0 then
        local spacing=n>3 and 5 or 7
        for i=1,n do
            local mark=row.elements[i]
            mark:ClearAllPoints();mark:SetPoint("LEFT",row,"LEFT",left+(i-1)*spacing,0)
            mark:SetSize(spacing-2,c.compact and 10 or 15)
        end
        left=left+n*spacing+3
    end
    row.name:ClearAllPoints();row.name:SetPoint("LEFT",left,0)
    row.name:SetWidth(math.max(32,width-off-left))
end
function UI.remember()
    if not UI.saved then return end
    local stack=UI.undo
    if #stack>=30 then table.remove(stack,1) end
    stack[#stack+1]=snapshot(shared.db)
    if UI.classDraft then stack[#stack].partDraft=copy(UI.classDraft) end
end
function UI.snap(c)
    if not (UI.saved or UI.unlocked) or shared.db.hud.snap==0 or not shared.db.hud.grid or shared.db.hud.freePlacement then return end
    local step=shared.db.hud.snap
    c.x=clamp(.5+math.floor((c.x-.5)*UIParent:GetWidth()/step+.5)*step/UIParent:GetWidth(),0,1)
    c.y=clamp(.5+math.floor((c.y-.5)*UIParent:GetHeight()/step+.5)*step/UIParent:GetHeight(),0,1)
end
local function frame(name)
    local f=CreateFrame("Frame",name,UIParent)
    UI.hudRoots[f]=name or true
    f:SetFrameStrata("MEDIUM");f:SetMovable(true);f:SetClampedToScreen(true)
    return f
end
function UI.minimal(c) return c.minimal or shared.db.hud.minimal end
local function trim(f)
    if not f.trim then
        f.trim={}
        for i,k in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
            local l=f:CreateTexture(nil,"OVERLAY")
            if i<=2 then l:SetHeight(1);l:SetPoint(k.."LEFT");l:SetPoint(k.."RIGHT")
            else l:SetWidth(1);l:SetPoint("TOP"..k);l:SetPoint("BOTTOM"..k) end
            f.trim[i]=l
        end
    end
    local a=palette[shared.db.hud.accent]
    local r,g,b=UI.skinAccent(a)
    for _,l in ipairs(f.trim) do l:SetTexture(r,g,b,.52);show(l,shared.db.hud.edge and not UI.minimal(f.cfg)) end
end
local function base(key)
    local f=frame("EchoLedger_"..key)
    UI.widgets[key]=f
    f.key=key;f.bg=fill(f,.027,.042,.065,.96)
    UI.bindSelect(f,key)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function()
        UI.startMove(f)
    end)
    f:SetScript("OnDragStop",function()
        UI.finishMove(f)
    end)
    f:EnableMouseWheel(false)
    return f
end
function UI.previewTag(f,enabled)
    if not enabled then if f.previewBadge then f.previewBadge:Hide() end;return end
    if not f.previewBadge then
        local b=CreateFrame("Frame",nil,f);f.previewBadge=b
        b:SetFrameLevel(f:GetFrameLevel()+16);b:EnableMouse(false);b:SetSize(64,15)
        fill(b,.18,.10,.018,.98)
        local label=text(b,0,0,64,"CENTER");label:SetHeight(15)
        UI.fonts[label]=nil;label:SetFont(fontRoot.."consolab.ttf",11,"")
        label:SetText("|cffffd173PREVIEW|r")
    end
    local b=f.previewBadge
    if b.placed and b.IsShown and b:IsShown() and UI.moving~=f then return end
    b.placed=true;b:ClearAllPoints()
    if f.GetTop and f:GetTop() and f:GetTop()*f:GetScale()>UIParent:GetHeight()-18 then
        b:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0)
    else b:SetPoint("BOTTOMRIGHT",f,"TOPRIGHT",0,1) end
    b:Show()
end
function UI.previewCfg(c)
    if not UI.peek or not c.hidden then return c end
    return setmetatable({hidden=false,ghost=true},{__index=c,__newindex=c})
end
local function decorate(f,c)
    f.cfg=c;place(f);trim(f)
    f:SetAlpha(c.ghost and .72 or c.opacity/100)
    if f.previewBadge then f.previewBadge.placed=false end
    UI.previewTag(f,c.ghost or (UI.sample and (f==shared.meter or f.key=="chat")))
    local base=UI.chromeColor("panel")
    local br,bg,bb=UI.grade(shared.db.hud,base[1],base[2],base[3])
    f.bg:SetTexture(br,bg,bb,UI.minimal(c) and .14 or shared.db.hud.opacity/100)
    if f.key then
        local movable=UI.unlocked or (f.bar and UI.saved~=nil)
        if movable then
            if not f.handle then
                local b=button(f,0,0,68,function() end)
                if f.bar then UI.bindSelect(b,f.key) end
                fill(b,.035,.065,.09,.96)
                b:RegisterForDrag("LeftButton")
                b:SetScript("OnDragStart",function() UI.startMove(f) end)
                b:SetScript("OnDragStop",function() UI.finishMove(f) end)
                f.handle=b
            end
            local b=f.handle
            b:ClearAllPoints()
            if f.bar then
                local vertical=f:GetHeight()>f:GetWidth()
                local w=vertical and math.max(24,math.min(60,f:GetWidth())) or 62
                b:SetWidth(w);b.label:SetWidth(w)
                if vertical then
                    if c.y*UIParent:GetHeight()<24*c.scale then b:SetPoint("TOP",f,"BOTTOM",0,-2)
                    else b:SetPoint("BOTTOM",f,"TOP",0,2) end
                elseif c.x*UIParent:GetWidth()<(f:GetWidth()/2+w+3)*c.scale then
                    b:SetPoint("LEFT",f,"RIGHT",2,0)
                else b:SetPoint("RIGHT",f,"LEFT",-2,0) end
                caption(b,gold..(vertical and "#"..f.bar or "Bar "..f.bar),"Move action bar "..f.bar,"Drag any icon to move the row. Shift-drag to move one button.")
            else
                b:SetPoint("BOTTOM",f,"TOP",0,1)
                caption(b,gold..f.key,"Drag to move","Lock to resume normal clicks")
            end
        end
        if f.handle then show(f.handle,movable) end
    end
    if f.key then f:EnableMouse(UI.saved~=nil or UI.unlocked==true) end
end
local function active(c)
    return not c.hidden and (UI.saved or UI.unlocked or not c.combat or UnitAffectingCombat("player"))
end
local function reskin()
    local h=shared.db.hud
    local a=palette[h.accent];shared.mint=UI.themeInk or a[2]
    for t,kind in pairs(UI.fonts) do
        if t.SetFont and not t.fixed then
            local bold=kind=="GameFontNormal"
            local path=h.font==1 and fontRoot..(bold and "consolab.ttf" or "consola.ttf") or
                h.font==2 and "Fonts\\FRIZQT__.TTF" or "Fonts\\ARIALN.TTF"
            local ok,loaded=pcall(t.SetFont,t,UI.skinFont(path),h.size,"")
            if (not ok or not loaded) and t.SetFontObject then t:SetFontObject(kind) end
        end
    end
    shared.stats.cfg=shared.db.stats;statsLayout()
    for _,key in ipairs({"stats","meter"}) do
        local f=key=="stats" and shared.stats or shared.meter
        local c=UI.previewCfg(shared.db[key]);f.cfg=c;f:SetWidth(c.width);visibility(f);decorate(f,c)
        local head=UI.chromeColor("header")
        f.head.bg:SetTexture(head[1],head[2],head[3],UI.minimal(c) and .25 or 1)

        show(f.stripe,not UI.minimal(c))
        f.stripe:SetTexture(UI.skinAccent(a))
    end
    for _,t in ipairs(shared.meter.tabs) do t.line:SetTexture(a[3],a[4],a[5],1) end
    arrangeRows(shared.meter)
end
UI.paint=paint

-- Direct settings do not enter HUD editing, snapshot layouts or rebuild bars.
function UI.meterSettings() UI.quickPanel("meter") end
function UI.quickPanel(keyName)
    for _,other in ipairs({"inventory","meter","paper","spellbook","passives","talents"}) do
        local panel=UI[other.."Menu"]
        if other~=keyName and panel and panel:IsShown() then panel:Hide() end
    end
    local inventory=keyName=="inventory"
    local paper=keyName=="paper"
    local book=keyName=="spellbook"
    local tree=keyName=="talents" or keyName=="passives"
    local isMeter=keyName=="meter"
    local field=keyName.."Menu"
    local p=UI[field]
    if p and p:IsShown() then p:Hide();return end
    if not p then
        local name=tree and (keyName=="talents" and "EchoLedgerTalentSettings" or "EchoLedgerPassiveSettings") or book and "EchoLedgerSpellSettings" or inventory and "EchoLedgerBagSettings" or paper and "EchoLedgerCharacterSettings" or "EchoLedgerMeterSettings"
        local rows=tree and 12 or book and 14 or inventory and 20 or paper and 12 or 13
        local height=86+rows*26
        p=CreateFrame("Frame",name,UIParent)
        UI[field]=p;p.rows={}
        p:SetFrameStrata("DIALOG");p:SetSize(474,height);p:SetPoint("CENTER")
        p:SetScale(math.min(1,UIParent:GetWidth()/490,UIParent:GetHeight()/(height+16)))
        p:SetClampedToScreen(true);p:EnableMouse(true);p:SetMovable(true);p:RegisterForDrag("LeftButton")
        p:SetScript("OnDragStart",function(self) self:StartMoving() end)
        p:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        if UISpecialFrames then table.insert(UISpecialFrames,name) end
        UI.chromeFill(p,"panel");rect(p,0,0,474,2,.25,.86,.74)
        text(p,12,10,250,"LEFT","GameFontNormal"):SetText(shared.mint..(tree and keyName:upper() or book and "SPELLBOOK" or inventory and "INVENTORY" or paper and "CHARACTER" or "COMBAT METER"))
        caption(button(p,392,7,70,function() p:Hide() end),"Done")
        if inventory or isMeter then
            caption(button(p,276,7,110,function()
                UI.astralSettings(inventory and "Anvil" or "Echo impact")
            end),inventory and "Anvil options" or "Echo options")
        end
        text(p,12,36,202):SetText(muted.."DISPLAY")
        text(p,242,36,202):SetText(muted..(tree and "NODES & COLORS" or book and "STYLE & FILTERS" or inventory and "ITEMS & FILTERS" or paper and "EQUIPMENT" or "BARS & SIZE"))
        p.note=text(p,12,height-26,450)
        local names={isMeter and "By mode" or "Theme"}
        for _,entry in ipairs(palette) do names[#names+1]=entry[1] end
        local n=0
        local function option(label,key,choices,lo,hi,step,suffix)
            local x=n<rows and 12 or 242
            local y=56+(n%rows)*26;n=n+1
            rect(p,x,y,220,24,.048,.083,.12)
            text(p,x+6,y+3,108):SetText(label)
            local function changeValue(d)
                if book and locked() then return end
                if key=="tabEditor" then
                    p:Hide();UI.openPage("Inventory")
                    if (UI.saved or UI.combatDraft) and shared.edit.list then shared.edit.list:findLabel("Edit tab") end
                    return
                end
                if key=="pins" then p:Hide();UI.openPins();return end
                UI.remember()
                local c=isMeter and shared.db.meter or shared.db.hud[keyName]
                if key=="saveCombat" then
                    local current=EchoLedgerCurrentFight()
                    if current and not current.stop then say("Change combat storage after the fight.");return end
                    shared.db.saveCombat=not shared.db.saveCombat;shared.scroll=0
                elseif key=="overall" then shared.db.overall=not shared.db.overall;shared.scroll=0
                elseif key=="efficiency" then shared.db.hud.healFX.efficiency=not shared.db.hud.healFX.efficiency
                elseif key=="tips" then shared.db.hud.tooltips[keyName]=not UI.tips(keyName)
                elseif key=="columns" then c.columns=(c.columns+d)%(book and 7 or 21)
                elseif choices then c[key]=(c[key]-1+d)%#choices+1
                elseif lo then
                    local v=isMeter and key=="scale" and math.floor(c.scale*100+.5) or c[key]
                    v=math.max(lo,math.min(hi,v+d*step))
                    c[key]=isMeter and key=="scale" and v/100 or v
                else c[key]=not c[key] end
                if tree then UI.paintTree(keyName,key);if UI.saved then UI.sync(true) end;return end
                if inventory then UI.changeBagSetting(key);return end
                if book then UI.paintBook(true,key);if UI.saved then UI.sync(true) end;return end
                if paper then UI.paintPaper(true);if UI.saved then UI.sync(true) end;return end
                if key=="scale" or key=="width" or key=="height" or key=="opacity" then
                    shared.meter:SetWidth(c.width);visibility(shared.meter);place(shared.meter);shared.meter:SetAlpha(c.opacity/100)
                    UI.followDocks()
                end
                if key=="compact" or key=="barStyle" then arrangeRows(shared.meter) end
                shared.refresh()
                if c.hidden then p:paint() end
                if UI.saved then UI.sync() end
            end
            local b=button(p,x+112,y+1,106,function(_,mouse) changeValue(mouse=="RightButton" and -1 or 1) end)
            b.keepColor=true;b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b.bg=fill(b,.07,.15,.19)
            if choices or lo or key=="columns" then
                b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d) changeValue(d>0 and 1 or -1) end)
            end
            function b:paint()
                local c=isMeter and shared.db.meter or shared.db.hud[keyName]
                local v=c[key]
                if key=="tabEditor" then v="Customize" elseif key=="pins" then v="Open Pins"
                elseif key=="columns" and v==0 then v="Auto"
                elseif key=="saveCombat" then v=shared.db.saveCombat
                elseif key=="overall" then v=shared.db.overall and "Overall" or "Fight"
                elseif key=="efficiency" then v=shared.db.hud.healFX.efficiency
                elseif key=="tips" then v=UI.tips(keyName)
                elseif isMeter and key=="scale" then v=math.floor(v*100+.5) end
                if choices then v=choices[v] end
                if type(v)=="boolean" then
                    if v then self.bg:SetTexture(.04,.21,.18) else self.bg:SetTexture(.065,.086,.117) end
                    caption(self,v and shared.mint.."On" or muted.."Off")
                else caption(self,((key=="color" or key=="accent" or choices==names) and palette[c[key]-1] and palette[c[key]-1][2] or gold)..v..(suffix or "")) end
            end
            p.rows[key]=b
        end
        if inventory then
            option("Layout","view",UI.itemViews)
            option("Order","order",{"Category","Quality","Name","Bag slot","Newest"})
            option("Tabs","grid");option("Columns","columns")
            option("Item size","size",nil,22,64,1," px");option("Spacing","gap",nil,1,10,1," px")
            option("Scale","scale",nil,55,150,5,"%");option("Fit screen","fit")
            option("Background","skin",{"Midnight","Astral","Jade","Graphite","Copper","Harbor","Ruby"})
            option("Accent","accent",names);option("Opacity","opacity",nil,40,100,5,"%")
            option("Item style","itemStyle",UI.itemStyles);option("Quality colors","quality")
            option("Gear level","levels");option("Free space","capacity")
            option("Hide misses","match");option("Empty slots","emptySlots")
            option("Empty art","empty",nil,0,100,4,"%")
            option("Sort on open","autoSort");option("Tooltips","tips");option("Favorites","pins");option("Affix marks","affixMarks")
            option("BoE badge","boe");option("BoE color","boeTint",names)
            option("BoP badge","bop");option("BoP color","bopTint",names)
            option("Bound badge","soul");option("Bound color","soulTint",names)
            option("Badge style","bindStyle",UI.bindStyles)
            option("Position","bindAnchor",UI.bindAnchors)
            option("Badge size","bindSize",nil,8,14,1," px")
            option("AH tab","ahTab");option("AH gear","ahMode",UI.ahModes)
            option("Min quality","ahQuality",UI.ahGrades)
            option("AH pinned","ahPinned");option("Protect BoE","protectBoe")
            option("Item menu","itemMenu");option("Delete action","allowDelete")
            option("Tab bar","tabEditor");option("Tomes","tomeFilter",UI.tomeFilters)
        elseif paper or book or tree then
            local skins={"Midnight","Astral","Jade","Graphite","Copper","Harbor","Ruby"}
            option("Width","width",nil,tree and 560 or paper and 636 or 454,1100,10," px")
            option("Height","height",nil,tree and 420 or paper and 468 or 320,860,10," px")
            option("Scale","scale",nil,55,150,5,"%")
            option("Opacity","opacity",nil,40,100,5,"%")
            option("Background","skin",skins);option("Accent","accent",names)
            option("Text color","ink",names);option("Font","typeface",{"Console","Classic","Narrow"})
            option("Font size","fontSize",nil,10,16,1," px")
            if tree then
                option("View","view",{"Tree","List"})
                option("Details","details");option("Tooltips","tips")
                option("Node size","icon",nil,20,58,2," px")
                option("Zoom","zoom",nil,50,175,5,"%")
                option("List gap","gap",nil,1,12,1," px")
                option("Connections","links");option("Show ranks","ranks")
                if keyName=="talents" then option("Name cards","cards") else option("Node names","labels") end
                option("Dim unspent","dim")
                option("Learned","learnedTint",names);option("Max rank","fullTint",names)
                option("Unspent","emptyTint",names);option("Pinned","pinTint",names)
                option("Link color","linkTint",names)
            elseif paper then
                option("Stats","stats",{"Melee","Spells","Defense","Ranged"})
                option("Color coding","coded");option("Stat icons","statIcons")
                option("Base color","baseTint",names);option("Combat color","combatTint",names)
                option("Show model","model");option("Gear score","gearScore")
                option("Gear size","gearSize",nil,30,58,2," px")
                option("Item levels","levels");option("Durability","durability")
                option("Quality colors","quality");option("Stat color","valueTint",names)
                option("Level color","levelTint",names);option("Row stripes","stripes");option("Tooltips","tips")
            else
                option("View","style",{"Cards","Compact","Icons"})
                option("Columns","columns");option("Spacing","gap",nil,1,12,1," px")
                option("Categories","rail");option("Details","details")
                option("Icon size","iconSize",nil,24,64,2," px")
                option("Sort","order",{"Spellbook","A to Z","Favorites"})
                option("Highest rank","highest");option("Show rank","ranks");option("Passives","passive")
                option("Cooldowns","timers");option("Favorites","stars");option("Row stripes","stripes")
                option("Rank color","rankTint",names);option("Passive color","passiveTint",names)
                option("School label","school");option("Tooltips","tips")
                option("Click to cast","casting");option("Timer bar","progress")
            end
        else
            option("Period","overall");option("Compact rows","compact")
            option("Row limit","maxRows",nil,1,29,1);option("Spell icons","icons");option("Elements","elements")
            option("Total column","amount");option("Rate column","rate");option("Share column","share")
            option("Heal efficiency","efficiency");option("Tooltips","tips")
            option("Show bars","bars");option("Bar color","color",names)
            option("Bar style","barStyle",{"Full row","Underline","Ribbon"})
            option("Bar length","barBasis",{"Top source","Total share"})
            option("Bar opacity","barAlpha",nil,10,100,5,"%")
            option("Panel opacity","opacity",nil,20,100,5,"%")
            option("Scale","scale",nil,50,160,5,"%")
            option("Width","width",nil,320,1000,10," px");option("Height","height",nil,170,800,10," px")
            option("Save to disk","saveCombat")
            option("Reset dungeon","resetDungeon");option("Reset raid","resetRaid")
            option("Reset PvP","resetPvP");option("Reset group","resetGroup");option("Spell details","descriptions")
        end
        function p:paint() for _,b in pairs(self.rows) do b:paint() end end
    end
    p.note:SetText(muted..(UI.saved and "Layout preview. Apply or cancel in the editor." or "Saved live. Click to change, right-click to go back."))
    p:paint();p:Show()
end

shared.copy=copy
shared.keys=keys
shared.snapshot=snapshot
shared.loadView=loadView
shared.defaults=defaults
shared.palette=palette
shared.themes=themes
shared.paint=paint
shared.show=show
shared.clamp=clamp
shared.locked=locked
shared.labels=labels
shared.barSlots=barSlots
shared.barNames=barNames
shared.barKeys=barKeys
shared.customBar=customBar
shared.layoutDefaults=layoutDefaults
shared.cfg=cfg
shared.arrangeBars=arrangeBars
shared.frame=frame
shared.trim=trim
shared.base=base
shared.decorate=decorate
shared.active=active
shared.reskin=reskin
end)
