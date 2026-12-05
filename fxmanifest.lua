fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'fx-garage'
author 'missending'
version '0.1.0'
description 'Garage system built on fxkit and nui-kit'
repository 'https://github.com/missending/fx-garage'

shared_scripts {
    '@fxkit/import.lua',
    'config.lua',
    'shared/garage.lua',
    'shared/schema.lua',
}

client_scripts {
    'client/vehicle.lua',
    'client/nui.lua',
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/validation.lua',
    'server/db.lua',
    'server/main.lua',
}

ui_page 'web/dist/index.html'

files {
    'web/dist/index.html',
    'web/dist/assets/*',
    'locales/*.json',
    'sql/migrations/*.sql',
    'sql/migrations/index.json',
}

dependencies {
    'fxkit',
    'oxmysql',
}
