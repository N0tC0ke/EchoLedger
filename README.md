# Echo Ledger

**v2.2.0 · Astral Atlas** · **A customizable HUD for Project Ebonhold** · WoW 3.3.5a · Interface 30300 · By **C0ke**

[Download EchoLedger.zip](release/EchoLedger.zip?raw=1) · [Installation](#install-or-update) · [Screenshots](#screenshots) · [Commands](#during-play) · [Release notes](CHANGELOG.md)

[![Echo Ledger in Ashenvale at night](screenshots/Ashenvale.png)](screenshots/Ashenvale.png)

Echo Ledger brings your combat meter, action bars, inventory, chat and dungeon objectives into one in-game layout. Open **`/ledger`** to preview a change, save a preset or restore the original UI. Each character keeps separate settings.

- **Combat** — Track damage, healing, damage taken, procs and threat, including pet and totem contributions.
- **HUD** — Move, resize and dock panels. Customize unit frames, nameplates, class controls, cooldowns and auras.
- **Inventory** — Search, filter and sort items. Pin specific items to protect matching copies at vendors. Use the Affix tab for special gear.
- **Maps** — Press **M** to search the atlas, follow boss routes or find a flight master. Defeated bosses disappear from both maps and stay crossed out in your tracker.
- **Astral** — Type **`/ledger astral`** to track portals, look up tome sources and compare Echo damage across fights.

## Appearance

Open **Themes** on the Ledger home screen (or **Appearance > Themes**) for ten experimental HUD styles. Click a swatch for a live preview and use **Sample data** to check inactive elements. **Apply** saves the style with this layout. **Cancel** discards your editing session. **Original layout** restores your previous styling without moving elements.

| Theme | Visual details |
| --- | --- |
| Crownforge | Bronze bevels, ruby inlays and fluted gauges |
| Glassline | Thin frost-blue outlines and smooth, flat gauges |
| Moonwell | Leaf corners, jade highlights and soft waves |
| Starfall | Violet constellations and starlit gauges |
| Vanguard | Amber brackets, charcoal instruments and calibrated bars |
| Afterdrive | A striped sunset, laser grid and scanline gauges |
| Plagueworks | Acid drips, bubbles and glowing green rims |
| Red Tide | Woodblock waves, ivory lines and a vermilion sun |
| Blood Chapel | Rose windows, gold filigree and ruby borders |
| Extra Life | Pixel hearts, rainbow strips and segmented gauges |

Toggle panel art, gauge textures, icon frames, lettering and highlights independently. Existing custom settings remain stored under the theme. This affects Ledger controls and HUD elements, leaving native game windows alone. If the new artwork is unavailable after a reload, restart the client so it can discover `Themes.tga` and `WildThemes.tga`.

### Theme motion

Choose **Appearance > Motion** to preview a theme, turn off all theme effects or tune each theme independently. Choose either effect or combine both. Adjust speed, size, brightness, density and color. Choose where to show the effects across windows, unit frames, HUD panels and action bars. Action bars start with motion off. **Reset motion** restores the current theme's animation defaults. **Apply** saves and **Cancel** discards your draft.

**Effect size** scales each sprite uniformly from 40% to 200% of its panel-relative size. Resizing changes the base size, and the panel's own scale still applies. Sweeps follow the longer edge on vertical bars. Drips and falling particles stay upright.

The motion budget limits the total number of visible sprites across panels. Low allows 12 at 12 Hz, Balanced allows 24 at 20 Hz and High allows 36 at 30 Hz. Combat defaults to Low and can also pause effects. Adaptive mode reduces the budget below 40 FPS and pauses below 22 FPS. To prevent repeated switching near these cutoffs, paused effects resume at 26 FPS and the normal budget returns at 44 FPS. These limits apply to decorative motion only. Restart the client if it cannot find `Motion.tga` after a reload.

### Standard window colors

Open `/ledger ui` and choose **Colors > Window theme**. Astral uses violet navy, Midnight uses deep blue and Graphite uses neutral charcoal. Your accent controls selections and hover highlights. Preview a theme, then choose **Apply** to keep it or **Cancel** to go back.

The theme covers Ledger windows and standard HUD backgrounds. Custom panel finishes, inventory skins, chat themes and gameplay indicators keep their own colors. Native game windows keep their original appearance.

## Zone map

Left-click the HUD minimap to open the full zone in HD. Right-click for map tools. The **Ledger HD minimap** uses up to four atlas tiles in the square, north-up outdoor view. Round, rotating, indoor and missing terrain views retain native rendering. Turn off this setting to see native gathering dots.

Type `/ledger map` or right-click **...** on the minimap, even in combat. Scroll to zoom around the pointer. A plain click on the terrain leaves the view unchanged. Shift-click to pin a location, right-click to clear it and click the zoom percentage to reset the view. **Here** returns from an Astral destination.

Under **Minimap > Zone map**, adjust width, opacity, marker size, group visibility and Astral tracking. **M** opens or closes the HD map. Disable **M opens Ledger map** to restore your original M binding. **Also use world map key** follows any alternate game binding. Left-click **World map** for the overview, choose a continent, then open **Zones**. Right-click **World map** for the native window outside combat. **Back** swaps views and **Here** returns to the player. During combat the local view depends on the zone and coordinates the client exposes.

Search by zone, dungeon, raid, boss, portal ID, flight point, waystone or NPC. For example, try `fly master Crossroads` or `teleport Durotar`. Click a result to start purple breadcrumbs and close the map to follow them. Use **X** on the waypoint to stop. Zone searches use the center. World and continent overviews are for browsing. Search `dungeon entrances` to see outdoor destinations, or choose a dungeon to preview the floor while tracking its entrance. Boss searches guide you to the entrance first, then to the boss after you enter. Shared entrances can lead to the same approach. Guidance points in a straight line and pauses on a different continent or floor. Keep the camera behind your character. Adjust **Player breadcrumbs** in Astral settings. For a waystone or meeting stone, select the result and click **Travel** to request travel through Ebonhold. Unlocks and travel restrictions still apply. The directory uses the loaded client services. NPC results include journal bosses, named tome sources and up to 128 recent non-player targets seen after opening the map. **NPC near** records your position at targeting time and resets on reload.

### Terrain and dungeons

Click **HD** to see terrain from the installed minimap textures. Click **Atlas** to return to the illustrated map. **Zoom +** means the zone covers too many tiles to draw at once. Zoom in until the terrain appears. Missing tiles keep the illustrated background. Ledger indexes terrain in 39 instances on the tested client. Indoor floors can share a single overhead view. Switch back to the illustrated map for floor-specific details. **Minimap > Zone map** controls the starting view, instance markers and boss pins.

Flight master icons use the client’s flight data. Toggle **Flight masters** or **Dungeon and raid pins** under **Minimap > Zone map** for both maps. Orange circles mark dungeon locations. Outdoor skulls mark raids. Click a marker or **Dungeons** to browse the list. Locations use client entrance data or instance return points and may be outside the actual portal. Some instances are available only in the list. Use **View map** and the floor button to browse, or click a boss with a known position to focus its room. Hover a boss name for loot. Inside instances, defeated bosses disappear from both maps and their names are crossed out in the tracker. You can still hover for loot. **Here** returns to the local view.

### Dungeon objectives

Click a boss name in the live dungeon tracker to open the Ledger map on its floor, including in combat. Hovering still previews loot. **Here** returns to the current zone. A boss without a journal position displays a message instead.

Enable **Boss pins** and **Highlight boss objectives** in **Minimap > Zone map**. A gold **!** marks outstanding run objectives and unfinished quest objectives that name a boss. Hover the pin for status and matched quest text. Tracker kills and loot update even while browsing another floor of the same dungeon. Standard quest matching recognizes English kill and event objectives visible to the client. Item-only objectives and unnamed targets may have no match.

### Minimap boss guidance

Click a living boss in the tracker or on the Ledger minimap to start. A star marks the target. Right-click the arrow to stop. Ledger clears guidance when the combat log, the targeted corpse or the instance tracker confirms a boss death. A delayed tracker update cannot bring a locally observed kill back into the route. With **Next living boss after kill** disabled, guidance stops at the kill. With it enabled, Ledger prefers the shortest connected route to a remaining boss in the tracker. If none are connected, it prefers straight-line distance on this floor, then the smallest floor number difference. These estimates cannot account for doors, encounter order, moving bosses or one-way drops.

- **Turn** gives the distance to the next waypoint. **Direct** means no connected route is available or corridor routing is disabled. A distance alone is the final approach.
- **Go to floor** means you reached a recorded transition. A floor number alone means the destination is on another level but the route to it is unknown. The arrow follows the floor the client reports.
- All 50 journal dungeons have starter sketches. The turquoise line follows the selected route on both maps. Each map draws only segments on its displayed floor. The minimap clips to the visible area and rotates with the map. Adjust **Zone map route line** and **Minimap route line** independently.
- Click a boss in the active dungeon list to focus its route. Click **Here** to return to the floor you are standing on. The line disappears when there is no connected route. Independent wings and unknown stairways are left disconnected until learned.
- These hand-traced routes are approximate. They do not model collision, locked doors or active encounter mechanics. The journal pins for Mekgineer Thermaplugg, Kirtonos the Herald and King Dred fall outside the traced routes. Tribunal of Ages and Escaped from Arthas have no journal position in the tested client.

Under **Minimap > Zone map**, adjust marker size or toggle **Minimap boss pins**, **Boss direction arrow**, **Open map on boss click**, **Next living boss after kill**, **Follow corridor routes** and **Learn paths from movement**. Learning is on by default and stores up to 900 points per dungeon for up to 12 dungeons per character, separately from fight data. Disabling learning stops recording and using these trails. To keep guidance without opening the large map, disable **Open map on boss click**. The Ledger minimap must be active.

### Raid routes

Open `/ledger map` and choose **Bosses > Raids**. Pick a raid, then a boss or **View map**. When you are inside, the tracker and boss list can start guidance. Use **Here** to return to your floor. The teal route line uses the same floor, rotation, zoom and visibility controls as dungeon guidance. A gap between floors, wings or portals means Ledger has no connected path. The current floor and player position must be available to the client.

The 21 raids in the tested Ebonhold journal have 137 boss entries. **Minimap > Zone map > Estimated raid rooms** substitutes approximate room centers for misplaced journal pins. A **~** in the list and an **Estimated raid room** tooltip identify these positions. Turn it off to use the journal coordinates. No journal records are changed.

### Native boss markers

Ledger uses the same Project Ebonhold Adventure Journal data as the native world map. **Journal boss portraits** uses the server's renderer where a dedicated icon exists. Other bosses use skulls, with a star for the tracked target. **Raid loot lockouts** adds a red cross when the server reports a claimed encounter. A loot lockout does not prove a boss has been defeated in the current run. Both controls are under **Minimap > Zone map**. Turn off **Estimated raid rooms** for exact journal positions.

Ledger matches the journal to the server's raid lockout roster by map and encounter ID. The tested client lists 153 encounters in 23 raids. With **Estimated raid rooms** enabled, all 153 have markers. Seven lockout-only destinations use approximate positions from the client maps and encounter references. These cover the [three Obsidian Sanctum drakes](https://warcraft.wiki.gg/wiki/Obsidian_Sanctum), [Nightbane on the Master's Terrace](https://www.wowhead.com/npc=17225/nightbane), [The Lurker Below at the Strange Pool](https://warcraft.wiki.gg/wiki/Strange_Pool), [Flamegor](https://warcraft.wiki.gg/wiki/Flamegor) and the [Felmyst encounter area](https://warcraft.wiki.gg/wiki/Felmyst). Routes are approximate and may cross hazards. A red **X** means the server reports claimed loot. Visible lockouts refresh every two seconds. Inspecting a defeated boss leaves the active route in place.

Two raids have server encounter IDs but no Adventure Journal positions. **Estimated raid rooms** adds locations for their nine encounters. [Vault of Archavon](https://www.engadget.com/2009-09-09-ready-check-koralon-the-flame-watcher.html) uses the four marked rooms. The first four encounters in [Trial of the Crusader](https://www.wowhead.com/wotlk/guide/raids/trial-of-the-crusader/overview) share an arena, so the pins are spread around its center. The floor collapse is not treated as a reversible staircase. Availability depends on realm progression.

## Buff and debuff priorities

Open **`/ledger priority`** for enemy debuffs or **`/ledger buffprio`** for your buffs. Switch tabs inside the panel, or search Home for **priority**. Both lists are per character and hold 12 rules each.

1. Type part of a name or spell ID. Press **Tab** to complete the first result. **Mine** and **Live** are active effects. **Yours** and **Seen** are recent observations in this session. **Book** is a spellbook suggestion and may have a different name from its effect.
2. Click a result to track its name or right-click for its ID. Use a trailing `*` for partial names. **+ Frostbrand** matches Frostbrand variants.
3. Click a rule to preview it. Scroll or left/right-click its style controls to adjust size, color, glow, timer format and warning time. The preview uses a repeating ten-second sample. Use the arrows to change priority. First match wins.

**My buffs** styles the replacement buff grid and keeps native clicks. Enable **Style buffs** in Clean view. Icons shrink together when needed to fit the drawn box. **Enemy debuffs** can cover the target frame, selected plate and nearby enemies with unit tokens. **Listed only** hides unmatched effects. **My casts** prioritizes your effects. **No caster** allows listed effects without ownership through the Mine filter. The client must report a live aura. Damage alone does not establish that a slow landed.

## Settings in combat

Open **`/ledger`** or use the Escape menu during combat. The settings editor keeps a separate draft so live controls remain available. **Queue** commits the draft when combat ends. **Cancel** discards current edits. An unsubmitted draft stays open when combat ends. A reload before combat ends loses pending changes. Standalone priority edits save immediately. During normal layout preview they follow Apply and Cancel.

Protected operations such as rebinding keys, moving secure buttons and changing equipment still require leaving combat. Ledger queues totem assignments without casting. Open **`/ledger calls`** and use **Undo queue** to cancel pending editor assignments before combat ends.

## Health colors and combat details

Under **Nameplates**, **Target** or **Focus**, find **Rank health colors**. Choose surfaces and per-rank colors independently of the icons. Low-health alerts take precedence by default. Enable **Threat takes priority** to prefer aggro colors. Use **Sample icon** on the Nameplates preview to check each rank.

Enable **Tooltips** and **Spell details** in the meter settings. Hover a skill for its client tooltip and recorded totals. Echo descriptions show the base effect at one stack when available. Older fights may lack a spell ID.

## Inventory tabs and totems

Choose **Inventory cog / Tab bar / Customize** to set order, visibility, colors, short labels, spacing, wrapping, style and opening tab. **Tomes** separates Echo tomes by default. Right-click it to cycle All, Read, Unread and Unknown. Read means the associated Echo is discovered. Missing discovery data stays Unknown. Favorites stay in Fav. Slots still shows physical bag contents.

Shamans can use the arrow above a totem for a compact picker. Mint highlights the selected spell, blue shows mana and gold marks a pending change. Hover for details. **Edit sets** opens all three Calls. Changes requested during combat wait until combat ends.

## Enemy rank icons

Open `/ledger plates` and search for **Enemy icons**. Use **Sample icon** on the Enemy preview to inspect each symbol. The same settings appear under Target and Focus. Choose **Replace rank text** for icons alongside the level, or keep the text and icons together.

| Symbol | Default meaning |
|---|---|
| Coral skull | Boss identified by the game, dungeon tracker or combat report |
| Orange double chevron | Likely add in the current boss fight |
| Silver ring | Ordinary hostile NPC |
| Blue star | Rare |
| Pink winged gem | Rare elite |
| Gold crown | Elite |
| Silver down chevron | Minor or trivial |
| Red warning triangle | Optional replacement for the ring at skull level or above your chosen level gap |

Add detection requires combat contact with a second enemy while a recognized boss is alive. An unrelated pull can also qualify. Rare and rare-elite symbols take precedence over add detection. Disable **Add icon** to keep the underlying enemy rank. Neutral icons are off by default. Player nameplates stay native, and raid markers remain independent.

## Astral field guide


Left-click **Astral** in the HUD menu to open or close the guide. Right-click for **Portals**. Move or style it under **Bags & menu**. Open **Astral** from Ledger Home or type `/ledger astral`. The guide uses the optional EbonAPI services available in version 3.2.5. It leaves the native Echo, character, spell and talent windows in place.

Choose **Astral settings** on Ledger Home or **Interface → Astral** in the editor. Each section has an **Open view** button to inspect the draft. Close the guide to continue editing, then choose **Apply** to save or **Cancel** to discard changes. The guide's **Settings** button returns to the editor. The inventory and meter cogs also link to their respective Astral options.

Choose your opening page, guide and waypoint scales, tooltips, nearby map markers, refresh intervals and filters. Echo impact can compare 10 to 60 fights by damage, share, DPS or name. Pausing comparisons keeps the current session history and leaves the DPS meter running. Affix protection and combat recording follow the applied settings while you preview a draft.

| Shortcut | What you can do |
| --- | --- |
| `/ledger portals` | Refresh open portals, search by area, or track the closest result. Select Map to see the gold destination and purple nearby portals in the same area. Click a discovered Demonic Portal on the Ebonhold world map or select it in Astral. Purple breadcrumbs on the minimap and zone map give a straight bearing, ignoring obstacles. The route line toggles control each map. Click the same native pin again or close the distance readout with X to stop. In Astral settings, **Player breadcrumbs** shows a trail near your feet. Adjust **Trail below center** and **Trail length** to fit your camera. Keep the camera behind your character. The dots show facing-relative direction on screen and disappear within 10 yards. |
| `/ledger farm` | Search class tome sources, select one for enemy information and open its map. Missing locations and odds depend on the client catalog. |
| `/ledger wishlist` | Compare the active server wishlist with current stacks. Select a family to filter the atlas. |
| `/ledger impact` | See directly attributed damage, share and DPS across up to 60 recent damaging fights, including fights with zero direct contribution while owned. Clear view only discards this session comparison. |
| `/ledger survival` | Check recovery counters, paid revival cost, rerolls, banishes and freezes. |
| `/ledger anvil` | Inspect affixes and request extraction, engraving and legendary upgrade prices. Middle-click eligible gear in Ledger inventory for a shortcut. These actions only preview costs. |
| `/ledger specs` | Compare the five server spec slots with current talent ranks without applying changes. A question mark means Ledger could not match the live talent. |
| `/ledger diagnostics` | Record a 90-second timing sample or end it early. Use EbonAPI's performance analysis for named function measurements. |

Astral protects pending, unlearned and higher-rank affixes against vendor clicks and deletion in Ledger bags. The Anvil guard button pauses affix protection until reload. It leaves favorite and BoE settings alone. Other addons and native selling tools have their own rules. Request one quote at a time and avoid using another anvil UI simultaneously because cost replies omit the item ID.

## Customize with AI

Open a copy of this repository in your coding assistant. Replace the brackets and paste this prompt.

```text
Read AGENTS.md and the module map in https://github.com/N0tC0ke/EchoLedger.
Change [feature] so [desired behavior]. Keep my existing settings and fights.
Add a regression test, run python -B -X utf8 tools/check.py --package,
and tell me what passed and what still needs an in-game check.
Give me the install ZIP and installation steps. Keep my changes local.
```

For example, try “Make the party DPS label turn gold above 1,000 DPS and let me change the threshold in settings.” Keep your account files and SavedVariables private.

[Module map](docs/ARCHITECTURE.md) · [API reference](docs/API.md) · [Contributing](CONTRIBUTING.md) · [Automated checks](https://github.com/N0tC0ke/EchoLedger/actions)

## Combat history and inventory

**Combat history is session-only by default.** To resume your existing archive and record future fights, open the meter cog outside combat and enable **Save to disk**. Your saved fights and character layouts are preserved.

- **Inventory** · Find BoE gear with binding badges and the AH filter. Middle-click to favorite matching stacks. BoE vendor protection starts on.
- **Reports** · Graph damage, healing, incoming damage and procs over time or by stage. Click a bar to draft a summary in chat.
- **Party DPS** · Compare teammates beside their health bars, including recognized pets and summons.
- **Meter resets** · Choose whether to reset on dungeon, raid or PvP entry, or on joining a group.

[Full changelog](CHANGELOG.md) · [GitHub releases](https://github.com/N0tC0ke/EchoLedger/releases)

## Install or update

**Upgrading from v1?** Keep your SavedVariables and restart WoW once for account-wide class layouts.

1. Close WoW. Download [EchoLedger.zip](release/EchoLedger.zip?raw=1) and extract it into the game's `Interface\AddOns` folder. If you downloaded the whole repository, copy only the [EchoLedger](EchoLedger) folder.
2. Check that `Interface\AddOns\EchoLedger\EchoLedger.toc` exists without a second nested EchoLedger folder. When updating, keep any existing optional font files in that folder.
3. Enable Echo Ledger at character selection. Keep the client's ProjectEbonhold and EbonAPI modules enabled for live Echoes, server features and dungeon objectives.
4. Sign in, type `/ledger`, and save a preset before making major changes. For an update to already loaded Lua files, use `/reload`.

The ZIP contains the Lua modules in their UI subfolder, root scripts, manifest, bindings and seven TGA textures. Keep the UI subfolder intact. Fully restart WoW after updating to 2.2.0 so the client reads the new manifest. It excludes character data and proprietary fonts. The UI can use local `consola.ttf` and `consolab.ttf` files or the game's fonts.

## Screenshots

The HUD shown here is a level 35 Shaman in Ashenvale. Click any image for the full-size view.

[![Full Shaman HUD with chat, totems, action bars, inventory and combat meter](screenshots/Shaman-HUD.jpg)](screenshots/Shaman-HUD.jpg)

[Wide view of the combat meter and minimap](screenshots/Overview.png)

| Combat meter | Minimap and currencies |
| --- | --- |
| [![Damage by source, event counts and share of total damage](screenshots/Combat.png)](screenshots/Combat.png) | [![Menu shortcuts, Ashenvale map, Soul Ash, shards and coins](screenshots/Minimap.png)](screenshots/Minimap.png) |

### Action bars and totems

[![Shaman totem controls, three action bars and level progress](screenshots/ActionBars.png)](screenshots/ActionBars.png)

### Inventory

[![Inventory sorted by newest with filters, favorites and pinned items](screenshots/Inventory.png)](screenshots/Inventory.png)

### Layout editor

This earlier view shows the minimap settings and live preview controls.

[![Layout editor with minimap size, scale and opacity controls](screenshots/Editor.png)](screenshots/Editor.png)

## Set up the HUD

Open `/ledger` and choose **Appearance**, **Units**, **Combat**, **Controls**, **World** or **Interface**. The sidebar lists the settings in that category. **Quick access** skips straight to frequently used pages. Search by name or type a term like `DPS`, `keybind` or `native HUD` and press Enter to open the first result. **Find** returns to search from any category.

Scroll through grouped settings with the mouse wheel or drag the scrollbar. Click a choice to open its dropdown. Scroll longer lists or use their arrows. Click elsewhere inside the editor to dismiss a choice. Use **+** and **−** to adjust numbers. Search for a setting or group in the lower field and press Enter to jump to the next match. **Looks** remembers your position when you go back.

Use **Apply** to save your preview or **Cancel** to discard it. **Apply + Toolbelt** and **Apply + Group** save changes before opening those menus.

- Type `/ledger life` outside combat to preview a separate player life bar. Choose upward, downward, or either horizontal direction with health below your resource. **Fit gap** measures the space between chat, totems and hotbars once. Use **Sample data** to check the fill, then **Apply** or **Cancel**. The original player frame stays in place.

- Choose **Style → Bar texture** in the layout editor for Flat, Satin, Gradient, Prism or Aurora. The new textures use your existing colors.
- Type `/ledger clean` outside combat to activate the replacement HUD. Use `/ledger restore` to bring back original HUD groups.
- Open **Minimap** in `/ledger` to customize the footer. Click the date for Calendar or **…** for tracking, world map and zoom. A gold envelope appears for new mail. With **Clean buttons** on, switch off **Calendar date**, **New mail alert** and **Map tools** for a bare map. **Hide addon icons** controls the icon collector and LibDBIcon launchers.
- Open `/ledger` and search for a module or click a panel while editing. **Apply** saves the draft. **Cancel** discards it. Entering combat closes the editor, so apply first.
- **Auto-align** starts off. Turn it on and drag a panel to align its top center to the grid. A nearby edge takes priority on that axis, leaving a 3 px gap between adjacent panels. The other panels stay in place. Hold Alt to bypass snapping.
- Use `/ledger unlock` for direct movement, then `/ledger lock` to resume normal clicks. Hold Alt as you drop a panel to skip snapping. Adjust automatic links with `/ledger dock`.
- Click a panel’s diagonal arrows and type an exact percentage by clicking the number and pressing Enter. The slider buttons adjust by 1%. Scroll for 5% steps, Shift-scroll for 1%, or right-click for 100%. The inventory and meter also have scale controls during play.
- **Player > Known absorbs** shows remaining damage absorption in cyan during casts and while idle. The number disappears when no shield is reported. Custom effects unknown to the client and its absorb libraries may be missing.
- Select a HUD element and search its settings for **Tooltips**. Menu shortcuts start silent. Choose **Style** to change editor help.
- Click a shortcut in the editor and select **Copy style**. Click another shortcut and select **Paste style**, or choose **Apply to all** to use the selected button's appearance across the menu. Positions, actions and tooltip preferences stay independent. Use **Undo** before applying to reverse the last change.
- In **Looks**, use **Copy look** and **Paste look** to reuse a panel background, border and animation. Both clipboards last for the current UI session.
- Save and load named layouts with `/ledger presets`. Settings and combat history are per character. Presets do not contain combat history or bag contents.

## Experimental weather

Open **Interface → Experimental** or type `/ledger experimental`. **Hide falling snow** asks the client to set weather density to zero. This also affects rain. It leaves terrain textures alone. Check the density readout if the client refuses the change. Custom event effects may still appear.

Use `/ledger snow off` to suppress precipitation and `/ledger snow on` to restore your previous density. The preference starts off and saves immediately per character, independently of layout Apply and Cancel. Ledger restores the client setting on normal logout and reapplies your choice on login.

## HUD tools

Open `/ledger` and choose **Interface → HUD tools** or use `/ledger hudtools`. **Hide native HUD** temporarily hides the stock HUD groups, including detached bars, chat history and party frames. EchoLedger, live buff and debuff icons, weapon enchants, gameplay windows, prompts and the chat input remain available. **Put all elements** preserves the current native HUD toggle. Click **Restore native HUD** or type `/ledger beta` again to return to your previous layout. A reload also clears the toggle. This session switch takes effect immediately, independently of Apply and Cancel. Enable it outside combat. Restoration waits for combat to end.

**Hide for 15 seconds** hides the entire UI parent, including EchoLedger. Use your Toggle UI binding to return early.

**HUD check** or `/ledger hudcheck` rechecks known native HUD frames and the parent chains of active Ledger panels and controls. It reports conflicts in its own draggable window, including when chat is hidden. Outside combat, **Recheck** retries hiding newly created frames. The check covers known frames, not every possible unnamed texture or third-party addon. It leaves intentionally disabled or context-dependent panels alone.

The hide switch covers DragonUI cast bars, stance and action bar holders, detached menu buttons, compact party frames and Ebonhold's bundled Details meter windows. It preserves Echo choices, loot prompts, Toolbelt menus, aura controls and the Finder eye on the Ledger minimap. It does not erase meter data. Restore the native HUD before using stock vehicle or possession controls.

**Put all elements** stages the full HUD, including six bars, class tools, party and raid frames, chat, menu shortcuts, minimap and currency, meters, quests and timers. It repositions panels and clears manual docking and slot offsets in the draft. Save your existing layout as a preset first if you want to keep both. Use **Undo** or **Cancel** to revert, or **Apply** to commit. Sample units and unavailable abilities disappear after Apply. Inventory and dungeon windows still open on demand.

**Stock UI + reload** pauses EchoLedger for this character. Use `/ledger switch` in either mode, `/ledger on` while paused, or bind **Switch EchoLedger / stock UI** under Key Bindings. Switching reloads the interface outside combat. Apply or cancel your draft first. While paused, EchoLedger does not install its HUD, quest guard or combat tracker. Existing fights and settings remain saved. Other addons and the server UI stay active.

**Class tools → Buff row** offers Off, Class + watch, and All buffs. The row shows up to six active effects, including stack counts and timers. It collapses when empty. Put all elements selects Class + watch. See [class coverage](CLASS_HUD_AUDIT.md).

### Class elements on the HUD

Open **Controls → Class UI** or use `/ledger classui`. **Class preset** defaults to your character’s class. Choose one of ten layouts and click **Try preset**. The preview groups the class resource, power, buffs and abilities above the action bars. Pet classes get a paired pet bar. **Apply** replaces the selected class’s panel settings for this account. **Cancel** discards your changes.

Choose **Class UI → Show all on HUD** or pick one class under **Display class**. The editor places separate power, class resource, buff and ability displays directly on the HUD. Pet classes also get a separate pet readout. Preview values are samples. You can edit any class on any character.

- Drag an element anywhere on screen. Drag its lower-right grip to adjust width and height independently. Scroll to scale the whole element or click the upper-left control for a slider.
- Click an element to edit its accent, dimensions, opacity, labels and text size. Icon rows also have columns, spacing and timers. Use **Back to Class UI** to change classes.
- The first edit enables that element for its class. Use **On this class** to turn it off while keeping your settings. **Reset element** removes its override. **Undo** and **Cancel** also work on these drafts.
- **Apply** saves edited elements across the account for matching characters. Leaving Class UI hides the samples.
- For immediate access, open **Class UI → Class actions → Enable my controls**, position the ability row and click **Apply**. Lock the HUD to play. Left-click learned abilities on the ability and timer rows. Dim icons are unavailable. Power, runes, combo points, pet health and buff indicators are readouts.
- Shaman players can cast individual totems, Calls and Recall. Right-click a totem to assign its slot or a Call to select the set to edit. Changes made during combat wait until combat ends.
- Warriors, Druids and Paladins can click their available stances, forms and auras. Pet classes get the active pet's ten command slots below their ability row. Right-click a supported command to toggle autocast. The green line marks active commands or autocast.
- Editing and unlocking suspend clicks. The addon updates secure bindings outside combat and leaves existing bars and keybinds in place.

The addon manifest declares `EchoLedgerClassLayouts` in the account SavedVariables file. Restart the client once after updating so it reads the new declaration. Ordinary HUD layouts and fight archives remain per character.

## Quick bind

Use `/ledger bind` or assign **Quick bind hotbars and class buttons** under WoW Key Bindings → Echo Ledger. Outside combat, hover over a visible custom bar slot or enabled class action and press a key or modifier combination. Middle and extra mouse buttons work too. A key on another visible hotbar slot swaps with the current shortcut. Other occupied keys are protected.

**Enter** saves, **Escape** cancels, and **Backspace** restores the hovered slot and linked swaps. **Reset all** previews removal of the visible bars' Echo Ledger shortcuts. Entering combat cancels capture. When started from **Action bars → Quick bind**, use **Apply** in the editor after saving. Native WoW bindings stay intact underneath these per-character overrides.

You can also use **Class UI → Quick bind**. Use free keys for your character's class abilities, timer spells, forms, Calls and pet commands. Bindings follow the slot, so changing a totem or pet changes what the key activates. An unavailable ability cannot cast. Power, aura, rune and combo displays have no action to bind. Press **Enter** then **Apply** when editing.

## Placement

Use `/ledger dock` to adjust the grid interval and edge range. **Auto dock** is a separate opt-in mode for persistent links. It allows panels to follow a parent and uses the configured dock gap. Toggling **Auto-align** disables persistent following and tile repacking. Existing link records are kept unless you detach a panel or replace its layout.

## Custom macro buttons

Type `/ledger button 2 3` for bar 2, slot 3, or select a hotbar slot in the editor and search **Action bars** for **Custom button**. Enter a short label, an optional spell name or icon texture, and up to 255 bytes of WoW macro commands. For example, try `/run print("Ready")` for a local message.

Choose **Use button** and **Apply**. The custom button stays on that slot across pages, with its own hotkey and the original action preserved underneath. Choose **Restore slot** and **Apply** to remove it. Only use scripts you trust. Macro text is stored in the character layout and its saved presets. WoW limits protected actions and combat edits. An icon or cooldown inferred from a macro may differ from its conditional result.

## During play

| Task | Control |
| --- | --- |
| Character stats and combat | `/ledger stats` and `/ledger meter` toggle the panels. `/ledger home` recovers their position and size. |
| Character sheet | Use `/ledger character`, the Character tile or your normal character key in Clean view. Click the stat group to cycle Melee, Spells, Defense and Ranged. The cog controls only this sheet. Average item level uses equipped items with known levels, excluding the shirt and tabard. |
| Gear picker | Click an equipment slot to compare matching bag items by item level. Hover for details. Equip targets that exact slot. The client checks class, weapon and armor restrictions. Hover stat rows to see what the numbers mean. |
| Character style | Drag any edge or corner. The cog offers separate **Stat icons** and **Color coding** switches, color choices for attributes and combat stats, item level colors, gear size, font, panel size, background and opacity. Available space limits gear size. |
| Gear score | **GS** uses GearScoreLite when its score API is available and complete. **Est. GS** is a local estimate using item levels, rarity and slot weights. It can differ from server scoring. Missing item data shows an ellipsis. |
| Spellbook | Open `/ledger book` or use the Spellbook tile or key in Clean view. Pick a category on the left. Counts follow search and filters. Click the category name in the header to cycle tabs if the sidebar is hidden. Scroll to change pages. |
| Spell details | Hover a spell to inspect it. Middle-click to pin or release its details. Click **Ranks** in the details panel to isolate that spell's ranks, then **Back** to return. The panel moves to the right in wide windows and yields to tooltips in short windows. |
| Spell controls | Left-click to cast, drag to an editable action bar, Shift-click to link in chat or right-click to favorite all ranks. Turn off **Click to cast** for Browse mode. Use **Native** for pet autocast and other original controls. During combat the native book handles the shortcut. |
| Spellbook settings | The cog changes only the spellbook. Choose Cards, Compact or Icons, filter ranks and passives, change the sort order and customize labels, cooldown bars, colors and spacing. Resize from any edge or corner. The column count adapts to available space. |
| Reading descriptions | Hover a colored term in spell, talent or passive details for an explanation. Click to keep the tooltip open and click again to release it. Scroll inside the description for longer effects. Middle-click a spell to hold its details while moving across the grid. References use the client's spell links, known spell and talent names, and an English glossary. Physical is gold, Fire orange, Frost blue, Nature green and Shadow violet. |
| Spell modifiers | Click a known spell in a talent or passive description to open it in the spellbook. A name selects the highest learned rank. An explicit spell link prefers that rank. From the spellbook, middle-click a spell and choose **Modifiers**. Hover a row for its description, click to locate its node, or use **View spell** to return to the spell. Navigation never casts or buys a rank. |
| Modifier totals | The totals strip adds listed fixed amounts of the same kind at learned ranks and granted Echo stacks. Direct effects, periodic effects, general damage, crit, cooldown and scaling stay separate. Categories may overlap. **pp** means percentage points. **Next** previews rank one and contributes nothing. Click the strip to refresh. |
| Echoes and conditions | Gold rows show conditional effects, scripted values or mentions. Hover for the full context. A spell can trigger an Echo without gaining damage itself. **PPM** is the listed proc rate per minute. Neither conditional values nor mentions enter the fixed totals. **Partial** means some passive ranks are unavailable. |
| Coverage | Client spell masks and rank records identify supported effects. The totals do not simulate final damage, multiplicative stacking, stat conversions, scripted procs or server-only changes. To regenerate the index with a compatible local client, set `EBONHOLD_DIR` and run `python tools/build_spell_links.py` with mpyq and lupa installed. |
| Window switching | Character, Spellbook, Talents and Passives share one workspace. Opening one closes the previous sheet. Talent cards show names beside their icons. Turn off **Name cards** in Talent settings for a compact icon grid. |
| Progress | Open Skills from Character or click Achievements on the menu. Switch between `/ledger skills`, `/ledger achievements` and `/ledger statistics`. Use the search field to filter the selected category. **Original** opens the standard window. |
| Appearances | `/ledger echoes transmog` reads one slot in small batches. Filter collected looks or enter an item ID. Click a source to try it on. The original wardrobe still handles applying outfits and can still trigger the native model grid freeze. |
| Echo cards | Colored borders indicate rarity, gold marks permanent Echoes and a thin bar shows stack progress. Click to inspect an effect or right-click to favorite it. Select an owned Echo and choose **Keep**, **Release** or **Orbs**. The orb dialog handles the final spend. |
| Collections | Use `/ledger echoes` or the normal Echoes shortcut. Switch between Echoes, Skill Tree, Transmog, Mounts, Companions, Prestige and Journal. Drag the header and use **+** or **−** to scale the window. The cog controls accents, tab icons, card density, dimming, tooltips and the starting view. Use `/ledger echoes native` to restore the original presentation. |
| Echo browser | Scroll My Run and Catalog separately. Search by name, family or ID. Click a filter to cycle forward or right-click to go back. Left-click a card to inspect it, right-click to favorite. Use the loadout menu to switch builds, unlock a slot or follow an existing wishlist. Scroll the header or tab bar to scale, drag the lower-right grip, or use **Fit**. The cog can center and reset the window. |
| Talent ranks | The active tree has a highlighted tab, specialization icon and title. Rank segments show invested points and a check marks maxed talents. |
| Talents and passives | Use `/ledger talents` or `/ledger passives`. In Clean view, the Talents tile and your usual talent key open the class trees. Switch windows from the header. Each window has its own settings cog for scale, colors, fonts, icons, rank labels, links, tooltips and details. Drag an edge or corner to resize. |
| Talent progress | The numbered line tracks your highest open tier. Each new tier requires five more points in earlier rows of that tree. The horizontal line separates open tiers from locked rows. A dim talent above the line may still require a fully ranked prerequisite. Select it to see the requirement. The small bar under a learned talent shows its current rank relative to its maximum. |
| Explore a tree | Drag the passive map and use the wheel to zoom. **My class** jumps to your constellation. Search or filter learned and pinned nodes, select a result and press **Locate**. Right-click a talent to request a one-rank refund outside combat. Shift-right-click pins a talent. Right-click still pins a passive. A question mark means its rank hasn't synced. |
| Spend points | Left-click an available talent to spend one point immediately. Shift-click to inspect without spending. The optional **Buy rank** button still asks for confirmation. Passive purchases are permanent and always require confirmation. Stay still until the cast finishes. The first passive purchase loads Ebonhold's controls in the background. Use **Native** for spec switching, choice nodes or resolving existing drafts. |
| Equipment | Drag gear outside combat. Shift-click to link items. Choose **Native** or right-click the Character tile for the original gear window. **Skills** opens the native skills tab. |
| Meter settings | Click the meter cog for a movable meter-only window. Changes save immediately. Click or scroll a value to adjust it, right-click to go back. Click **Done** to close. |
| Save to disk | **Off by default.** The meter cog and Combat > Meter both offer this setting. Session totals, procs and reports disappear on reload or logout. Enabling saving outside combat switches to the saved archive and records new fights there. Existing saved fights stay intact. Switching back resumes the temporary session. Layouts and settings save independently. |
| Automatic resets | Enable dungeon, raid, battleground/arena entry or joining a group separately. All start off. Entering a new instance resets the active meter once. Roster changes within an existing party leave it alone. These options keep reports and archived encounters. |
| Party DPS | **Party & raid > Party** controls the DPS column, its width and last-fight visibility. Gold marks the highest observed DPS. Each member uses your combat window. Pets and recognized summons contribute to their owners. Combat log range, early pulls and missed summons can affect totals. |
| Report charts | Select Damage, Healing, Taken or Procs. Compare the timeline with **By stage**. Hover for totals or click to draft in chat. The white line marks the average. Timeline bars start at one second and combine into wider intervals for longer fights, up to 60 columns. Older reports without samples show stage bars. |
| Echoes tab | Lists each observed Echo by damage, proc count and share of **all** outgoing damage, including regular skills and pets. The summary shows their combined contribution. Right-click the tab to switch periods. Narrow meters wrap the tabs onto two lines. |
| Echo trigger skills | Click an Echo for estimated triggers, damage and share of that Echo. Right-click a row or use Back. A single skill on the same target within 180 ms is a candidate. Ticks follow the recorded aura. Missing, ambiguous and older data stays Unattributed. The combat log gives damage amounts but does not confirm the triggering skill. |
| Echo proc counts | Each fight uses successful Echo casts when available. Otherwise **~** marks estimates from cooldowns, aura applications or refreshes, or direct hits. Multiple targets can inflate these estimates. Periodic ticks alone never count as activations. **–** means unavailable and **+** flags incomplete history. Hover a row for the event breakdown. |
| Elements tab | Shows damage and share of all damage by school, including Echoes, pets and totems. Click a school to see which sources contributed and their percentage of that school. Click **Back** or right-click a source to return. Right-click the tab to switch between Overall and Current/Last Fight. Combined hits such as Fire + Frost count once in a separate row. Older damage without school data appears under Unclassified. |
| Damage row markers | **Elements** in the meter cog or **Combat → Meter** toggles the colored school markers on the Damage tab. Hover with tooltips enabled for amounts and percentages. The Elements tab works even with these markers turned off. |
| Damage, healing, taken, procs and threat | Click a meter tab. Right-click a tab for overall or one fight. Scroll for more rows. Hover a row for its breakdown. |
| Combat reports | Click **Report** on the meter or use `/ledger report`. Choose a metric to compare stages, scroll through longer encounters and use **Older** or **Newer** to change fights. Gold bars mark bosses. Hover for top damage sources. Short damage reports also show leading skills from the final stage in teal. |
| Share a report | Click a stage, a skill or **Draft full fight** to put text in chat. Check the destination and press Enter yourself to send. Clicking another row replaces only an unchanged report draft. |
| Reset meter | Click the reset arrow once or repeat `/ledger reset` within four seconds. Archived fights are kept. |
| Inventory | `/ledger bags` opens bags. Order changes the view. **Sort** or `/ledger sort` moves items. Right-click the order control for newest first. |
| Bag settings | The inventory cog opens bag settings only. Click or scroll a value to change it, right-click to go back. **Open Pins** manages favorites. Changes save live during play and follow Apply or Cancel during layout editing. |
| Item display | In **Inventory**, choose **Icons**, **List** or **Details**. Details shows the physical slot and, when space allows, the item subtype. Set **Item style** for bags and **Chat → Linked items** separately. |
| Chat styles | Choose **Chat → Messages** for alternating rows, channel markers, dividers or tinted rows. **Background** sets the panel color. Use sample data to see a linked item. |
| Equip bags | Outside combat, drag a new bag onto slot **1–4** at the bottom of inventory. A **+** marks an empty slot. Click a slot to filter items, or hover for capacity. If a replacement fails, move the new bag to backpack **0** and empty the old one first. |
| Affix marks | Items with affixes have a tinted square and colored outline. They appear in **Affix** and **Gear**, hidden from **Main** even with marks disabled. Pinned copies remain in **Fav**. Orange **!** means unknown, green **+** means a higher rank and blue **A** means already learned at this rank or higher. Search for `affix`, `unknown`, `upgrade` or the affix name within a bag tab. Toggle badges in Inventory settings. Marks do not protect items from sale. |
| Item actions | Right-click to use, equip, open or sell an item. Middle-click outside combat and trading windows for favorites and deletion. Escape closes the menu. The inventory cog can disable the middle-click menu. |
| Favorites | Every stack with the same item ID, including future pickups, goes into **Fav**. Other items in that category stay separate. For batch editing, choose **Open Pins** in bag settings or type `/ledger pins`. At merchants, right-click still sells unprotected items. Favorites remain protected in Ledger bags. |
| Delete stack | The menu offers deletion only for non-favorites. Check the stack count, then confirm. Slot changes cancel the action. Turn off **Delete action** to remove the control. Client restrictions and prompts still apply. |
| Binding marks | BoE means binds when equipped, BoP means binds when picked up and SB means already soulbound. A tooltip showing only Soulbound cannot identify the original rule. Customize colors, visibility, labels, size and placement under Inventory. Search boe, bop or soulbound. |
| Auction gear | The **AH** tab filters for potentially auctionable gear using each slot's tooltip. Choose unbound gear or BoE only, a minimum quality and whether to include favorites. The server decides final eligibility. |
| Protect BoE | Enabled by default. Blocks merchant clicks on BoE items through the Ledger inventory even with badges hidden. It does not guard other addons, macros, native bags or manual deletion. |
| Class controls | `/ledger class`, `/ledger pet`, `/ledger petbar`, `/ledger forms`. Shaman totems are in the Totems module. Available controls depend on class and learned abilities. |
| Totem editor | Open `/ledger calls` or **Mana strip → Edit all sets** outside combat. Inactive columns show saved choices. Click a Call name to check the native page. Click a slot and choose a totem or **Clear slot** to save immediately. **Preview Packs**, **Preview Boss** and **Preview Survival** show suggested changes for their respective columns. **Apply** updates that set only. **Keep current** leaves unavailable slots alone. |
| Shaman Calls | In Clean view, enable **Totems → Totem flyouts → All Call buttons**. Each number above a Call shows the spell cost or the sum of its assigned totems. Inactive sets use saved assignments, and a dash indicates incomplete data. Outside combat, click the mana strip and choose **1 Elements**, **2 Ancestors** or **3 Spirits**. Use the four elemental arrows to assign or clear totems for that set. The teal underline and Call hotkey follow the selected set. Click any learned Call directly to cast its set, even in combat. Setup changes made during combat wait until combat ends. |
| Enemy bars | `/ledger plates` opens Nameplates. Enemy rank shows Boss, Elite, Rare or Rare+ for compact rare elites. Unknown level alone does not mean boss. |
| Target | **Target → Target debuffs** shows effects below the target, wrapping to its width with the player debuff style, spacing and direction. Disable **Below target** to place them beside the frame. A red **!** marks bosses, skull levels or enemies at least three levels above you by default. Change **Levels above** to adjust the warning. |
| Groups and travel | Click **Leave** on the party frames to leave immediately. Hide it in **Party & raid → Party → Leave button**. The **Leave** button beside **Friends** in `/ledger group` works for both parties and raids. `/ledger tools` opens the Toolbelt. Drag unlocked utilities onto an action bar outside combat. |
| Chat and quests | `/ledger chat` toggles themed chat. `/ledger targets` toggles compact quest objectives. |
| Echoes and talents | `/echolive` reports available points, currencies and Echo state. `/echosync` saves a talent and passive snapshot. Open the passive tree first. |
| Procs | `/echoprocs` lists current fight and session or saved counts. A tilde marks an estimate, including Temporal Flow inferred from cooldowns. |
| Rogue advisor | `/ripcurrent` shows planned talent ranks. `/ripcurrent on` and `/ripcurrent off` toggle the Rogue card scores. |

### How stages work

Reports start with battles recorded after installation. EchoLedger keeps the last 30 reports per character, with up to 32 stages per fight. Further activity stays in the last stage. A meter reset leaves these full-fight reports intact.

A new enemy starts another stage after all observed enemies die or after four seconds without enemy contact. Changing targets within a pack keeps the stage together. Dungeon boss names, the native boss unit and world-boss classification identify bosses. Adds stay with the boss until its death. These are estimates based on the combat events the character sees. Overlapping pulls and unrecognized bosses can appear as one pack.

## Dungeons

Left-click **Dungeons** for the game finder or right-click for the Ledger browser and Solo options. The equivalent commands are `/ledger finder` and `/ledger dungeons`. The finder eye on the minimap retains the game's menu, including Leave Dungeon when available.

**Leave Dungeon** appears in the boss tracker and the EchoLedger dungeon browser (`/ledger dungeons`) when the game reports a Dungeon Finder instance. It uses the Finder's teleport-out action and keeps you in your group. It stays available with the boss list collapsed. Lock the HUD and leave combat to use it.

In Clean view the dungeon tracker takes the Quests position until the run ends. Right-click its header for settings. **Use quest position** can be disabled for independent placement. Collapse the boss list with the minus button to leave rewards visible. Hover currency icons for their names or a cache for item details.

Hover an expanded boss name and scroll on the row to page through possible drops. The footer identifies the source.

- **Journal** uses the installed Adventure Journal, the current Torment tier and available realm release information. Torment X and higher use the same loot tier.
- **Ebonhold DB** is the bundled [public database](https://www.project-ebonhold.com/support/database/bosses) snapshot. Hold Shift over the boss to see this broader list. Release Shift to switch back to the journal when available. It also appears when the journal has no matching list. It can include materials and quest items, and may differ from the current server.

The figures are listed chances, not a guarantee of personal eligibility. An empty list means no matching data was available. Preview entries in the editor are samples.

## Recovery and troubleshooting

| Symptom | Action |
| --- | --- |
| Buttons drag instead of clicking | Close the editor and use `/ledger lock`. |
| Missing original HUD | Use `/ledger restore` out of combat. Use `/ledger home` for the two main panels. |
| No boss list | Enable **Boss tracker** and **Show rewards** under Dungeons. Check Clean view and EbonAPI. The live list needs a server snapshot. |
| Blocked action | Run `/echoactions` after combat and record the addon and action shown. |
| Slow frames | Run `/ledger lag` while the slowdown occurs. After reloading, use `/ledger lag last`. Use `/ledger mem` for memory trends and `/ledger perf` for a 90-second timing sample. Repeat to finish early. |

WoW writes character data on logout or UI reload to `WTF\Account\<account>\<realm>\<character>\SavedVariables\EchoLedger.lua`. Back up this file with WoW closed before replacing or resetting profiles. Removing the addon directory does not require deleting the saved data.

With **Save to disk** enabled, the archive keeps completed encounters. The newest 64 fights stay in the original format. Outside combat, older rows share source labels and store compact proc counts after a round-trip check. For integrations, use `local row, procs = EchoLedgerArchivedFight(index)` with a one-based archive index to read either format. Keep the entire SavedVariables file together because older rows refer to its label dictionary. Each new fight still uses some storage.

Meter and report rates use elapsed combat time, including fights shorter than a second. A zero-duration sample shows zero until time advances. Overall rates divide accumulated totals by accumulated combat time.

See [Maintenance and testing](DEVELOPMENT.md) for the code map, package build and validation checklist.

## Reporting a problem

Open an issue with your class, the panel affected, steps to reproduce and what you expected to happen. For performance issues, include a short summary from `/ledger lag`. Remove character names, private messages and account information from screenshots and logs.

Echo Ledger is a community addon. Ebonhold features depend on the server and its client modules. The fallback boss list uses the [Project Ebonhold database](https://www.project-ebonhold.com/support/database/bosses).
