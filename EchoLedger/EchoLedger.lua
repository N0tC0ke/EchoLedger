-- Read learned ranks, never the separate preview-rank field.
local function scan(talentsOnly)
    local _, class = UnitClass("player")
    local t, p, numT, numP, frames, unread = {}, {}, 0, 0, 0, 0
    local group = GetActiveTalentGroup and GetActiveTalentGroup() or 1
    if GetNumTalentTabs() ~= 3 then error("Open your talents and try again.") end
    for tab=1,3 do
        local tree, _, points = GetTalentTabInfo(tab, false, false, group)
        local found = 0
        local count = GetNumTalents(tab)
        if not count or count == 0 then error("Talent data is not ready.") end
        for i=1,count do
            local name, _, row, col, rank, max = GetTalentInfo(tab, i, false, false, group)
            if not rank then error("Incomplete talent data.") end
            if rank > 0 then
                local link = GetTalentLink and GetTalentLink(tab,i,false,false,group) or ""
                local id = tonumber((link or ""):match("talent:(%d+)")) or EchoLedgerPositions[tree..":"..row..":"..col]
                local def = EchoLedgerTalents[id]
                if not def or def[1]~=class or row~=def[2] or col~=def[3] or max~=def[4] or rank>max or t[id] then
                    error("Talent catalog mismatch for "..tostring(name))
                end
                found=found+rank
                numT=numT+rank
                t[id]=rank
            end
        end
        if type(points)=="number" and found~=points then error("Apply or cancel pending talent changes first.") end
    end
    if talentsOnly then return class,t,group end
    for id,limit in pairs(EchoLedgerNodes) do
        local f=_G["skillTreeNode"..id]
        if f then
            frames=frames+1
            local rank
            if f.state=="locked" then rank=0
            elseif f.stackBadge and f.stackBadge.count and f.stackBadge:IsShown() then
                rank=tonumber(f.stackBadge.count:GetText())
            elseif f.rankText and f.rankText.GetText then
                rank=tonumber(((f.rankText:GetText() or ""):match("^(%d+)")))
            end
            if rank==nil and f.state=="active" and limit==1 then rank=1 end
            if rank and rank>=0 and rank<=limit and rank%1==0 then
                if rank>0 then p[id]=rank;numP=numP+1 end
            else unread=unread+1 end
        end
    end
    local function pack(map)
        local out={}
        for id,r in pairs(map) do out[#out+1]=id..":"..r end
        table.sort(out)
        return table.concat(out,",")
    end
    local data=table.concat({"EL1",class,UnitLevel("player"),pack(t),pack(p),frames,unread,"END"},"|")
    EchoLedgerSnapshot=data
    DEFAULT_CHAT_FRAME:AddMessage("Echo Ledger • "..numT.." talent points, "..numP.." ranked passives. "..frames.." node frames, "..unread.." unread. Type /reload to save.")
    if numP==0 then DEFAULT_CHAT_FRAME:AddMessage("No passive ranks detected. Open the Soul Ash tree and run /echosync again.") end
end
EchoLedgerReadTalents=function() return scan(true) end
SLASH_ECHOLEDGERSYNC1="/echosync"
SlashCmdList.ECHOLEDGERSYNC=function()
    local ok,err=pcall(scan)
    if not ok then DEFAULT_CHAT_FRAME:AddMessage("Echo Ledger • "..tostring(err)) end
end
