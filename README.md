# fx-garage

Garage resource for FiveM built on [fxkit](https://github.com/missending/fxkit) and [nui-kit](https://github.com/missending/nui-kit).

Public garages, job garages and an impound lot. Every action is checked on the server and vehicles are saved with oxmysql.

![menu](docs/screenshots/menu.png)

## Install

Needs oxmysql, fxkit and OneSync.

```sh
cd fx-garage/web
npm install
npm run build
```

```cfg
ensure oxmysql
ensure fxkit
ensure fx-garage
```

Tables are created on first start.

Give yourself a car from the console with `garage:give <id> sultan`.

## Config

Edit `config.lua`. A garage looks like this:

```lua
{
    id = 'legion',
    label = 'Legion Square',
    type = 'public',
    coords = vector3(215.8, -810.1, 30.7),
    radius = 12.0,
    vehicleTypes = { 'car', 'motorcycle' },
    spawnPoints = { vector4(222.1, -801.6, 30.5, 158.0) },
    blip = { sprite = 357, color = 3, scale = 0.7 },
}
```

Job garages also take `job` and `minGrade`.

You need at least one garage with `type = 'impound'`.

## Exports

```lua
local plate = exports['fx-garage']:addVehicle(identifier, 'sultan', { garage = 'legion' })
exports['fx-garage']:getVehicles(identifier)
exports['fx-garage']:setState(plate, 'impounded', 'impound', 'Left in the river')
```

Run the Lua tests with `lua tests/run.lua`.

Run `npm run dev` in `web/` to work on the UI in a browser.

MIT
