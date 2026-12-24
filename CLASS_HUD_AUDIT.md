# Class HUD coverage

The local client contains 3,664 distinct class and spell ID pairs with matching class masks in SkillLineAbility. This includes shared abilities, separate ranks, and passive records. The audit compares these against Spell.dbc and the localized names used by the default watch list and class buff row. It does not establish which spells a particular character has learned.

| Class | Masked IDs | Missing spell records | Class display and example tracked effects |
|---|---:|---:|---|
| Warrior | 328 | 1 | Rage, stances, Slam!, Taste for Blood |
| Paladin | 417 | 0 | Mana, available aura buttons, Divine Plea, Holy Shield |
| Hunter | 330 | 2 | Mana, pet health, focus, happiness, aspects, Rapid Fire |
| Rogue | 280 | 2 | Energy, combo points, Stealth, Slice and Dice |
| Priest | 404 | 0 | Mana, Shadowform, Power Word Shield, Renew |
| Death Knight | 121 | 0 | Runic power, six rune cooldowns, Killing Machine, Freezing Fog |
| Shaman | 412 | 8 | Mana, totem rack and Calls, Maelstrom Weapon, shields |
| Mage | 538 | 0 | Mana, Hot Streak, Fingers of Frost, Missile Barrage |
| Warlock | 397 | 0 | Mana, shard count, pet commands, Molten Core, Decimation |
| Druid | 437 | 1 | Form power, forms, combo points, Eclipse, Clearcasting |

## What remains native or conditional

- The main buff and debuff area uses restyled native controls to retain aura cancellation. The additional class buff row uses EchoLedger frames. Its six slots show the first matching beneficial effects in client order. An unlisted skill can still use the shared timer, action bar, cast bar or aura display. An effect absent from UnitBuff cannot appear in the class buff row.
- Forms, auras, stances, pets and totem sets depend on their client APIs. The pet and stance bars stay native if secure replacement buttons cannot be built. Vehicle and possession controls have no dedicated replacement. The class buff row does not reproduce selection menus for every seal, aspect, poison or weapon imbue.
- The client spell table did not contain 14 referenced IDs. Warrior 30029, Hunter 14296 and 35103, Rogue 58428 and 75460, Shaman 29203, 30803 through 30807, 30810 and 30811, and Druid 68484. None of the default watch or class buff IDs were missing. These references alone do not prove a missing player skill.
- The audit excludes zero class masks, server-only effects absent from the tables, and spells available only through a particular character's loadout. Class tests simulate the API for each class. They cannot verify every live skill or protected click.

Run `python tools/audit_class_hud.py` with `EBONHOLD_DIR` set to the game directory to regenerate `dist/class-skills.csv`. Filter by class, default watch, or class buff preset. The Origin column identifies additional HUD defaults outside that class mask.
