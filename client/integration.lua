local emotes = require 'config.emotes'
local core, ui = exports.core, exports.ui
local slots, preview, cameraState = {}, false, nil

RegisterNetEvent('shop:setDailyCategories', function(data)
    ui:setShopDailyCategories(data)
end)
RegisterNetEvent('shop:setFavorites', function(data)
    ui:setFavoriteClothing(data)
end)

RegisterNetEvent('shop:setGifts', function(data)
    ui:setReceivedGifts(data)
end)
RegisterNetEvent('shop:setOwnedClothing', function(data)
    SetOwnedClothingItems(data)
end)
RegisterNetEvent('shop:setRefunds', function(data, tickets)
    ui:setRefundItems(data)
    ui:setNumRefundTokens(tickets)
end)

local function sendEmotes()
    local profile = core:GetPlayerData()
    if not profile or type(profile.metadata) ~= 'table' then
        return
    end
    slots = profile.metadata.emoteSlots or {}
    local owned = {}
    for id, emote in pairs(emotes) do
        owned[#owned + 1] =
            { emoteId = id, label = emote.label, rarity = 'common', image = 'emotes/' .. id .. '.svg' }
    end
    table.sort(owned, function(a, b)
        return a.label < b.label
    end)
    ui:setOwnedEmotes(owned)
    ui:setEquippedEmoteSlots(slots)
    ui:setEmoteSlotCount(8)
end

exports('getOwnedEmotes', function()
    local result = {}
    for id, emote in pairs(emotes) do
        result[#result + 1] =
            { emoteId = id, label = emote.label, rarity = 'common', image = 'emotes/' .. id .. '.svg' }
    end
    return result
end)
exports('getEquippedEmoteSlots', function()
    return slots
end)
exports('getEmoteSlotCount', function()
    return 8
end)
local function victoryPed()
    return GetResourceState('hopouts') == 'started' and exports.hopouts:getVictoryPed() or nil
end

exports('canUseEmotes', function()
    if not LocalPlayer.state.isLoaded then
        return false
    end
    if victoryPed() then return true end
    local podiumPed = GetResourceState('ranked') == 'started' and exports.ranked:getPodiumPed()
    if podiumPed and DoesEntityExist(podiumPed) then
        return true
    end
    return not LocalPlayer.state.isDead and not cache.vehicle and not IsPedArmed(cache.ped, 4)
end)
exports('equipEmoteSlot', function(index, id)
    local ok = lib.callback.await('shop:server:equipEmoteSlot', false, index, id)
    if ok then
        slots[tostring(index)] = id
        ui:setEquippedEmoteSlots(slots)
    end
    return ok
end)

local emoteRequests = {}
local playingEmotes = {}
local loadingEmotes = {}
local function stopPedEmote(ped)
    if not ped then
        return
    end
    emoteRequests[ped] = nil
    playingEmotes[ped] = nil
    TriggerEvent('shop:lobbyEmoteStateChanged', ped, false)
    loadingEmotes[ped] = nil
    if DoesEntityExist(ped) then
        ClearPedTasks(ped)
    end
end
exports('stopPedEmote', stopPedEmote)

local function playOnPed(ped, id, current)
    local emote = emotes[id]
    if not emote or not ped or ped == 0 or not DoesEntityExist(ped) then
        return false
    end
    local request = {}
    emoteRequests[ped] = request
    loadingEmotes[ped] = request
    if emote.dict then
        lib.requestAnimDict(emote.dict)
    end
    if loadingEmotes[ped] == request then
        loadingEmotes[ped] = nil
    end
    -- Animation dictionaries load asynchronously. Leaving/changing preview or
    -- choosing a newer emote must never animate a deleted or replacement ped.
    if emoteRequests[ped] ~= request or not DoesEntityExist(ped) or not current() then
        return false
    end
    ClearPedTasks(ped)
    if exports.ranked:isLobbyPed(ped) then
        RemoveAllPedWeapons(ped, true)
    end
    if emote.scenario then
        TaskStartScenarioInPlace(ped, emote.scenario, 0, true)
    else
        TaskPlayAnim(
            ped,
            emote.dict,
            emote.anim,
            4.0,
            -4.0,
            emote.duration or -1,
            emote.flag,
            0,
            false,
            false,
            false
        )
        RemoveAnimDict(emote.dict)
    end
    playingEmotes[ped] = id
    TriggerEvent('shop:lobbyEmoteStateChanged', ped, id ~= 'crossarms')
    return true
end
exports('playSceneEmote', playOnPed)

exports('ensureLobbyPose', function(ped)
    if not ped or not DoesEntityExist(ped) or not exports.ranked:isLobbyPed(ped) then
        return false
    end
    local id = playingEmotes[ped]
    local emote = id and emotes[id]
    local weapon = exports.ranked:getLobbyWeapon(ped)
    if weapon and id == 'crossarms' then
        stopPedEmote(ped)
        emote = nil
    end
    if
        emote
        and (
            (emote.dict and IsEntityPlayingAnim(ped, emote.dict, emote.anim, 3))
            or (emote.scenario and IsPedUsingAnyScenario(ped))
        )
    then
        return true
    end
    -- Don't replace an emote whose animation dictionary is still loading.
    if loadingEmotes[ped] then
        return true
    end
    if weapon then
        local hash = joaat(weapon)
        if GetSelectedPedWeapon(ped) ~= hash then
            ClearPedTasks(ped)
            RemoveAllPedWeapons(ped, true)
            GiveWeaponToPed(ped, hash, 1, false, true)
            SetCurrentPedWeapon(ped, hash, true)
        end
        return true
    end
    return playOnPed(ped, 'crossarms', function()
        return exports.ranked:isLobbyPed(ped)
    end)
end)
exports('playEmoteSlot', function(index)
    if victoryPed() then
        TriggerServerEvent('hopouts:server:victoryEmote', index)
        return true
    end
    if not exports.shop:canUseEmotes() then
        return false
    end
    local podiumPed = GetResourceState('ranked') == 'started' and exports.ranked:getPodiumPed()
    local ped = podiumPed or cache.ped
    return playOnPed(ped, slots[tostring(index)], function()
        if podiumPed then
            return exports.ranked:getPodiumPed() == ped
        end
        return cache.ped == ped and exports.shop:canUseEmotes()
    end)
end)
exports('previewEmote', function(id)
    local ped = GetPreviewEntity('ped')
    return playOnPed(ped, id, function()
        return GetPreviewEntity('ped') == ped
    end)
end)
AddEventHandler('shop:inPreview', function(active)
    if not active then
        emoteRequests = {}
    end
end)
local cancelBind = lib.addKeybind({
    name = 'cancelEmote',
    description = 'Cancel Emote',
    defaultKey = 'X',
    onPressed = function()
        if not LocalPlayer.state.isDead then
            local ped = GetResourceState('ranked') == 'started' and exports.ranked:getPodiumPed()
            stopPedEmote(ped or cache.ped)
        end
    end,
})
exports('GetEmoteCancelKeyBind', function()
    return cancelBind.currentKey
end)
exports('setSavedCreatorCode', function(code)
    if type(code) ~= 'string' or #code > 32 then
        return false
    end
    SetResourceKvp('nyrai:creatorCode', code)
    ui:setCreatorCode(code)
    return true
end)
exports('refreshCreatorSelfInfo', function()
    local info = lib.callback.await('shop:server:getCreatorSelfInfo', false)
    ui:setCreatorSelfInfo(info)
    return info ~= nil
end)

local textureRequest
exports('setFetchTattooTextureResult', function(data)
    if textureRequest and type(data) == 'table' then
        textureRequest.result = data
    end
end)
exports('GetTattooTexture', function(dict, name)
    if textureRequest or type(dict) ~= 'string' or type(name) ~= 'string' or #dict > 128 or #name > 128 then
        return nil
    end
    local request = {}
    textureRequest = request
    ui:fetchTattooTexture(dict, name)
    local deadline = GetGameTimer() + 5000
    while textureRequest == request and not request.result and GetGameTimer() < deadline do
        Wait(0)
    end
    textureRequest = nil
    return request.result
end)

exports('refundItem', function(id)
    return lib.callback.await('shop:server:refundItem', false, id)
end)
exports('equipBackgroundId', function(id)
    local success = lib.callback.await('shop:server:equipBackground', false, id)
    if success then TriggerEvent('shop:backgroundEquipped', id) end
    return success
end)
exports('GetSelectedLivery', function(spawncode)
    local profile = core:GetPlayerData()
    return profile and ShopCatalog.vehicles[profile.metadata[GetSkinKey(spawncode)]]
end)

AddEventHandler('shop:inPreview', function(active)
    preview, cameraState = active, nil
end)
local function camera()
    if not preview then
        return
    end
    local cam = GetRenderingCam()
    if cam == -1 or not DoesCamExist(cam) then
        return
    end
    if not cameraState or cameraState.cam ~= cam then
        cameraState = { cam = cam, coords = GetCamCoord(cam), fov = GetCamFov(cam) }
    end
    return cam
end
exports('zoomPreviewEntity', function(notches)
    local cam = camera()
    if cam and type(notches) == 'number' then
        SetCamFov(cam, math.clamp(GetCamFov(cam) * (1.12 ^ math.clamp(notches, -2, 2)), 5.0, 70.0))
        return true
    end
    return false
end)
exports('panPreviewEntity', function(dx, dy)
    local cam = camera()
    if not cam or type(dx) ~= 'number' or type(dy) ~= 'number' then
        return false
    end
    local coords = GetCamCoord(cam)
    local offset = vec3(math.clamp(dx, -1, 1), 0, -math.clamp(dy, -1, 1)) * 0.2
    local nextCoords = coords + offset
    if #(nextCoords - cameraState.coords) > 2.0 then
        return false
    end
    SetCamCoord(cam, nextCoords.x, nextCoords.y, nextCoords.z)
    return true
end)
exports('resetPreviewView', function()
    local cam = camera()
    if not cam then
        return false
    end
    SetCamCoord(cam, cameraState.coords.x, cameraState.coords.y, cameraState.coords.z)
    SetCamFov(cam, cameraState.fov)
    local weapon = GetPreviewEntity('weapon')
    if weapon ~= 0 then
        SetEntityRotation(weapon, 0.0, -30.0, (require 'config.preview').heading + 180.0, 2, true)
    end
    return true
end)

AddEventHandler('uis:onReady', sendEmotes)
AddEventHandler('core:onPlayerDataChanged', sendEmotes)
RegisterNetEvent('core:onSetMetadata', function(key, value)
    if key == 'emoteSlots' then
        slots = value or {}
        ui:setEquippedEmoteSlots(slots)
    end
end)
CreateThread(function()
    while not LocalPlayer.state.uisReady or not LocalPlayer.state.isLoaded do
        Wait(100)
    end
    sendEmotes()
end)

exports('IsPedEmoting', function(ped)
    return ped and playingEmotes[ped] ~= nil and playingEmotes[ped] ~= 'crossarms' or false
end)
