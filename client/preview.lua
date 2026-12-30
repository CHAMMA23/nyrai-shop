local previewConfig = require 'config.preview' ---@type ShopPreviewConfig
local weaponConfig = require 'config.weapons' ---@type ShopWeaponsConfig
local baseWeapons = (require '@core.data.skin-bases').weapons
local itemsConfig = require 'config.items' ---@type ShopItemsConfig
local clothingDataConfig = require 'config.clothing.data' ---@type ShopClothingDataConfig
local vehiclesConfig = require 'config.vehicles' ---@type ShopVehiclesConfig

local ui = exports.ui
local appearance = exports.appearance
local devmenu = exports.devmenu

local inPreview = false
local previewGeneration = 0
local timecycleCreated = false
local hasDoubleNew = false

local targetCoords = vector3(0.0, 0.0, 0.0)

---@type vector3[]
local box = {
    vector3(0.0, 0.0, 0.0),
    vector3(0.0, 0.0, 0.0),
    vector3(0.0, 0.0, 0.0),
    vector3(0.0, 0.0, 0.0),
}

---@type ShopPreviewType?
local previewType = nil

---@type string?
local previewWeaponName = nil
local previewModelRequestId = 0
---@type string?
local previewClothingItemId = nil

local previewEntity = 0
local camera = 0

local isDebug = false
local lastDebugRotateTime = 0

local function previewThread(request)
    while inPreview and request == previewGeneration do
        local offset = 0.0

        DisableControlAction(0, 34, true)
        if IsDisabledControlPressed(0, 34) then
            offset += 100.0 * GetFrameTime()
        end

        DisableControlAction(0, 35, true)
        if IsDisabledControlPressed(0, 35) then
            offset -= 100.0 * GetFrameTime()
        end

        if offset ~= 0.0 then
            SetEntityHeading(previewEntity, GetEntityHeading(previewEntity) + offset)
        end

        if isDebug and previewType == 'weapon' and previewEntity ~= 0 then
            local w = 1749 / 2560
            local h = 1142 / 1440
            DrawRect(0.5, 0.5, w, h, 255, 0, 0, 50)

            devmenu:drawEntityBox(previewEntity)

            local currentTime = GetGameTimer()
            if currentTime - lastDebugRotateTime > 750 then
                local rotation = GetEntityRotation(previewEntity)
                SetEntityRotation(
                    previewEntity,
                    rotation.x,
                    rotation.y,
                    math.fmod(rotation.z + 45.0, 360.0),
                    2,
                    true
                )
                lastDebugRotateTime = currentTime
            end
        else
            -- The NUI preview shader keys out black. Lobby artwork here becomes
            -- an opaque rectangle around the ped/weapon inside the menu canvas.
            DrawPoly(
                box[1].x,
                box[1].y,
                box[1].z,
                box[2].x,
                box[2].y,
                box[2].z,
                box[4].x,
                box[4].y,
                box[4].z,
                0,
                0,
                0,
                255
            )
            DrawPoly(
                box[4].x,
                box[4].y,
                box[4].z,
                box[3].x,
                box[3].y,
                box[3].z,
                box[1].x,
                box[1].y,
                box[1].z,
                0,
                0,
                0,
                255
            )
        end

        Wait(0)
    end
end

---@param isPauseClose boolean
local function stopPreview(isPauseClose)
    previewModelRequestId = previewModelRequestId + 1
    previewGeneration = previewGeneration + 1
    if not inPreview then
        return
    end

    if ui:isPauseMenuVisible() and not isPauseClose then
        TriggerScreenblurFadeIn(0)
    end

    ClearTimecycleModifier()
    ui:resetTime()
    ui:resetWeather()

    RenderScriptCams(false, false, 0, false, false)
    SetCamActive(camera, false)
    DestroyCam(camera, true)
    camera = 0

    DeleteObject(previewEntity)
    DeleteEntity(previewEntity)
    previewEntity = 0

    previewWeaponName = nil
    previewClothingItemId = nil

    inPreview = false
    isDebug = false
    TriggerEvent('shop:inPreview', false)
end

