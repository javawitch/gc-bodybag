--[[
    Paste these into your ox_inventory/data/items.lua.
    Skip 'gasoline' and 'lighter' if you already have them defined —
    just make sure their item names match exactly what's used in
    server/main.lua (RegisterBurnTrigger calls).
]]

['bodybag'] = {
    label = 'Bodybag',
    weight = 2500,
    stack = true,
    close = true,
    description = 'Heavy duty. Zips all the way.',
    client = {
        image = 'bodybag.png',
    },
},

['gasoline'] = {
    label = 'Gasoline',
    weight = 1000,
    stack = true,
    close = true,
    description = 'Flammable.',
    client = {
        image = 'gasoline.png',
    },
},

['lighter'] = {
    label = 'Lighter',
    weight = 50,
    stack = true,
    close = true,
    description = 'Click click.',
    client = {
        image = 'lighter.png',
    },
},

['ashes'] = {
    label = 'Ashes',
    weight = 10,
    stack = true,
    close = true,
    description = "All that's left.",
    client = {
        image = 'ashes.png',
    },
},

['op_pack'] = {
    label = 'Op Pack',
    weight = 50,
    stack = true,
    close = true,
    description = 'Handle with care.',
    client = {
        image = 'op_pack.png',
    },
},
