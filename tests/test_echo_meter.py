from test_modules import vm

vm.execute("""
local m=EchoLedgerMeter
local db=EchoLedgerArchive().meter
local function click(b) b.scripts.OnClick(b,"LeftButton") end
local function find(id)
    for _,r in ipairs(m.rows) do
        if r.data and r.data.name=="Test "..id then return r end
    end
    error("Missing Echo "..id)
end
function GetSpellInfo(id) return "Test "..id,nil,"icon"..id end
local f
function EchoLedgerCurrentFight() return f end
db.overall=true;db.meter.hidden=false;db.meter.amount=false;db.meter.share=false;db.meter.rate=false
click(m.quickReset)
f={start=now,hits=15,procCount=4,roles={},skills={SStrike={"art",600,2,0,spellId=111}},support={},procs={},
   echoes={[21]={21,250,10,2,4,8},[22]={22,100,2,0,0,0},[23]={23,50,5,0,0,5},[24]={24,0,0,0,0,0,3}}}
f.echoes[21].links={Bolt={spellId=112,damage=150,casts=1,auras=3,direct=2},Shock={damage=80,casts=1}}
for i=1,16 do f.roles[i]=0 end
click(m.tabs[7])
assert(m.rendered.allDamage==1000 and m.rendered.total==400)
assert(m.summary.caption:find("40.0%%") and not m.echoHeader.hidden)
local r=find(21)
local oldTip,oldApi=GameTooltip,EbonAPI
local lines,link={},nil
GameTooltip={SetOwner=function() end,IsOwned=function() return false end,Show=function()end,
 SetText=function(_,title) lines={title} end,AddLine=function(_,line) lines[#lines+1]=line end,
 SetHyperlink=function(_,value) link=value end}
EbonAPI={EchoCatalog={Description=function(id,n) return "Echo test "..id.." x"..n end}}
r.scripts.OnEnter(r)
assert(lines[3]=="Echo test 21 x1")
click(m.tabs[1])
local top=m.rows[1]
assert(top.data.spellId==111)
top.scripts.OnEnter(top)
assert(link=="spell:111")
db.meter.descriptions=false;link=nil
top.scripts.OnEnter(top);assert(not link and lines[1]=="Strike")
db.meter.descriptions=true
click(m.tabs[7]);r=find(21)
GameTooltip,EbonAPI=oldTip,oldApi
assert(r.data.triggers==2 and not r.data.estimated and r.value.caption:find("25.0%%"))
assert(r.amount.caption=="250" and not r.amount.hidden and not r.rate.hidden and not r.value.hidden)
assert(find(22).rate.caption:find("~2") and find(23).data.triggers==0)
assert(find(24).rate.caption:find("~3") and find(24).data.n==0)
local function drill(row)
    row.scripts.OnMouseDown(row,"LeftButton");row.scripts.OnMouseUp(row,"LeftButton")
end
drill(r)
assert(m.echoView=="E21" and not m.back.hidden)
assert(m.rows[1].data.spellId==112 and m.rows[1].data.name=="Bolt" and m.rows[1].data.triggers==1 and m.rows[1].value.caption:find("60.0%%"))
assert(m.rows[2].data.name=="Shock" and m.rows[2].data.n==80)
assert(m.rows[3].data.unknown and m.rows[3].data.n==20)
click(m.back)
local d
for _,v in ipairs(frames) do if v.scripts.OnUpdate and v.scripts.OnEvent then d=v end end
f.echoes[24][7]=4;f.procCount=5;now=now+1;d.scripts.OnUpdate(d,.2)
assert(find(24).rate.caption:find("~4"))
f.stop=now;EchoLedgerRecordMeter(f)
f={start=now,hits=1,roles=f.roles,skills={},support={},procs={},echoes={[21]={21,50,1,1,1,0}}}
click(m.tabs[7])
assert(find(21).data.triggers==3 and find(21).data.n==300 and m.rendered.allDamage==1050)
f.echoes[21].links={Bolt={damage=50,casts=1}}
drill(find(21))
assert(m.rows[1].data.n==200 and m.rows[1].data.triggers==2)
click(m.back)
m.tabs[7].scripts.OnClick(m.tabs[7],"RightButton")
assert(find(21).data.triggers==1 and find(21).value.caption:find("100.0%%"))
click(m.quickReset)
f.echoes[21]={21,90,3,2,2,1,links={Bolt={damage=90,casts=2}}};f.hits=3
m:SetWidth(500);click(m.tabs[7])
assert(not m.wrapTabs and m.tabs[7].tabX+m.tabs[7].tabWidth<=m.w-28)
assert(find(21).data.n==40 and find(21).data.triggers==1)
drill(find(21))
assert(m.rows[1].data.n==40 and m.rows[1].data.triggers==1)
click(m.tabs[1])
assert(m.echoHeader.hidden and m.rows[1].amount.hidden and m.rows[1].rate.hidden)
""")