local function startPreview()
    if inPreview then
        hasDoubleNew = true
        stopPreview(false)
    end

    local pedCoords = GetEntityCoords(cache.ped, true)
    local boxCoords = vector3(pedCoords.x, pedCoords.y, 750.0)

    targetCoords = boxCoords + previewConfig.forward * -5.0

    camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    RenderScriptCams(true, false, 0, false, false)

    box = {
        boxCoords + previewConfig.up * 40.0 + previewConfig.right * 40.0,
        boxCoords + previewConfig.up * -40.0 + previewConfig.right * 40.0,
        boxCoords + previewConfig.up * 40.0 + previewConfig.right * -40.0,
        boxCoords + previewConfig.up * -40.0 + previewConfig.right * -40.0,
    }

    if not timecycleCreated then
        CreateTimecycleModifier(previewConfig.tcName)

        for _, modifierVar in pairs(previewConfig.tcVars) do
            SetTimecycleModifierVar(previewConfig.tcName, modifierVar[1], modifierVar[2], modifierVar[3])
        end

        timecycleCreated = true
    end

    SetTimecycleModifier(previewConfig.tcName)
    SetTimecycleModifierStrength(1.0)

    ui:setTime(16)
    ui:setWeather('CLEAR')

    if IsScreenblurFadeRunning() then
        DisableScreenblurFade()
    else
        TriggerScreenblurFadeOut(0)
    end

    inPreview = true
    TriggerEvent('shop:inPreview', true)
    previewGeneration = previewGeneration + 1
    local request = previewGeneration
    Citizen.CreateThreadNow(function()
        previewThread(request)
    end)
end

---@param modelHashOverride integer?
---@param copyPreviousHeading boolean?
local function setupPed(modelHashOverride, copyPreviousHeading)
    local previousHeading = GetEntityHeading(previewEntity)

    if previewEntity ~= 0 then
        DeleteEntity(previewEntity)
        previewEntity = 0
    end

    if modelHashOverride then
        local requestId = previewModelRequestId
        lib.requestModel(modelHashOverride)
        if not inPreview or requestId ~= previewModelRequestId then
            SetModelAsNoLongerNeeded(modelHashOverride)
            return
        end
        previewEntity = CreatePed(0, modelHashOverride, 0.0, 0.0, 0.0, 0.0, false, false)
        SetModelAsNoLongerNeeded(modelHashOverride)
    else
        previewEntity = ClonePed(cache.ped, false, false, false)
    end

    SetEntityCoords(previewEntity, targetCoords.x, targetCoords.y, targetCoords.z, true, false, false, false)
    FreezeEntityPosition(previewEntity, true)

    if copyPreviousHeading then
        SetEntityHeading(previewEntity, previousHeading)
    else
        SetEntityHeading(previewEntity, previewConfig.heading + 170.0)
    end

    local cameraCoords = targetCoords + previewConfig.forward * -5.0 + previewConfig.up * 1.4
    SetCamCoord(camera, cameraCoords.x, cameraCoords.y, cameraCoords.z)
    SetCamFov(camera, 30.0)
    PointCamAtEntity(camera, previewEntity, 0.0, 0.0, 0.0, true)

    previewType = 'ped'
end

local function setupVehicle()
    local cameraCoords = targetCoords + previewConfig.forward * -5.0 + previewConfig.up * 1.5
    SetCamCoord(camera, cameraCoords.x, cameraCoords.y, cameraCoords.z)
    SetCamFov(camera, 70.0)

    previewType = 'vehicle'
end

local function setupWeapon()
    local cameraDistance = 5.0
    local cameraHeight = -0.1

    if previewEntity ~= 0 then
        local max = select(2, GetModelDimensions(GetEntityModel(previewEntity)))
        cameraHeight = max.z - 0.05

        local weaponData = weaponConfig[previewWeaponName] or baseWeapons[previewWeaponName]
        if weaponData and weaponData.type == 'pistol' then
            cameraHeight -= 0.04
            cameraDistance -= 1.5
        end
    end

    local cameraCoords = targetCoords
        + previewConfig.forward * -cameraDistance
        + previewConfig.up * cameraHeight
    SetCamCoord(camera, cameraCoords.x, cameraCoords.y, cameraCoords.z)
    SetCamFov(camera, previewConfig.weaponFov)
    SetCamRot(camera, 0.0, 0.0, 0.0, 2)

    previewType = 'weapon'
