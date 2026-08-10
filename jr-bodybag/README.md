# jr-bodybag

Bodybag → (optional CK) → burn → ashes → op pack, for Qbox + ox_inventory + ox_lib + randol_medical.

## Install

1. Drop this folder in `resources/[local]/jr-bodybag`.
2. Add the items from `items_reference.lua` to `ox_inventory/data/items.lua`
   (skip `gasoline`/`lighter` if you already have them — just match the names).
3. Add art for `bodybag.png`, `ashes.png`, `op_pack.png` (and gasoline/lighter
   if new) to `ox_inventory/web/images/`.
4. `ensure jr-bodybag` after `ox_lib`, `ox_inventory`, `oxmysql`, `randol_medical`, `qbx_core`.
5. In `server.cfg`, grant the admin ace, e.g.:
   ```
   add_ace group.admin command.cancelbodybag allow
   add_ace group.admin command.ckplayer allow
   ```
6. **Before enabling `Config.CKEnabled`**, open `config.lua` and fill in
   `Config.CKTables` with every table in your database that stores rows
   against `citizenid`. This is the one part that's genuinely
   server-specific — I seeded it with the obvious Qbox tables, but any
   third-party resource you run (garages, houses, gangs, phone, etc.)
   needs its own line or those rows get orphaned instead of cleaned up.

## How it plays out

1. Player uses **bodybag** on a downed (`laststand`) player within range.
   A progress bar runs; anyone standing near the bagger can run
   `/interruptbodybag` to cancel it.
2. On success, the target's ped is frozen/hidden and a physical bodybag
   prop is spawned. If `Config.CKEnabled` is on and the bagger has
   permission (`Config.CKPermission`), they're prompted to permanently
   kill the character — this purges `Config.CKTables` and drops their
   session.
3. If CK wasn't used, the bagged player stays frozen until an admin runs
   `/cancelbodybag [serverId]`, which releases them and removes the prop.
4. Once a body is CK'd (or otherwise no longer tied to a live player),
   anyone holding **gasoline + lighter** can burn the prop. Same
   interrupt rules apply. Burning yields `Config.AshesYield` **ashes**.
5. Using **ashes** with `Config.AshesPerOpPack` or more in inventory
   offers to craft `Config.OpPackYield` **op_pack**(s).
6. Using **op_pack** runs a smoke animation and fires
   `jr-bodybag:server:finishSmoke` — hook your hunger/stress/status
   exports there (`server/main.lua`, bottom of the item registration
   section) since that's specific to whatever status script you're on.

## Notes / things to double check against your actual setup

- The downed check reads `Player(id).state.laststand` /
  `Player(id).state.dead`, which matches randol_medical's Qbox
  installation snippet. If your version of randol_medical uses different
  statebag keys, update `Config.DownedStateKeys`.
- Interrupting an in-progress action uses `exports.ox_lib:progressCancel()`
  triggered remotely — confirm this export name matches your installed
  ox_lib version.
- The smoke "high" effect currently just toggles a native screen effect
  (`DrugsMichaelAliensFight`) for `Config.OpPack.highDurationMs`. Swap
  this for whatever screen-fx/status resource you're already using for
  other drugs so it's consistent.
- Gasoline/lighter are wired as "either one triggers a burn attempt if
  you're holding both" — if those items already do something else on
  your server (e.g. actual vehicle refueling), you'll want to gate this
  behind proximity to a bag prop more explicitly, or swap to a dedicated
  combo item instead of hijacking existing ones.
