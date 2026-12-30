local baseWeaponLabels = {
    WEAPON_COMBATPISTOL = 'Combat Pistol',
    WEAPON_CARBINERIFLE = 'Carbine Rifle',
    WEAPON_APPISTOL = 'AP Pistol',
}
---@type ShopWeaponsConfig
local weapons = {}

for id, weapon in pairs(require '@core.data.gang-weapons') do
    weapons[id] = { name = weapon.label, price = 0, rarity = 'rare', type = weapon.type,
        baseWeapon = weapon.baseWeapon, ace = weapon.ace, image = weapon.image,
        gang = weapon.gang, tags = { weapon.gang, 'Gang weapon' } }
end

for id, weapon in pairs(require 'config.agony-weapons') do weapons[id] = weapon end

for id, weapon in pairs(require 'config.animated-weapons') do
    weapons[id] = weapon
end

for _, weapon in pairs(weapons) do
    local tag = baseWeaponLabels[weapon.baseWeapon] or weapon.name

    if not weapon.tags then
        weapon.tags = { tag }
    else
        local hasTag = false

        for i = 1, #weapon.tags do
            if weapon.tags[i] == tag then
                hasTag = true
                break
            end
        end

        if not hasTag then
            weapon.tags[#weapon.tags + 1] = tag
        end
    end
end

return weapons
