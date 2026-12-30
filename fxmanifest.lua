fx_version 'cerulean'
game 'gta5'

name 'shop'
description 'NYRA-I shop'
version '1.0.0'

dependencies {
    'gangclothing',
    'ox_lib',
    'core',
}

shared_scripts {
    '@ox_lib/init.lua',
    'shared/catalog.lua',
    'shared/clothing.lua',
    'shared/profile.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/queenperks.lua',
}

client_scripts {
    '@core/client/init.lua',
    'client/clothing.lua',
    'client/preview.lua',
    'client/profile.lua',
    'client/shop.lua',
    'client/sounds.lua',
    'client/integration.lua',
    'client/backgrounds.lua',
}

files {
    'config/**/*.lua',
    'shared/*.lua',
    'images/*.png',
    'scenes/*',
}

lua54 'yes'
use_experimental_fxv2_oal 'yes'
