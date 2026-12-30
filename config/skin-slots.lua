-- Locker choices describe cosmetic slots; match loadouts retain their native bases.
local aliases = {
    WEAPON_NVMCARBINERIFLE = 'WEAPON_CARBINERIFLE',
    WEAPON_NVMCOMBATPISTOL = 'WEAPON_COMBATPISTOL',
    WEAPON_NVMAPPISTOL = 'WEAPON_COMBATPISTOL',
    WEAPON_APPISTOL = 'WEAPON_COMBATPISTOL',
    WEAPON_NVMSTONEHATCHET = 'WEAPON_STONE_HATCHET',
}
local slots = {}
function slots.base(base)
    return aliases[base] or base
end
function slots.selected(metadata, base)
    base = slots.base(base)
    local selected = metadata['skin:' .. base]
    -- Read the old AP selection until the player saves a shared pistol choice.
    if selected == nil and base == 'WEAPON_COMBATPISTOL' then
        selected = metadata['skin:WEAPON_APPISTOL']
    end
    return selected or 'default'
end
return slots
