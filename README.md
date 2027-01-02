# Cornerfield Market

Cornerfield Market is a standalone first-person retail store game in Godot. It was extracted from the Roblox retail game and now lives in this repository as its own project.

You order cases, collect them at Receiving, stock shelves, set prices, open the store, and run Checkout 01. Day 1 is a short tutorial shift. From day 2, neighbors arrive with shopping lists, compare prices, and queue. A long wait, an empty shelf, or a price above what that shopper will pay sends them out without a sale.

Checkout is a register session. Open the till, scan each item, then take cash and give exact change, or approve a card. See `DEVELOPMENT.md` for the current milestone and the longer simulation plan.

## Run

Godot 4.6 or newer, Compatibility renderer:

```bash
godot --path .
```

On first launch, Godot imports the files in `assets/generated/`.

Headless checks, from a folder whose parent can hold `builds/`:

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The scene prints `CORNERFIELD_SCENE_READY` and exits when started with `-- --verify-prototype`.

## Controls

| Key | Action |
| --- | --- |
| WASD | Move |
| Mouse | Look |
| E | Interact: collect, stock, open the till, start a sale, scan |
| Backspace | Void the last scanned item |
| C / K | Take cash or card at the register |
| Enter | Finish a paid sale |
| Exact change | On the register, fill the cash change due |
| 1–4 | Select beans, oats, soap, honey |
| B | Order a 12-unit case of the selected goods |
| [ / ] | Lower or raise the selected price by 10¢ |
| O | Open or close the store |
| N | Begin the next day after closing |
| R | Swap two empty shelves while the store is closed |
| H | Show or hide the first-day guide |
| F5 / F9 | Save or load |
| Esc | Pause, settings, and key bindings |
| Tab | Panel cursor |
| F2 | Compact or restore HUD panels |

Keys can be rebound from the pause menu. Esc, Tab, and F2 stay fixed.

## Day loop

1. Select goods and order a case. Delivery takes four seconds.
2. Collect the case at Receiving and stock the matching shelf.
3. Open the store. At Checkout 01, open the till, scan the basket, and take payment.
4. Optional: store a full case in the backroom, count a shelf with empty hands, and discard damaged goods at the waste bin.
5. Close to review revenue, cost of goods, purchases, wages, waste, and walkouts.
6. Start the next day. Cash and unsold stock carry forward. Expired shelf goods are written off overnight.

From day 2:

- Several neighbors can shop at once. Each has a short list and a highest price they will pay.
- Checkout serves the front of the line. Shoppers who wait too long leave and return their goods.
- The staff board by Receiving hires a stock clerk for $18.00. The clerk collects deliveries and stocks shelves while you run the floor, and waits if you are standing at Receiving. The hire lasts one day.

Saves use `user://cornerfield-save.json`. Saves from `main` are version 3. This branch loads them, keeps cash, stock, prices and shelf layout, and writes version 6. Clerk wages, till totals, backroom stock and waste start at zero.

Honey lasts 2 days on the shelf, oats 3, and beans 4. Soap does not expire. A shelf on its last day can show one damaged unit when counted.

## Tests and CI

Pull requests run `.github/workflows/godot-tests.yml`. Locally, from a folder whose parent can hold `builds/`:

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . -- --verify-prototype
```

## Windows export

The Windows Desktop preset writes `../builds/CornerfieldMarket.exe`. Export templates must match the Godot editor version. A missing-template error means the templates were never installed, which matches the December 17 note.

1. Install the same Godot version you will export with. This branch was checked with Godot 4.8.
2. In the editor, open **Editor → Manage Export Templates** and download the templates for that version. Or download `Godot_v4.8-stable_export_templates.tpz` from the [Godot 4.8 release](https://github.com/godotengine/godot/releases/tag/4.8-stable) and install it from that dialog.
3. From the project folder:

```bash
bash scripts/export-windows.sh
```

On Windows PowerShell, the same export is:

```powershell
godot --headless --path . --export-release "Windows Desktop" ..\builds\CornerfieldMarket.exe
```

The `.exe` is a local build artifact and is not committed.

## Project layout

- `scripts/retail_state.gd` — stock, prices, integer-cent accounts, saves
- `scripts/store.gd` — store scene, tutorial shopper, neighborhood floor, clerk
- `scripts/neighborhood.gd` — day-2 shopper profiles, price limits, and dayparts
- `scripts/store_routes.gd` — walkable routes around store colliders
- `assets/generated/` — store shell, shelves, checkout, and product packaging
- `tests/` — headless engine checks

The source art tools referenced by older commits are not in this repository. The playable build uses the generated GLB assets already committed here.
