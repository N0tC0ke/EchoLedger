# Echo Ledger

**A customizable HUD for Project Ebonhold** · WoW 3.3.5a · Interface 30300 · By **C0ke**

[Download EchoLedger.zip](release/EchoLedger.zip?raw=1) · [Installation](#install-or-update) · [Screenshots](#screenshots) · [Commands](#during-play) · [Release notes](CHANGELOG.md)

[![Echo Ledger in Ashenvale at night](screenshots/Ashenvale.png)](screenshots/Ashenvale.png)

Echo Ledger brings your combat meter, action bars, inventory, chat and dungeon objectives into one in-game layout. Open **`/ledger`** to preview a change, save a preset or restore the original UI. Each character keeps separate settings.

- **Combat** — Track damage, healing, damage taken, procs and threat, including pet and totem contributions.
- **HUD** — Move, resize and dock panels. Customize unit frames, nameplates, class controls, cooldowns and auras.
- **Inventory** — Search, filter and sort items. Pin individual items or entire categories to protect them at vendors.
- **Dungeons** — Follow boss progress and rewards. Hover over a boss to browse possible drops.

## Install or update

1. Close WoW. Download [EchoLedger.zip](release/EchoLedger.zip?raw=1) and extract it into the game's `Interface\AddOns` folder. If you downloaded the whole repository, copy only the [EchoLedger](EchoLedger) folder.
2. Check that `Interface\AddOns\EchoLedger\EchoLedger.toc` exists without a second nested EchoLedger folder. When updating, keep any existing optional font files in that folder.
3. Enable Echo Ledger at character selection. Keep the client's ProjectEbonhold and EbonAPI modules enabled for live Echoes, server features and dungeon objectives.
4. Sign in, type `/ledger`, and save a preset before making major changes. For an update to already loaded Lua files, use `/reload`.

The ZIP contains six code and manifest files plus three TGA textures. Restart the client once after adding new textures so the client can discover them. It excludes character data and proprietary fonts. The UI can use local `consola.ttf` and `consolab.ttf` files or the game's fonts.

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

- Choose **Style → Bar texture** in the layout editor for Flat, Satin, Gradient, Prism or Aurora. The new textures use your existing colors.
- Type `/ledger clean` outside combat to activate the replacement HUD. Use `/ledger restore` to bring back original HUD groups.
- Open `/ledger` and search for a module or click a panel while editing. **Apply** saves the draft. **Cancel** discards it. Entering combat closes the editor, so apply first.
- Use `/ledger unlock` for direct movement, then `/ledger lock` to resume normal clicks. Hold Alt as you drop a panel to skip snapping. Adjust automatic links with `/ledger dock`.
- Click the diagonal scale arrows in the editor. Scroll for 5% steps, Shift-scroll for 1%, or right-click for 100%. The inventory and meter also have scale controls during play.
- Hover buttons for a highlight. Hold Shift for button help. You can press or release it while the pointer stays on a button. Items, linked items, rewards and boss names show details on ordinary hover.
- Save and load named layouts with `/ledger presets`. Settings and combat history are per character. Presets do not contain combat history or bag contents.

## During play

| Task | Control |
| --- | --- |
| Character stats and combat | `/ledger stats` and `/ledger meter` toggle the panels. `/ledger home` recovers their position and size. |
| Damage, healing, taken, procs and threat | Click a meter tab. Right-click a tab for overall or one fight. Scroll for more rows. Hover a row for its breakdown. |
| Reset meter | Click the reset arrow once or repeat `/ledger reset` within four seconds. Archived fights are kept. |
| Inventory | `/ledger bags` opens bags. Order changes the view. **Sort** or `/ledger sort` moves items. Right-click the order control for newest first. |
| Keep items separate | `/ledger pins` opens rules. Left-click an item to pin all copies, right-click for the type. Shift-click clears the corresponding rule. Check **Fav** for hidden pins. |
| Class controls | `/ledger class`, `/ledger pet`, `/ledger petbar`, `/ledger forms`. Shaman totems are in the Totems module. Available controls depend on class and learned abilities. |
| Enemy bars | `/ledger plates` opens Nameplates. Enemy rank shows Boss, Elite, Rare or Rare+ for compact rare elites. Unknown level alone does not mean boss. |
| Groups and travel | `/ledger group` opens the party and raid menu. `/ledger tools` opens the Toolbelt. Drag unlocked utilities onto an action bar outside combat. |
| Chat and quests | `/ledger chat` toggles themed chat. `/ledger targets` toggles compact quest objectives. |
| Echoes and talents | `/echolive` reports available points, currencies and Echo state. `/echosync` saves a talent and passive snapshot. Open the passive tree first. |
| Procs | `/echoprocs` lists fight and lifetime counts. A tilde marks an estimate, including Temporal Flow inferred from cooldowns. |
| Rogue advisor | `/ripcurrent` shows planned talent ranks. `/ripcurrent on` and `/ripcurrent off` toggle the Rogue card scores. |

## Dungeons

Left-click **Dungeons** for the game finder or right-click for the Ledger browser and Solo options. The equivalent commands are `/ledger finder` and `/ledger dungeons`. The finder eye on the minimap retains the game's menu, including Leave Dungeon when available.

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

WoW writes character data on logout or UI reload to `WTF\Account\<account>\<realm>\<character>\SavedVariables\EchoLedger.lua`. Back up this file with WoW closed before replacing or resetting profiles. The fight archive grows with completed encounters. Removing the addon directory does not require deleting the saved data.

See [Maintenance and testing](DEVELOPMENT.md) for the code map, package build and validation checklist.

## Reporting a problem

Open an issue with your class, the panel affected, steps to reproduce and what you expected to happen. For performance issues, include a short summary from `/ledger lag`. Remove character names, private messages and account information from screenshots and logs.

Echo Ledger is a community addon. Ebonhold features depend on the server and its client modules. The fallback boss list uses the [Project Ebonhold database](https://www.project-ebonhold.com/support/database/bosses).
