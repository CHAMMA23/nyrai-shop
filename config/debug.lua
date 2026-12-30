return {
    components = {
        [1] = {
            fov = 30,
            rotation = vec3(0, 0, 145),
            zPos = 0.65,
            name = 'Masks',
        },
        [3] = {
            fov = 20,
            rotation = vec3(0, 0, 250),
            zPos = -0.09,
            name = 'Torsos',
            rect = {
                {
                    x = 0.5,
                    y = 0.295,
                    width = 1.0,
                    height = 0.19,
                },
                {
                    x = 0.83,
                    y = 0.5,
                    width = 0.45,
                    height = 1.0,
                },
            },
        },
        [4] = {
            fov = 60,
            rotation = vec3(0, 0, 180),
            zPos = -0.46,
            name = 'Legs',
        },
        [5] = {
            fov = 45,
            rotation = vec3(0, 0, 0),
            zPos = 0.3,
            name = 'Bags',
        },
        [6] = {
            fov = 40,
            rotation = vec3(0, 0, 145),
            zPos = -0.85,
            name = 'Shoes',
        },
        [7] = {
            fov = 45,
            rotation = vec3(0, 0, 180),
            zPos = 0.3,
            name = 'Accessories',
        },
        [8] = {
            fov = 45,
            rotation = vec3(0, 0, 180),
            zPos = 0.3,
            name = 'Undershirts',
        },
        [9] = {
            fov = 60,
            rotation = vec3(0, 0, 180),
            zPos = 0.26,
            name = 'Body Armors',
        },
        [11] = {
            fov = 55,
            rotation = vec3(0, 0, 180),
            zPos = 0.26,
            name = 'Tops',
        },
    },
    props = {
        [0] = {
            fov = 30,
            rotation = vec3(0, 0, 120),
            zPos = 0.75,
            name = 'Hats',
        },
        [1] = {
            fov = 20,
            rotation = vec3(0, 0, 120),
            zPos = 0.7,
            name = 'Glasses',
        },
        [2] = {
            fov = 20,
            rotation = vec3(0, 0, 237.5),
            zPos = 0.675,
            name = 'Ears',
        },
        [6] = {
            fov = 20,
            rotation = vec3(0, 0, 59),
            zPos = 0.03,
            name = 'Watches',
            rect = {
                {
                    x = 0.5,
                    y = 0.575,
                    width = 0.05,
                    height = 0.2,
                },
            },
        },
        [7] = {
            fov = 20,
            rotation = vec3(0, 0, 240),
            zPos = 0.03,
            name = 'Bracelets',
            rect = {
                {
                    x = 0.53,
                    y = 0.275,
                    width = 0.15,
                    height = 0.8,
                },
            },
        },
    },
    categories = {
        ['shirts'] = {
            components = { 'jbib', 'accs' },
            needsArmType = true,
        },
        ['pants'] = {
            components = { 'lowr', 'decl' },
        },
        ['shoes'] = {
            components = { 'feet' },
        },
        ['masks'] = {
            components = { 'berd' },
        },
        ['hats'] = {
            props = { 'hat' },
        },
        ['chains'] = {
            components = { 'teef' },
        },
        ['vests'] = {
            components = { 'task' },
        },
        ['glasses'] = {
            props = { 'eyes' },
        },
        ['watches'] = {
            props = { 'watch' },
        },
        ['bracelets'] = {
            props = { 'bracelet' },
        },
        ['bags'] = {
            components = { 'hand' },
        },
    },
    rarities = {
        'common',
        'uncommon',
        'rare',
        'epic',
        'legendary',
        'mythical',
        'gang',
        'event',
        'battlepass',
    },
    editableArmTypes = {
        ['male'] = 'male_default',
        ['female'] = 'female_default',
    },
    ignoredEditArms = {
        'fat_full_body',
        'skinny_full_body',
    },
}
