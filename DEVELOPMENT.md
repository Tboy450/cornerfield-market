# Cornerfield Market development record

Signed: Grok  
Date: 2027-01-01

This repository is the Godot retail game. The Rojo/Roblox retail project is separate and is not modified here.

## Direction

The long-term game is a retail simulator: register work, customer traffic, freight, staffing, and store accounts. Those systems should share one ledger and one store scene, and a later milestone can add co-op roles on the same state.

This record separates what is playable now from what is still planned.

## Playable now

- Day 1 tutorial: order, receive, stock, open, serve, close.
- Day 2 neighborhood shift: shopping lists, price limits, queues, walkout reasons, and a one-day stock clerk.
- Checkout 01 is a register session, not a one-button sale.
  - The first use opens the till with a $200.00 float.
  - Each unit must be scanned. The last scan can be voided.
  - Some neighbors offer coupon `CORNER10` after scanning, which takes 10% off.
  - Cash customers tender the smallest bill that covers the total. The sale finishes only after exact change.
  - Card customers approve the amount due.
  - Some customers ask to pay by card or cash. Matching that request changes the day's satisfaction count.
  - The last completed sale can be returned when nobody is waiting, if the shelf has room.
  - Closing the store closes the till. The day-2 report shows cash sales, card sales, expected drawer cash, and satisfaction.
- Saves are version 5. Older saves still load. Earlier revenue is treated as cash sales.
- Store readability pass: entrance and receiving signs face the aisle, unused gondolas read as open fixtures, a waiting delivery shows a crate, shoppers pause briefly at a shelf and turn toward their path, and unchanged stock is not rebuilt on every HUD refresh.
- Version-3 saves from `main` migrate to version 5. The register can give exact change in one action. Shoppers pause instead of walking through each other.
- Pull requests run the headless Godot suite. Windows export steps are in `README.md`.
- Backroom freight: a collected case can be stored, counted, and taken back out. Honey, oats and beans expire. Counting a last-day shelf can pull one damaged unit for the waste bin.
- The GitHub Actions check did not start on the previous push because the account is locked for billing. The workflow itself is unchanged.

## Architecture

| Script | Owns |
| --- | --- |
| `scripts/retail_state.gd` | Stock, prices, integer-cent cash, till totals, refunds, saves |
| `scripts/pos_session.gd` | Scan, void, coupon, tender, change, and card approval for one basket |
| `scripts/pos_panel.gd` | Register screen and buttons |
| `scripts/store.gd` | Scene, shoppers, clerk, and register interaction |
| `scripts/neighborhood.gd` | Day-2 shopper profiles, including pay preference and coupons |

Money settles only in `retail_state.gd`, and only after the POS session is paid. A coupon lowers revenue to the charged total so cash still reconciles.

## Not yet built

- Carts, shelf rotation, shift schedules, maintenance, and cleanliness
- Shift schedules, task boards, training, maintenance, and cleanliness
- Store upgrades and longer demand progression
- Shoppers avoiding each other
- Co-op roles
- Human playtest of the register loop

## Checks

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

Run that from a folder whose parent can hold `builds/`.