end

---@param type ShopPreviewType
exports('startPreview', function(type)
    if type == 'ped-naked' then
        startPreview()
        setupPed()
        PrepareTattooPreview(previewEntity)
        return
    end
    startPreview()
    if type == 'ped' then
        setupPed()
    elseif type == 'vehicle' then
        setupVehicle()
    elseif type == 'weapon' then
        setupWeapon()
    end
end)

---@param isPauseClose boolean
exports('stopPreview', function(isPauseClose)
    if hasDoubleNew then
        hasDoubleNew = false
    else
        stopPreview(isPauseClose)
    end
end)

---@param baseWeaponName string
---@param skinId string
exports('previewWeaponSkin', function(baseWeaponName, skinId)
    if (require 'config.skinbases').vehicles[baseWeaponName] then
        return
    end
    if not inPreview or previewType ~= 'ped' then
        return
    end

    if baseWeaponName == (require '@core.data.smokes').base then
        skinId = baseWeaponName
    end

    if not skinId or skinId == 'default' then
        skinId = baseWeaponName
    end

    local weaponHash = joaat(skinId)
    GiveWeaponToPed(previewEntity, weaponHash, 100, false, true)
    SetCurrentPedWeapon(previewEntity, weaponHash, true)
end)

local function applyPedDefaults()
    for _, itemIds in pairs(clothingDataConfig.defaults) do
        for _, itemId in pairs(itemIds) do
            ApplyClothingItemToPed(previewEntity, itemId)
        end
    end
end

---@param itemId string
local function previewClothingItem(itemId)
    local itemData = itemsConfig[itemId]
    if itemData.category == 'clothing' then
        applyPedDefaults()
        ApplyClothingItemToPed(previewEntity, itemId)
    elseif itemData.category == 'outfits' then
        applyPedDefaults()
        if itemData.linkedItems then
            for _, linkedItemId in pairs(itemData.linkedItems) do
                ApplyClothingItemToPed(previewEntity, linkedItemId)
            end
        end
    end
    previewClothingItemId = itemId
end

---@param weaponName string
local function previewWeaponItem(weaponName)
    if not weaponConfig[weaponName] and not baseWeapons[weaponName] then
        return
    end

    if previewEntity ~= 0 then
        DeleteEntity(previewEntity)
        previewEntity = 0
    end

    previewWeaponName = weaponName

    local requestId = previewModelRequestId + 1
    previewModelRequestId = requestId

    local weaponHash = joaat(weaponName)

    local startTime = GetGameTimer()
    while true do
        if
            GetGameTimer() - startTime > 30000
            or requestId ~= previewModelRequestId
            or not previewWeaponName
        then
            RemoveWeaponAsset(weaponHash)
            return
        end

        RequestWeaponAsset(weaponHash, 31, 1)
        if HasWeaponAssetLoaded(weaponHash) then
            break
        end

        Wait(0)
    end

    previewEntity =
        CreateWeaponObject(weaponHash, 0, targetCoords.x, targetCoords.y, targetCoords.z, true, 1.0, 0)
    FreezeEntityPosition(previewEntity, true)
    SetEntityRotation(previewEntity, 0.0, -30.0, previewConfig.heading + 180.0, 2.0, true)
    SetEntityCoordsNoOffset(
        previewEntity,
        targetCoords.x,
        targetCoords.y,
        targetCoords.z,
        false,
        false,
        false
    )

    RemoveWeaponAsset(weaponHash)
    setupWeapon()
end

