# Monetization

Robux offers live in `src/shared/Config/Monetization.luau`. Nothing is for sale until its `Id` is filled in: an offer with `Id = 0` is hidden in the shop and the server refuses to sell it. Prices in the config are the numbers shown to players; the real price is the one set in Creator Hub.

## What is sold

| Offer | Kind | Effect | Planned price |
| --- | --- | --- | --- |
| VIP (`vip`) | game pass | +15% added to the sale price bonus of every item (`VipSaleBonus`) | 399 R$ |
| Extra order slot (`orderSlot`) | game pass | +1 active order slot (`OrderSlots`) | 249 R$ |
| Auto-collect (`autoCollect`) | game pass | Quick collect works without the perk and from anywhere in the world (the proximity check is skipped) | 199 R$ |
| Coin packs (`coinsSmall`, `coinsMedium`, `coinsLarge`) | developer product | Coins worth 5, 25 or 100 current order prices, counted when the purchase is processed | 49 / 199 / 699 R$ |
| Drop effects (`effectConfetti`, `effectFrost`, `effectGold`) | developer product | Unlocks and selects the effect. The same effects can still be bought with coins | 99 / 129 / 149 R$ |

Containers are never sold for Robux, and purchased coins do not count towards the lifetime ranking.

## Creator Hub setup

All nine offers exist in Creator Hub and their ids are in the config. The real Robux price and the icon are set in Creator Hub; keep the `Robux` field in the config equal to them, because the shop shows the config value. To add an offer: create the pass or developer product, add an entry with its id, and run `lune run tests/monetization.luau` (ids must be unique).

## How purchases are processed (server only)

- `MonetizationService` is the only script that sets `MarketplaceService.ProcessReceipt`.
- The client sends only an offer key (`shopBuy`). The server checks that the offer exists, has an id and is not owned, and then opens the Roblox purchase window itself.
- Developer products: the reward and the `PurchaseId` are written to the save together. The receipt is confirmed with `PurchaseGranted` only after `PlayerDataService:Flush` reached the DataStore. If the profile is not loaded or the save fails, the answer is `NotProcessedYet` and Roblox delivers the receipt again; a repeated receipt is never granted twice because its id is already in `Receipts` (the last 50 are kept).
- Game passes: ownership is checked with `UserOwnsGamePassAsync` when the player joins (3 attempts) and by `PromptGamePassPurchaseFinished` during a session. An owned pass is stored in `PlayerData.Passes`; a failed check never removes it.

## Save schema

Version 4 adds `Passes` (offer key → true) and `Receipts` (list of purchase ids). Version 3 saves migrate by filling both with empty tables.

## Not verified yet

Real purchases need a published place, real ids and Studio with test accounts. Check by hand: pass bought and kept after rejoin, a product bought once with the server shut down before the save, and the shop in the narrow window.
