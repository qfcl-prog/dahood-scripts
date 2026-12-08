# Da Hood Scripts

Two standalone scripts. No dependencies between them.

| File | What it is |
| --- | --- |
| `DaHoodOperator.lua` | All-in-one combat suite: silent aim, aimlock, kill aura, ESP, movement, gun mods, target sidebar, whitelist, teleport presets, auto gear |
| `AutoFarm.lua` | One-button auto farmer: bank heist + vault blow/safes, cash/drops, bounty hunting, gun/ammo buying, whitelisted-farmer coordination, server hop when dry |
| `Loader.lua` | Tiny loader that fetches a script from this repo |

## Run it

Raw URLs:

- Farmer: `https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/AutoFarm.lua`
- Main: `https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/DaHoodOperator.lua`
- Loader: `https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/Loader.lua`

One line for the farmer:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/AutoFarm.lua"))()
```

One line for the main suite:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/DaHoodOperator.lua"))()
```

Or use the loader and set `MODE`:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/qfcl-prog/dahood-scripts/main/Loader.lua"))()
```

Put the loader line in your executor's auto-execute box and it updates whenever this repo changes.

## Farmer coordination

Set the same list on every farm account so only one stays per server:

```lua
farmers = { "AltAccountName", "123456789" },
mainFarmer = "MainAccountName",
```

Or at runtime: `getgenv().DHFARM_AddFarmer("Name")`.

Recently visited servers are stored in `dhfarm_visited.txt` so hops never repeat one.