local function previewVehicleItem(itemId)
    local vehicleItem = vehiclesConfig[itemId]
    if not vehicleItem then
        return
    end

    if previewEntity ~= 0 then
        DeleteEntity(previewEntity)
        previewEntity = 0
    end

    local requestId = previewModelRequestId + 1
    previewModelRequestId = requestId

    local modelHash = GetHashKey(vehicleItem.spawncode)

    local startTime = GetGameTimer()
    while true do
        if GetGameTimer() - startTime > 30000 or requestId ~= previewModelRequestId then
            SetModelAsNoLongerNeeded(modelHash)
            return
        end

        RequestModel(modelHash)
        if HasModelLoaded(modelHash) then
            break
        end

        Wait(0)
    end

    previewEntity = CreateVehicle(
        modelHash,
        targetCoords.x,
        targetCoords.y,
        targetCoords.z,
        previewConfig.heading + 135.0,
        false,
        false
    )
    SetModelAsNoLongerNeeded(modelHash)

    FreezeEntityPosition(previewEntity, true)
    SetModelAsNoLongerNeeded(modelHash)
    SetVehicleLivery(previewEntity, vehicleItem.liveryIndex)

    ApplyVehicleSkin(previewEntity, vehicleItem)

    PointCamAtEntity(camera, previewEntity, 0.0, 0.0, 0.0, true)
end

---@param itemId string
exports('previewShopItem', function(itemId)
    if not inPreview then
        return
    end

    if previewType == 'ped' then
        previewClothingItem(itemId)
    elseif previewType == 'weapon' then
        previewWeaponItem(itemId)
    elseif previewType == 'vehicle' then
        previewVehicleItem(itemId)
    end
end)

exports('switchPreviewGender', function()
    if not inPreview or previewType ~= 'ped' or not previewClothingItemId then
        return
    end

    local isPreviewMale = appearance:getPedDecorationType(previewEntity) == 'male'
    local isPlayerMale = appearance:getPedDecorationType(cache.ped) == 'male'

    if isPreviewMale then
        setupPed(isPlayerMale and `mp_f_freemode_01` or nil, true)
    else
        setupPed(isPlayerMale and nil or `mp_m_freemode_01`, true)
    end

    previewClothingItem(previewClothingItemId)
end)

---@param changeAmount integer
exports('rotatePreviewEntity', function(changeAmount)
    if not inPreview then
        return
    end

    if previewType == 'weapon' then
        local rotation = GetEntityRotation(previewEntity, 2)
        SetEntityRotation(previewEntity, rotation.x, rotation.y, rotation.z + changeAmount, 2, true)
    else
        SetEntityHeading(previewEntity, GetEntityHeading(previewEntity) + changeAmount)
    end
end)

---@param changeAmount integer
exports('rollPreviewEntity', function(changeAmount)
    if not inPreview then
        return
    end

    local rotation = GetEntityRotation(previewEntity, 2)
    if changeAmount < 0.0 then
        if rotation.x < -40.0 then
            return
        end
    else
        if rotation.x > 40.0 then
            return
        end
    end

    SetEntityRotation(previewEntity, rotation.x + changeAmount, rotation.y, rotation.z, 2, true)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource then
        stopPreview(true)
        ClearFocus()
    end
end)

---@param type ShopPreviewType
---@return integer
function GetPreviewEntity(type)
    if previewType == type then
        return previewEntity
    end
    return 0
end

---@param enabled boolean
function SetPreviewDebug(enabled)
    isDebug = enabled
end

---@param outfit table
exports('setPreviewPedAppearance', function(outfit)
    if not inPreview or previewType ~= 'ped' then
        return
    end

    if GetEntityModel(previewEntity) ~= GetEntityModel(cache.ped) then
        setupPed()
    end

    appearance:setPedComponents(previewEntity, outfit.components)
    appearance:setPedProps(previewEntity, outfit.props)
end)

-- Terminal menu closes must bypass the overlapping React preview-mount guard.
exports('forceStopPreview', function(isPauseClose)
    hasDoubleNew = false
    TriggerEvent('shop:previewClosed')
    stopPreview(isPauseClose)
    ClearFocus()
end)

exports('getPreviewContext', function()
    if inPreview and previewEntity ~= 0 and DoesEntityExist(previewEntity) then
        return { entity = previewEntity, camera = camera, type = previewType }
    end
end)

exports('previewCosmeticWeapon', function(base)
    if not inPreview or previewType ~= 'weapon' then
        return false
    end
    previewWeaponItem(base)
    return exports.shop:getPreviewContext()
end)
