fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'jr-bodybag'
author 'Built for Josie'
description 'Bodybag -> burn -> ashes -> op pack pipeline for Qbox + ox_inventory + ox_lib + randol_medical'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/ck.lua'
}

dependencies {
    'ox_lib',
    'ox_inventory',
    'oxmysql',
    'randol_medical',
    'qbx_core'
}
