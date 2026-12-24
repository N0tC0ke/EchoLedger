"""Clean view keeps native sheets unless the user opts in."""
from test_modules import vm

vm.execute("""
local cmd=SlashCmdList.ECHOLEDGERPANEL
local paper,book,tab,talent,bindings
function ToggleCharacter(t)paper=t end
function ToggleSpellBook(t)book=t end
function SetCollectionsJournalShown(open,n)tab=n end
ProjectEbonhold.TalentFrame={Toggle=function() talent=true end}
function GetBindingKey(k)return k end
function GetBindingAction(k)return k end
function GetInventoryItemLink() end
function GetSpellName() end
bindings={}
function SetOverrideBindingClick(f,_,k) bindings[k]=f end
function ClearOverrideBindings(f)
 for k,b in pairs(bindings) do if b==f then bindings[k]=nil end end
end
local function check()
 cmd("character");assert(paper=="PaperDollFrame")
 cmd("skills");assert(paper=="SkillFrame")
 cmd("book");assert(book=="spell")
 cmd("talents");assert(talent)
 cmd("passives");assert(tab==2)
 cmd("echoes");assert(tab==1)
 assert(not bindings.TOGGLETALENTS and not bindings.TOGGLESPELLBOOK and not bindings.TOGGLECHARACTER0)
 assert(bindings.TOGGLEACHIEVEMENT)
end
cmd("clean");check()
cmd("windows custom")
assert(bindings.TOGGLETALENTS and bindings.TOGGLESPELLBOOK and bindings.TOGGLECHARACTER0)
cmd("windows native");cmd("clean");check()
""")
