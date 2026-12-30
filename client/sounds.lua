-- Compatibility endpoints clear any legacy selection; custom audio is no longer available.
RegisterNetEvent('shop:setSoundIds', function()
    exports.ui:setOwnedSounds({})
    exports.ui:setEquippedSoundId(nil)
end)
exports('equipSoundId', function()
    return false
end)
