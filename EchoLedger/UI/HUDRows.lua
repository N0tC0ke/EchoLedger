EchoLedgerModule("HUDRows", function(UI,shared)
local palette=shared.palette
local show=shared.show
local locked=shared.locked
local barNames=shared.barNames
local cfg=shared.cfg
local arrangeBars=shared.arrangeBars
local decorate=shared.decorate
local secure=shared.secure
local actionLayout=shared.actionLayout
local actionUpdate=shared.actionUpdate
local report=shared.report

local function buildRow(key,f,c)
    f.cfg=c
    actionLayout(key)
    decorate(f,c)
    f.bg:SetTexture(.025,.038,.06,UI.minimal(c) and 0 or c.shade/100)
    local a=palette[c.accent-1] or palette[shared.db.hud.accent]
    for _,edge in ipairs(f.trim) do
        edge:SetTexture(a[3],a[4],a[5],.64)
        show(edge,c.stroke and not UI.minimal(c))
    end
    if not c.hidden then
        f:Show()
        actionUpdate(f,GetTime())
        if f.IsShown and not f:IsShown() then error("row hidden") end
        local p=secure[key]
        if not (locked() or UI.saved or UI.unlocked) and (not p or not p.committed or (p.IsShown and not p:IsShown())) then
            error("click layer unavailable")
        end
    end
end
local function applyBars()
    if UI.clearClassKeys then UI.clearClassKeys() end
    UI.keyVersion=(UI.keyVersion or 0)+1
    UI.claimedKeys={}
    for n=1,6 do
        local c=cfg("bar"..n)
        if not c.hidden then
            for i,k in pairs(c.bindings) do if i<=c.count then UI.claimedKeys[k]=true end end
        end
    end
    local previews=arrangeBars()
    if not (UI.saved or UI.unlocked) and not locked() and ClearOverrideBindings then
        for key,panel in pairs(secure) do
            if key:match("^totem") or panel.bound then ClearOverrideBindings(panel);panel.bound=nil end
        end
    end
    UI.barFallback={}
    for i=1,6 do
        local key="bar"..i
        local f,c=UI.widgets[key],previews[i] or UI.previewCfg(cfg(key))
        local ok,err=pcall(buildRow,key,f,c)
        if not ok then
            UI.barFallback[i]=true
            report(barNames[i].." bar",err)
        end
    end
    if not locked() and not (UI.saved or UI.unlocked) then
        for i=1,6 do
            local key="bar"..i
            if UI.barFallback[i] then
                local f,p=UI.widgets[key],secure[key]
                f:Hide()
                if p then
                    p:Hide();p.committed=false
                    if p.bound and ClearOverrideBindings then ClearOverrideBindings(p);p.bound=nil end
                end
            end
        end
    end
end

shared.applyBars=applyBars
end)
