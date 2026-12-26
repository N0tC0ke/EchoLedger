EchoLedgerModule("PresetsAndHome", function(UI,shared)
local gold=shared.gold
local muted=shared.muted
local say=shared.say
local rect=shared.rect
local fill=shared.fill
local caption=shared.caption
local copy=shared.copy
local snapshot=shared.snapshot
local palette=shared.palette
local show=shared.show
local clamp=shared.clamp
local layoutDefaults=shared.layoutDefaults
local nativeGroups=shared.nativeGroups
local valid=shared.valid
local restore=shared.restore
local fixed=shared.fixed
local control=shared.control

-- Named snapshots use the same per-character transaction as the editor.
-- No combat logs, bag contents, or preset libraries enter a snapshot.
do
local styles={
    {"Astral",4,2,4,42,1,1},
    {"Glacier",2,1,1,36,1,1},
    {"Ember",3,4,3,44,1,3},
    {"Jade",1,3,2,38,2,2},
    {"Minimal",6,4,1,30,1,4}
}
local scopes={"Full layout","Inventory","Menu","Action bars","Totems","Cooldowns","Units","Timers","Meter","Character","Chat","Quests","XP and rep","Style","Original UI","Minimap","Torment","Groups","Nameplates"}
local fields={
    Groups={"party","raid","group"},Nameplates={"nameplates","enemyIcons","rankHealth","debuffPriority"},
    Minimap={"map"},Torment={"run"},
    Inventory={"inventory"},Menu={"shortcuts"},Cooldowns={"cooldownFx","cleanTimers"},
    ["Action bars"]={"deck","bar1","bar2","bar3","bar4","bar5","bar6","edgeSnap","barGap","barsOnly"},
    Totems={"rack","totem1","totem2","totem3","totem4","totem5","totem6"},
    Units={"player","target","focus","pet","life","classHUD","petCommands","formCommands","low","healthTint","powerTint","vitalFX","healFX"},
    Timers={"alerts","plates","watch","warning","filter","animations","flashTime","pulseSpeed","sound","auraStyle","buffPriority","debuffPriority"},
    Character={"order","hiddenStats"},Chat={"chat"},Quests={"quests"},["XP and rep"]={"progress"},
    Style={"buttonText","grade","saturation","brightness","contrast","red","green","blue","accent","font","size","texture","opacity","edge","minimal","snap","grid","surfaces"},
    ["Original UI"]={"original","replace","barsOnly","nativeMoves"}
}
function UI.preserveActions(h)
    h.classKeys=copy(shared.db.hud.classKeys or {})
    -- Visual presets should not rebind the player's extra keys.
    h.watch=copy(shared.db.hud.watch)
    for n=1,6 do
        h.deck["bar"..n].scripts=copy(shared.db.hud.deck["bar"..n].scripts or {})
        h["bar"..n].scripts=copy(shared.db.hud["bar"..n].scripts or {})
        h.deck["bar"..n].swapSource=copy(shared.db.hud.deck["bar"..n].swapSource or {})
        h["bar"..n].swapSource=copy(shared.db.hud["bar"..n].swapSource or {})
        h.deck["bar"..n].bindings=copy(shared.db.hud.deck["bar"..n].bindings)
        h["bar"..n].bindings=copy(shared.db.hud["bar"..n].bindings)
        h["totem"..n]=copy(shared.db.hud["totem"..n])
    end
end
local function builtIn(i)
    local s=styles[i]
    local v=layoutDefaults()
    local h=v.hud
    h.replace=true
    for _,g in ipairs(nativeGroups) do h.original[g[1]]=true end
    h.accent=s[2];h.texture=i==5 and 1 or 2;h.minimal=i==5
    for _,pair in pairs(h.vitalFX) do
        pair[1]=UI.makeVital(({4,5,6,2,8})[i])
        pair[2]=UI.makeVital(({5,2,3,7,8})[i])
    end
    h.auraStyle.style=({2,1,2,3,4})[i]
    for key in pairs(h.surfaces) do
        local c=UI.surfaceConfig(({3,2,5,4,9})[i])
        if key~="player" and key~="stats" then c.motion=1 end
        h.surfaces[key]=c
    end
    h.opacity=i==5 and 78 or 94
    h.cooldownFx.color=s[2];h.cooldownFx.curve=s[7]
    h.inventory.skin=s[3];h.inventory.accent=s[2]+1
    h.inventory.size=s[5];h.inventory.view=s[6];h.inventory.levels=i~=5
    h.inventory.width=i==4 and 588 or i==5 and 414 or 520
    h.inventory.height=i==5 and 392 or 510
    h.inventory.gap=i==5 and 1 or 3
    h.chat.enabled=true;h.chat.theme=s[4];h.chat.accent=s[2];h.chat.alpha=i==5 and 42 or 75
    h.shortcuts.style=3;h.shortcuts.accent=s[2]+1
    h.player.color=s[2];h.player.portrait=i~=5;h.target.portrait=i~=5
    h.player.y=.62;h.target.y=.62;h.alerts.hidden=false;h.alerts.y=.72
    h.quests.titleColor=s[2];h.quests.bg=i==5 and 55 or 88
    v.meter.color=s[2];v.meter.x=.14;v.meter.y=.02;v.meter.height=i==5 and 155 or 230
    v.stats.x=.14;v.stats.y=i==5 and .26 or .35;v.stats.layout=i==5 and 4 or 1
    for n=1,5 do
        h.deck["bar"..n].accent=s[2]+1
        h.deck["bar"..n].hidden=false
    end
    h.tooltips=copy(shared.db.hud.tooltips)
    UI.preserveActions(h)
    return v
end
local function loadPreset(source)
    local scope=scopes[UI.scope]
    if scope=="Full layout" then restore(source);return end
    local v=snapshot(shared.db)
    if scope=="Meter" then v.meter=copy(source.meter);v.mode=source.mode;v.overall=source.overall end
    if scope=="Character" then v.stats=copy(source.stats);v.page=source.page end
    for _,k in ipairs(fields[scope] or {}) do v.hud[k]=copy(source.hud[k]) end
    if scope=="Timers" and source.hud.tooltips then v.hud.tooltips.buffs=source.hud.tooltips.buffs end
    for _,entry in ipairs(UI.lookTargets) do
        if entry[3]==scope and source.hud.surfaces then
            v.hud.surfaces[entry[1]]=copy(source.hud.surfaces[entry[1]])
            local tips=source.hud.tooltips
            if tips and tips[entry[1]]~=nil then v.hud.tooltips[entry[1]]=tips[entry[1]] end
        end
    end
    restore(v)
end
local function enterName(index)
    local input=shared.edit.presetName
    local at=index and 8 or 4
    local button=shared.edit.rows[at].value
    shared.edit.list:reveal(at)
    input:ClearAllPoints();input:SetPoint("CENTER",button,"CENTER")
    input:SetFrameLevel(button:GetFrameLevel()+5)
    input.rename=index
    input:SetText(index and UI.presets[index].name or "")
    input:Show();input:SetFocus();input:HighlightText()
    shared.edit.note:SetText(shared.mint.."Type a name and press Enter. Esc cancels.")
end
function UI.saveName(input)
    if not valid() then return end
    local name=(input:GetText() or ""):match("^%s*(.-)%s*$")
    if name=="" or name:find("[|%c]") then shared.edit.note:SetText(gold.."Enter a name without formatting codes.");return end
    for i,p in ipairs(UI.presets) do
        if i~=input.rename and p.name:lower()==name:lower() then shared.edit.note:SetText(gold.."Name already in use.");return end
    end
    if input.rename then UI.presets[input.rename].name=name;UI.presetIndex=input.rename
    else
        table.insert(UI.presets,{name=name,layout=snapshot(shared.db)})
        UI.presetIndex=#UI.presets
    end
    shared.render()
end
function UI.presetRows(item,items)
    local presets=UI.presets
    local index=clamp(UI.presetIndex or 1,1,math.max(1,#presets))
    local current=presets[index]
    local function confirm(action,fn)
        if UI.confirmPreset==action and GetTime()<UI.confirmUntil then
            UI.confirmPreset=nil;fn();shared.render()
        else
            UI.confirmPreset=action;UI.confirmUntil=GetTime()+4
            shared.edit.note:SetText(gold.."Click again to "..action.." "..current.name..".")
        end
    end
    item("Load scope",scopes[UI.scope],function(d) UI.scope=(UI.scope-1+d)%#scopes+1;shared.render() end,"Choose the whole HUD or a single group.")
    UI.choice(items,scopes,UI.scope)
    item("Built-in style",styles[UI.styleIndex][1],function(d) UI.styleIndex=(UI.styleIndex-1+d)%#styles+1;shared.render() end)
    UI.choice(items,styles,UI.styleIndex,1)
    item("Try style","Preview",function() loadPreset(builtIn(UI.styleIndex)) end,"Apply only the selected scope to your draft.",true)
    item("New preset","Save as",function() enterName() end,"Capture every panel in the current draft. Press Enter to name it.",true)
    item("Saved presets",current and current.name or "None yet",function(d)
        if current then UI.presetIndex=(index-1+d)%#presets+1;shared.render() end
    end,current and current.name or "Use Save as to create a preset.")
    UI.choice(items,presets,index,"name")
    if current then
        item("Load preset","Preview",function() loadPreset(current.layout) end,"Load the selected scope from "..current.name,true)
        item("Update preset","Overwrite",function() confirm("overwrite",function() current.layout=snapshot(shared.db) end) end,"Replace the entire saved snapshot.",true)
        item("Preset name","Rename",function() enterName(index) end,"Rename this preset.",true)
        item("Remove preset","Delete",function() confirm("delete",function()
            table.remove(presets,index);UI.presetIndex=math.max(1,index-1)
        end) end,"Click twice to remove from this character.",true)
    end
    item("Before editing","Restore",function() restore(UI.saved) end,"Revert layout preview while keeping preset edits.",true)
end
end
UI.modules={
    {"Appearance","Style","Colors","Vitals","Presets","Profiles","Docking","Themes","Motion"},
    {"Units","Player","Target","Focus","Pet","Party & raid","Nameplates","Clean panels","Class tools","Life bar"},
    {"Combat","Meter","Character","Stat order","Timers","Watch list","Debuffs"},
    {"Controls","Class UI","Action bars","Cooldowns","Totems","Pet actions","Forms","Bags & menu","Inventory"},
    {"World","Minimap","Quests","XP and rep","Torment","Dungeons"},
    {"Interface","Chat","Buffs","Original UI","Performance","HUD tools","Astral","Experimental"}
}
function UI.buildHome()
    shared.edit.home=CreateFrame("Frame",nil,shared.edit);local home=shared.edit.home
    home:SetSize(652,408);home:SetPoint("TOPLEFT",14,-48)
    shared.edit.main=control(shared.edit,14,48,96,"Home",function() shared.section="Home";UI.scrollRequest=0;shared.render() end,"Show all modules")
    shared.edit.searchButton=control(shared.edit,114,48,50,"Find",function()
        shared.section="Home";UI.scrollRequest=0;shared.render();home.search:SetFocus()
    end,"Search modules")
    shared.edit.groups={};home.cards={};home.links={}
    -- Draw small line icons once. Reuse the profile accent when it changes.
    local categories={
        {"Colors, themes, profiles", {0,3,18,2},{4,1,4,6},{0,13,18,2},{11,11,4,6}},
        {"Player, targets, party", {6,0,6,6},{1,9,16,3},{1,12,3,5},{14,12,3,5}},
        {"Meter, stats, timers", {0,11,4,7},{7,6,4,12},{14,0,4,18}},
        {"Hotbars, bags, skills", {0,0,7,7},{11,0,7,7},{0,11,7,7},{11,11,7,7}},
        {"Map, quests, dungeons", {8,0,2,6},{8,12,2,6},{0,8,6,2},{12,8,6,2},{7,7,4,4}},
        {"Chat, buffs, native HUD", {0,1,18,2},{0,8,18,2},{0,15,12,2}}
    }
    for i,group in ipairs(UI.modules) do
        local function enter() UI.openPage(group[2]) end
        local b=control(shared.edit,14,0,150,group[1],enter);shared.edit.groups[i]=b
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",6,0);b.label:SetWidth(138);b.label:SetJustifyH("LEFT")
        local data=categories[i]
        local card=control(home,(i-1)%2*332,44+math.floor((i-1)/2)*88,320,"",enter,group[1])
        card:SetHeight(80);home.cards[i]=card
        UI.chrome(card.bg,"row")
        card.label:ClearAllPoints();card.label:SetPoint("TOPLEFT",55,-19);card.label:SetWidth(163);card.label:SetJustifyH("LEFT")
        fixed(card,55,42,248,muted..data[1])
        fixed(card,285,29,18,muted..">","CENTER")
        card.icon={}
        for j=2,#data do
            local r=data[j]
            local t=rect(card,19+r[1],30+r[2],r[3],r[4],1,1,1)
            t:SetDrawLayer("ARTWORK");card.icon[j-1]=t
        end
    end
    home.quick=fixed(home,1,314,200,muted.."QUICK ACCESS")
    home.themes=control(home,162,309,160,"Themes",function() UI.openPage("Themes") end,"Preview ten experimental HUD themes")
    home.astral=control(home,328,309,150,"Astral guide",function() UI.openAstral() end)
    home.astralSettings=control(home,484,309,166,"Astral settings",function() UI.openPage("Astral") end)
    for i,name in ipairs({"Action bars","Inventory","Meter","Player","Quests","Chat","Dungeons","Presets","Performance","Docking","Class UI","HUD tools"}) do
        local link=control(home,(i-1)%6*109,338+math.floor((i-1)/6)*37,106,name,function() UI.openPage(name) end)
        link:SetHeight(32);link.label:ClearAllPoints();link.label:SetPoint("CENTER")
        UI.chrome(link.bg,"control");link.quiet=true;home.links[name]=link
    end
    home.tools=control(home,338,0,156,"Apply + Toolbelt",function()
        if not valid() then return end
        if not ProjectEbonholdToolbeltMenu then say("Toolbelt unavailable.");return end
        shared.close(true);UI.tools()
    end,"Apply settings and open Toolbelt. Drag an unlocked utility onto your bar.")
    home.party=control(home,500,0,152,"Apply + Group",function()
        if not valid() then return end
        shared.close(true);UI.groupOpen=false;UI.toggleGroup()
    end,"Apply settings and open the live group menu.")
    home.tools:SetHeight(28);home.party:SetHeight(28)
    for _,b in ipairs({home.tools,home.party}) do b.label:ClearAllPoints();b.label:SetPoint("CENTER") end
    local keywords={
        Astral="field guide portal tracking waypoints farm tome wishlist impact survival revive affix guard anvil engraving upgrade specs talents preview diagnostics",
        Experimental="snow rain weather density falling particles precipitation winter",
        ["HUD tools"]="native wow ui hide remove blizzard restore hud hudcheck stock beta switch all elements",
        ["Class UI"]="class presets preview quick bind skills powers warrior paladin hunter rogue priest death knight shaman mage warlock druid",
        Performance="memory lag diagnostics stutter fps ping slowdown addons",
        Quests="quest objectives numbers count color gradient compact targets",
        Docking="dock stick link attach snap edge magnet move anchors group drag",
        Dungeons="dungeon finder lfd lfg queue group instance raid lockouts roles torment",
        Vitals="health healing heals floating numbers hp life mana power energy resource bars animations player enemy target",
        Player="self hp life mana energy resource bars height health text",
        ["Life bar"]="vertical inverted horizontal upside down reverse player health hp mana shield gap totems",
        Pet="companion hunter ghoul demon pet happiness health",
        ["Pet actions"]="pet bar companion controls commands autocast",
        Forms="druid warrior stance presence aura stealth shapeshift",
        ["Class tools"]="runes combo points energy shards pet class resource",
        Target="enemy hp health life mana resource bars height numbers",
        Nameplates="npc enemy enemies boss mob hp health mana power bars aggro cast next kill rank icons badges add adds trash rare elite overlevel",
        Meter="dps hps damage healing threat procs reset",Character="stats attributes",
        Chat="world whisper channel text messages",Inventory="bags sort favorites pinned",
        ["Bags & menu"]="buttons backpack shortcuts",["Party & raid"]="friends group invite roster leave",
        Torment="soul ash shards gold currency",["XP and rep"]="experience reputation level",
        ["Action bars"]="hotbar spells skills buttons keybind hotkeys bindings",Buffs="auras debuffs icons player",
        Debuffs="enemy target auras buffs weakness debuff priority frostbrand prio",Minimap="map zone map world atlas combat coordinates calendar mail messages tracking icons zoom buttons",Presets="save load layout",
        Profiles="character copy",Cooldowns="animation timers",["Original UI"]="hide blizzard native"
    }
    local search=CreateFrame("EditBox",nil,home);home.search=search
    search:SetSize(298,28);search:SetPoint("TOPLEFT",0,0)
    search:SetAutoFocus(false);search:SetMaxLetters(42);search:SetFontObject(GameFontHighlight)
    search:SetTextInsets(10,6,0,0);UI.chromeFill(search,"field")
    local hint=fixed(search,9,5,275,muted.."Search modules or terms")
    local empty=fixed(home,0,57,652,muted.."No matches. Try a shorter search.","CENTER")
    local results={}
    home.results=results
    local function clear() search:SetText("");search:ClearFocus() end
    local function open(b)
        if not b.target then return end
        local target=b.target
        clear();if target=="Buff priority" then UI.openPriority(true) elseif target=="Debuff priority" then UI.openPriority() else UI.openPage(target) end
    end
    local total=0
    for _,group in ipairs(UI.modules) do total=total+#group-1 end
    local step=math.min(31,math.floor(364/math.ceil(total/3)))
    for i=1,total do
        local b=control(home,(i-1)%3*219,41+math.floor((i-1)/3)*step,214,"",open)
        b:SetHeight(step-1);b.label:ClearAllPoints();b.label:SetPoint("CENTER")
        results[i]=b
    end
    local function filter()
        local q=(search:GetText() or ""):lower():match("^%s*(.-)%s*$")
        local idle=q==""
        show(hint,idle);show(home.quick,idle);show(home.themes,idle);show(home.astral,idle);show(home.astralSettings,idle)
        for _,b in pairs(home.links) do show(b,idle) end
        local matches={}
        if q:find("prio",1,true) or q:find("frostbrand",1,true) then
            matches[1]={name="Debuff priority",score=0,group="Enemy effects"}
            matches[2]={name="Buff priority",score=q:find("buff",1,true) and not q:find("debuff",1,true) and -1 or 1,group="Player effects"}
        end
        for i,g in ipairs(UI.modules) do
            show(home.cards[i],idle)
            if not idle then
                for j=2,#g do
                    local name=g[j]
                    local haystack=(name.." "..g[1].." "..(keywords[name] or "")):lower()
                    local match=true
                    for word in q:gmatch("%S+") do if not haystack:find(word,1,true) then match=false;break end end
                    if match then
                        local score=name:lower()==q and 1 or name:lower():find(q,1,true) and 2 or 3
                        matches[#matches+1]={name=name,score=score,group=g[1]}
                    end
                end
            end
        end
        table.sort(matches,function(a,b)
            if a.score~=b.score then return a.score<b.score end
            return a.name<b.name
        end)
        local n=math.min(#results,#matches)
        for i=1,n do
            local b,m=results[i],matches[i]
            b.target=m.name;caption(b,m.name,m.group.." / "..m.name);b:Show()
            UI.chrome(b.bg,i==1 and "selected" or "control")
        end
        show(empty,not idle and n==0)
        for i=n+1,#results do results[i].target=nil;results[i]:Hide() end
    end
    control(home,301,3,28,"X",function() clear();filter() end,"Clear search")
    search:SetScript("OnTextChanged",filter)
    search:SetScript("OnEnterPressed",function() open(results[1]) end)
    search:SetScript("OnEscapePressed",function() clear();filter() end)
    home:SetScript("OnHide",function() clear();filter() end)
    home.filter=filter
    filter()
end
function UI.renderHome()
    local current=shared.section=="Looks" and UI.lookBack or shared.section
    local y=78
    local home=shared.section=="Home"
    show(shared.edit.home,home);show(shared.edit.main,not home);show(shared.edit.searchButton,not home)
    show(shared.edit.heading,not home);show(shared.edit.note,not home);show(shared.edit.status,not home)
    local a=palette[shared.db.hud.accent]
    local tr,tg,tb=UI.skinAccent(a)
    shared.edit.line:SetTexture(tr,tg,tb,1)
    local free=shared.db.hud.freePlacement
    caption(shared.edit.autoAlign,free and muted.."Auto-align  Off" or shared.mint.."Auto-align  On","Snap on drop","Grid or nearby edge. Alt bypasses snapping.")
    UI.chrome(shared.edit.autoAlign.bg,free and "control" or "selected")
    caption(shared.edit.main,shared.mint.."Home","Show all modules")
    for _,b in pairs(shared.edit.nav) do b:Hide() end
    for i,g in ipairs(UI.modules) do
        local selected=false
        for n=2,#g do if current==g[n] then selected=true end end
        local group=shared.edit.groups[i]
        show(group,not home)
        group:ClearAllPoints();group:SetPoint("TOPLEFT",14,-y);group:SetHeight(24)
        UI.chrome(group.bg,selected and "selected" or "control")
        caption(group,(selected and shared.mint or "")..g[1],g[1])
        y=y+26
        local card=shared.edit.home.cards[i]
        if home then
            caption(card,"|cffe3eff9"..g[1],g[1])
            for _,part in ipairs(card.icon) do part:SetTexture(tr,tg,tb,1) end
        end
        if selected then
            for n=2,#g do
                local b=shared.edit.nav[g[n]]
                if b then
                    b:ClearAllPoints();b:SetPoint("TOPLEFT",16,-y);b:SetHeight(22);b:Show()
                    y=y+24
                end
            end
            y=y+2
        end
    end
end

end)
