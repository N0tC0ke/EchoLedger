# Echo Ledger 2.2.0 — Astral Atlas

**Download [EchoLedger.zip](https://github.com/N0tC0ke/EchoLedger/releases/download/v2.2.0/EchoLedger.zip)** for Project Ebonhold. Exit WoW, extract the `EchoLedger` folder into `Interface\AddOns`, then restart the client. Keep your saved settings and any optional fonts. A full restart loads the new modules and textures.

## Maps and boss guidance

- Press **M** or click the minimap to open the atlas. Scroll to zoom at your pointer. Shift-click to drop a pin and right-click to clear it.
- Search for flight masters, waystones, dungeon entrances, bosses and NPCs you've seen. Pick a result for directions.
- Follow dungeon and raid routes on both maps. Confirmed kills clear the arrow, hide the boss marker and cross out the tracker row. You can still hover for loot. With automatic guidance enabled, Ledger looks for the next living boss.
- Toggle flight masters and instance entrances separately. Dalaran's Violet Hold marker stays on the city floor.

Some raid rooms are estimates. Outdoor breadcrumbs show a bearing and can point through obstacles.

## Astral and HUD customization

- Open **`/ledger astral`** for portal tracking, tome sources, Echo comparisons, wishlist progress, survival counters and anvil costs. Available data depends on the server's EbonAPI services.
- Try ten themes with adjustable animations, live previews and an option to restore your original styling.
- Give priority buffs and debuffs individual sizes, colors, glows and timers. Search live effects, recent sightings and your spellbook.
- Customize enemy rank icons and health colors. Hover a meter skill to inspect its spell description and recorded totals.

## Inventory, combat and performance

- Customize the inventory tab bar and filter Echo tomes by discovery status. Right-click uses, equips, opens or sells items. Middle-click opens item options when available.
- Edit all three shaman Calls with a compact totem picker. Queue layout and totem changes during combat for application afterward.
- Reduced repeated inventory, meter and nameplate work. Added regression checks for frame reuse, theme animations, navigation and combat updates.
- Included the modular HUD, contributor documentation and optional weather controls from 2.1.1 and 2.1.2. Weather controls cannot suppress every server event.

[Source code for v2.2.0](https://github.com/N0tC0ke/EchoLedger/tree/v2.2.0) · [Full change history](https://github.com/N0tC0ke/EchoLedger/compare/v2.1.0...v2.2.0)

# Echo Ledger 2.1.2

- Restored native right-click to use, equip, open and sell items. Middle-click opens favorites and deletion outside combat and trading windows. Merchant protection still applies.
- Added Interface > Experimental and `/ledger snow off` and `/ledger snow on`. This changes normal weather density for snow and rain. Server event snowfall can remain visible at zero. No client texture patch is included.
- Added checks for inventory click handling, weather settings, rejected changes and restoration after logout.

# Echo Ledger 2.1.1

- Split Layout.lua into 34 modules. Keep the entire EchoLedger/UI folder and fully restart WoW after upgrading. Existing saved settings and fight formats are unchanged.
- Added manifest-based tests, module dependency checks and tested ZIP builds on pushes and pull requests.
- Added a customization prompt, architecture diagrams, API reference and contribution guide.

# Echo Ledger 2.1.0

**Echo Ledger 2.1.0** for Project Ebonhold · WoW 3.3.5a · Interface 30300 · C0ke

**Upgrading from v2.0.0?** Combat history is now session-only by default. To resume your existing archive and save future fights, open the meter cog and turn on **Save to disk** outside combat. Switching modes keeps the two histories separate. Temporary fights expire at reload or logout. Layouts, favorites and settings still save normally.

## Inventory and selling

- See **BoE**, **BoP** and **SB** on individual items. Each badge has its own visibility and color. Choose labels, letters or dots and adjust size and placement. Search for `boe`, `bop` or `soulbound`.
- Binding checks follow each bag slot, even when two copies have identical links. When the client only reports Soulbound, the badge shows SB. Moving an item or opening a merchant refreshes the check.
- The **AH** tab shows potential auction gear. Filter by unbound gear or BoE only, choose a minimum quality and optionally include favorites. The server decides final eligibility.
- **Protect BoE** starts on and works independently of badge visibility. It blocks merchant clicks through Ledger bags. It cannot cover other addons, macros or native bags.
- Right-click an item outside combat and trading windows to favorite or unfavorite all matching copies, use the item or delete a stack. Favorites follow the exact item ID, including future pickups. Other food and items in the same category stay separate.
- Favorites cannot be deleted from the item menu. Deleting a stack requires confirmation and a fresh slot check. Changing the item cancels the action. Hide Delete or disable the menu in Inventory settings. At merchants, right-click still sells unprotected items.

## Combat reports

- Open **Report** or `/ledger report` to graph damage, effective healing, damage taken and procs. Compare the timeline with **By stage**. The bright bar marks the peak, the white line marks the average and gold identifies bosses in stage view.
- Hover for interval totals or click a bar to draft a summary in chat. You decide when to send it.
- Timelines start at one-second resolution and combine intervals as fights grow. Each chart uses at most 60 columns. Older reports without samples and reports with unusable timing metadata fall back to stage bars.
- Reports show **Session** or **Saved** so you can see which history you are browsing.

## Party DPS and meter settings

- A DPS column beside party frames shows each member’s observed damage rate. Gold highlights the highest rate. Hover a member for damage and DPS. In **Party & raid → Party**, change the column width, hide it or keep the last fight visible.
- Damage includes recognized pets and summons, subtracts overkill and follows the character when party slots change. Fixed lost credit for pre-pull totems on roster refresh. Numbers cover your combat window and depend on combat log range.
- The meter cog and **Combat → Meter** offer independent resets for entering dungeons, raids, battlegrounds or arenas, and joining a group. All reset options start off. Repeated zone notifications and roster changes within a group leave the meter alone. Resets preserve reports.
- Session mode keeps the latest 30 reports in memory without appending fight records or proc totals to disk. The save preference stays outside visual presets.

## Testing

68 automated test files passed, including local client checks. Simulations covered 36,000 hits in an hour, 300 graph switches, 240 randomized encounters, 150 session-only fights, interrupted deletion, duplicate item links, pet ownership and automatic resets. Live gameplay testing is still pending.

## Installation

Download **EchoLedger-v2.1.0.zip** from Assets. Close WoW, extract the EchoLedger folder into `Interface\AddOns` and restart. Keep your SavedVariables and any optional local fonts. Leave ProjectEbonhold and EbonAPI enabled.

[Compare with v2.0.0](https://github.com/N0tC0ke/EchoLedger/compare/v2.0.0...v2.1.0)

**ZIP SHA-256** · `cd77bda7a588aa1cd28b3fd81a1fb44ab214976637ff829414819485b7ded3f7`

---

# Echo Ledger 2.0.0

**Echo Ledger 2.0.0** for Project Ebonhold · WoW 3.3.5a · Interface 30300 · C0ke

Download **EchoLedger-v2.0.0.zip** from Assets. Close WoW, extract the EchoLedger folder into `Interface\AddOns`, then restart the client once for the new class layout settings. Keep your SavedVariables. Existing character layouts and archived fights carry over.

## Combat meter and reports

- Open **Echoes** to compare damage, procs and each Echo’s share of total damage. Click an Echo for a breakdown by triggering skill. **Back** or right-click returns to the list.
- Skill attribution is estimated. A single skill on the same target within 180 ms is a candidate. Ticks follow the recorded aura. Missing, ambiguous and older events stay **Unattributed**. The combat log supplies the damage amounts.
- Successful Echo casts take priority over cooldown, aura and direct-hit estimates. A tilde marks estimates. Periodic ticks alone do not add activations.
- Open **Elements** to compare damage schools and drill into spells, pets, totems and Echoes. Mixed-school hits count once. Optional color markers show schools on Damage rows.
- Review packs and bosses in **Report** or `/ledger report`. Compare up to 32 stages per fight across the last 30 reports. Clicking a row drafts a chat message for you to review before sending.
- Added dedicated meter settings, a quick reset and wrapping tabs for narrow panels. Resetting the meter preserves archived fights.

## HUD and controls

- Redesigned `/ledger` with searchable categories, grouped scrolling settings, dropdowns and quick access. Copy and paste styles, toggle tooltips per element and type an exact scale.
- Auto-align starts off. When enabled it snaps only the panel being dragged, with a 3 px gap at nearby edges. Hold Alt to bypass it.
- **Interface → HUD tools** brings together stock UI comparison, native HUD visibility, full layout preview and HUD checks. Save a preset before applying a full layout.
- **Controls → Class UI** offers ten class presets. Preview, move and size class elements on the HUD even on another class. Class layouts are shared across the account. Character HUD settings stay separate.
- Added hover keybinding for hotbars and class controls, custom macro buttons, pet commands, forms, stances, class buffs and three independent Shaman Call sets. Live actions require the appropriate class and learned abilities.
- Added a separate life bar with four fill directions, known shield amounts, clearer target danger labels and debuffs beneath the target. Updated minimap controls, mail and calendar indicators, party exit and dungeon exit controls.

## Inventory, chat and character windows

- Drag replacement bags onto slots 1–4 outside combat. Open inventory settings directly from the cog. Choose icon, list or detail views.
- Affixed items have full-slot highlights, search and status badges. Find them in Affix or Gear instead of Main. Favorites now follow the selected item ID without automatically pinning a whole food or item category.
- Added chat row themes, linked item styles and numbered channel shortcuts.
- Character, Spellbook, Talents and Echoes use the native windows by default. Optional Ledger views include gear and stat details, spell references, talent ranks, passive trees and Echo collection filters.

## Fixes and performance

- Fixed overlapping talent positions with class-aware lookups across 850 talents. Corrected short-fight DPS timing and reset accounting, including resets during combat.
- Reduced repeated meter sorting and idle class updates. Bounded recent event tracking and report history while preserving the fight archive.
- Fixed aura wrapping, buff visibility with the native HUD hidden, duplicate quest trackers, leftover boss loot rows, XP bar coloring and unintended movement of adjacent panels.
- Improved HUD restoration, minimap button handling and separation of native windows from custom controls.

**Compatibility** · Keep EbonAPI and ProjectEbonhold enabled. Boss detection and trigger matching depend on visible combat events. Older fights cannot supply missing per-skill or school data.

**ZIP SHA-256** · `48ea9e8122a4ce8cf40f66507b2a89abdb2ec9f60b609fe895a414b8418d14d1`

---

# Echo Ledger 1.0.0

First public release for Project Ebonhold, interface 30300. By **C0ke**.

## Included

- A live layout editor with per-character settings, named presets, snapping and docking.
- Combat meters for damage, healing, incoming damage, procs and threat.
- Configurable unit frames, action bars, class controls, buffs and enemy nameplates.
- A searchable inventory with favorites, item-type rules and vendor protection.
- Party and raid tools, chat, quests, minimap, dungeon rewards and boss loot previews.
- High-resolution control icons, Prism and Aurora bar textures, and performance diagnostics.

## Getting started

Extract **EchoLedger.zip** into the game's `Interface\AddOns` folder. Restart WoW, enable Echo Ledger and enter `/ledger`. Try `/ledger clean` outside combat to activate the replacement HUD. Use `/ledger restore` to bring back the original panels.

## Compatibility

Keep ProjectEbonhold and EbonAPI enabled for server-specific features. Available controls vary by class. A tilde marks estimated procs. Loot previews show listed drop chances and may differ from personal eligibility.
