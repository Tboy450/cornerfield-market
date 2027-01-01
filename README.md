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
4. Close to review revenue, cost of goods, purchases, wages, and walkouts.
5. Start the next day. Cash and unsold stock carry forward.

From day 2:

- Several neighbors can shop at once. Each has a short list and a highest price they will pay.
- Checkout serves the front of the line. Shoppers who wait too long leave and return their goods.
- The staff board by Receiving hires a stock clerk for $18.00. The clerk collects deliveries and stocks shelves while you run the floor, and waits if you are standing at Receiving. The hire lasts one day.

Saves use `user://cornerfield-save.json`. Version 1–3 saves still load: later goods arrive empty, and clerk wages start at zero.

## Project layout

- `scripts/retail_state.gd` — stock, prices, integer-cent accounts, saves
- `scripts/store.gd` — store scene, tutorial shopper, neighborhood floor, clerk
- `scripts/neighborhood.gd` — day-2 shopper profiles, price limits, and dayparts
- `scripts/store_routes.gd` — walkable routes around store colliders
- `assets/generated/` — store shell, shelves, checkout, and product packaging
- `tests/` — headless engine checks

The source art tools referenced by older commits are not in this repository. The playable build uses the generated GLB assets already committed here.
