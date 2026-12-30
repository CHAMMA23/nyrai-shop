local slots = require 'config.skin-slots'
local weaponsConfig = require 'config.weapons' ---@type ShopWeaponsConfig
local skinBasesConfig = require 'config.skinbases' ---@type ShopSkinBasesConfig
local soundsConfig = require 'config.sounds' ---@type ShopSoundsConfig
local smokeConfig = require '@core.data.smokes'
local vehiclesConfig = require 'config.vehicles' ---@type ShopVehiclesConfig

local playerState = LocalPlayer.state

local ui = exports.ui
local core = exports.core

exports('GetSkinsForWeapon', function(baseWeaponName)
    local weaponIds, liveryIds, favorited =
        lib.callback.await('shop:server:getOwnedSkins', nil, baseWeaponName)

    local skins = {}

    for _, weaponId in pairs(weaponIds) do
        local weaponData = weaponsConfig[weaponId] or smokeConfig.items[weaponId]
        if weaponData then
            table.insert(skins, {
                skinId = weaponId,
                label = weaponData.name,
                rarity = weaponData.rarity,
                imageKey = weaponData.image,
            })
        end
    end

    for _, liveryId in pairs(liveryIds) do
        local vehicleData = vehiclesConfig[liveryId]
        if vehicleData then
            table.insert(skins, {
                skinId = liveryId,
                label = vehicleData.name,
                rarity = vehicleData.rarity,
                imageKey = vehicleData.image,
            })
        end
    end

    SortByRarity(skins)

    table.insert(skins, 1, {
        skinId = 'default',
        label = 'DEFAULT',
        rarity = 'common',
        imageKey = (
            skinBasesConfig.vehicles[baseWeaponName] and 'vehicles/'
            or baseWeaponName == smokeConfig.base and 'smokes/'
            or 'weapons/'
        )
            .. baseWeaponName:lower()
            .. '.webp',
    })

    return skins, favorited or {}
end)

---@param outTable table[]
---@param weaponId string
---@param name string
local function insertIntoInitData(outTable, weaponId, name)
    table.insert(outTable, {
        name = weaponId,
        label = name,
    })
end

---@param itemId string
exports('previewStoreAudio', function(itemId)
    local soundData = soundsConfig[itemId]
    if not soundData then
        return false
    end

    ui:playAudio(soundData.audio, 0.2, true)
    return true
end)

CreateThread(function()
    while not playerState.uisReady do
        Wait(0)
    end

    while not playerState.isLoaded do
        Wait(0)
    end

    local skinsInitData = {
        pistols = {},
        rifles = {},
        other = {},
        vehicles = {},
        smokes = { { name = smokeConfig.base, label = 'Smoke Grenade' } },
    }

    for weaponId, baseData in pairs(skinBasesConfig.weapons) do
        if baseData.type == 'rifle' then
            insertIntoInitData(skinsInitData.rifles, weaponId, baseData.name)
        elseif baseData.type == 'pistol' then
            insertIntoInitData(skinsInitData.pistols, weaponId, baseData.name)
        else
            insertIntoInitData(skinsInitData.other, weaponId, baseData.name)
        end
    end

    for liveryId, name in pairs(skinBasesConfig.vehicles) do
        if IsModelInCdimage(joaat(liveryId)) then
            insertIntoInitData(skinsInitData.vehicles, liveryId, name)
        end
    end

    ui:setSkinsWeapons(skinsInitData)

    local playerData = core:GetPlayerData()
    local equippedSkins = {}

    for baseWeaponName, baseData in pairs(skinBasesConfig.weapons) do
        local categoryKey = 'other'
        if baseData.type == 'rifle' then
            categoryKey = 'rifles'
        elseif baseData.type == 'pistol' then
            categoryKey = 'pistols'
        end

        if categoryKey then
            local key = ('%s:%s'):format(categoryKey, baseWeaponName)
            local skinId = slots.selected(playerData.metadata, baseWeaponName)
            equippedSkins[key] = skinId or 'default'
        end
    end

    for vehicleId in pairs(skinBasesConfig.vehicles) do
        local key = ('vehicles:%s'):format(vehicleId)
        local skinId = playerData.metadata[GetSkinKey(vehicleId)]
        equippedSkins[key] = skinId or 'default'
    end

    local smokeId = playerData.metadata[GetSkinKey(smokeConfig.base)]
    equippedSkins['smokes:' .. smokeConfig.base] = smokeConfig.items[smokeId] and smokeId or 'default'
    ui:setEquippedSkins(equippedSkins)
end)

---@param spawncode string
---@return integer?
exports('GetSelectedLiveryIndex', function(spawncode)
    local playerData = core:GetPlayerData()

    local skinId = playerData.metadata[GetSkinKey(spawncode)]
    local vehicleData = vehiclesConfig[skinId]

    return vehicleData?.liveryIndex
end)

---@param vehicle integer
---@param spawncode string
exports('ApplySelectedVehicleSkin', function(vehicle, spawncode)
    local playerData = core:GetPlayerData()

    local skinId = playerData.metadata[GetSkinKey(spawncode)]
    local vehicleData = vehiclesConfig[skinId]

    if vehicleData then
        ApplyVehicleSkin(vehicle, vehicleData)
    end
end)

---@param vehicle integer
---@param vehicleItem ShopVehicle
function ApplyVehicleSkin(vehicle, vehicleItem)
    for extraId = 1, 13 do
        if DoesExtraExist(vehicle, extraId) and IsVehicleExtraTurnedOn(vehicle, extraId) then
            SetVehicleExtra(vehicle, extraId, true)
        end
    end

    if vehicleItem.enabledExtras then
        for _, extraId in pairs(vehicleItem.enabledExtras) do
            SetVehicleExtra(vehicle, extraId, false)
        end
    end

    SetVehicleLivery(vehicle, vehicleItem.liveryIndex)
end
