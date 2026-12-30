local hands = require 'config.clothing.hands'
local data = require 'config.clothing.data'

-- The supplied client/clothing.lua is empty in the readable version. Only
-- default clothing from its supplied catalogs is needed by this base.
function ApplyClothingItemToPed(ped, id)
    if not DoesEntityExist(ped) then
        return false
    end
    local model = GetEntityModel(ped)
    local sex = model == joaat('mp_m_freemode_01') and 'male'
        or model == joaat('mp_f_freemode_01') and 'female'
    if not sex then
        return false
    end
    if id == 'empty_eyes' then
        id = 'empty_glasses'
    end
    if id == 'empty_ears' then
        ClearPedProp(ped, 2)
        return true
    end
    local item = ShopCatalog.clothing[id]
    if not item or not item[sex] then
        return false
    end
    for key, entry in pairs(item[sex]) do
        local component, prop = data.components[key], data.props[key]
        if type(entry) == 'string' then
            entry = hands[entry] and hands[entry][sex] and hands[entry][sex][item.armType or 'full_body']
        end
        if entry then
            if component then
                SetPedCollectionComponentVariation(
                    ped,
                    component,
                    entry.collectionName or '',
                    entry.localIndex,
                    entry.textureIndex,
                    0
                )
            elseif prop then
                if entry.localIndex < 0 then
                    ClearPedProp(ped, prop)
                else
                    SetPedCollectionPropIndex(
                        ped,
                        prop,
                        entry.collectionName or '',
                        entry.localIndex,
                        entry.textureIndex,
                        false
                    )
                end
            end
        end
    end
    if item.armType then
        local arms = hands.empty_hands[sex][item.armType]
        if arms then
            SetPedCollectionComponentVariation(
                ped,
                3,
                arms.collectionName,
                arms.localIndex,
                arms.textureIndex,
                0
            )
        end
    end
    return true
end
exports('ApplyClothingItemToPed', ApplyClothingItemToPed)

local lockerComponents = {
    { 'masks', 'Masks', 1 },
    { 'arms', 'Arms', 3 },
    { 'pants', 'Pants', 4 },
    { 'bags', 'Bags', 5 },
    { 'shoes', 'Shoes', 6 },
    { 'accessories', 'Accessories', 7 },
    { 'undershirts', 'Undershirts', 8 },
    { 'armor', 'Body armor', 9 },
    { 'decals', 'Decals', 10 },
    { 'tops', 'Tops', 11 },
    { 'hats', 'Hats', 0, true },
    { 'glasses', 'Glasses', 1, true },
    { 'ears', 'Earrings', 2, true },
    { 'watches', 'Watches', 6, true },
    { 'bracelets', 'Bracelets', 7, true },
}

local imageRangeCache = {}
local function clothingImageRanges(ped, id, isProp, count)
    local key = ('%s:%s:%s:%s'):format(GetEntityModel(ped), tostring(isProp), id, count)
    if imageRangeCache[key] then
        return imageRangeCache[key]
    end
    local ranges = {}
    for drawable = 0, count - 1 do
        local collection = isProp and GetPedCollectionNameFromProp(ped, id, drawable)
            or GetPedCollectionNameFromDrawable(ped, id, drawable)
        collection = type(collection) == 'string'
                and collection:gsub('^mp_[mf]_freemode_01_p_', ''):gsub('^mp_[mf]_freemode_01_', '')
            or ''
        if
            collection == ''
            or collection:match('^mp_[mf]_freemode_01$')
            or collection:match('^mp_[mf]_freemode_01_p$')
        then
            collection = 'base'
        end
        if type(collection) == 'string' and collection:match('^[%w_]+$') then
            local index = isProp and GetPedCollectionLocalIndexFromProp(ped, id, drawable)
                or GetPedCollectionLocalIndexFromDrawable(ped, id, drawable)
            local previous = ranges[#ranges]
            if
                previous
                and previous.collection == collection
                and previous.last + 1 == drawable
                and previous.localFirst + drawable - previous.first == index
            then
                previous.last = drawable
            else
                ranges[#ranges + 1] =
                    { collection = collection, first = drawable, last = drawable, localFirst = index }
            end
        end
    end
    imageRangeCache[key] = ranges
    return ranges
end

AddEventHandler('onClientResourceStart', function()
    imageRangeCache = {}
end)
AddEventHandler('onClientResourceStop', function()
    imageRangeCache = {}
end)

local function clothingSelection(ped, entry)
    local id, prop = entry[3], entry[4]
    local drawable = prop and GetPedPropIndex(ped, id) or GetPedDrawableVariation(ped, id)
    local count = prop and GetNumberOfPedPropDrawableVariations(ped, id)
        or GetNumberOfPedDrawableVariations(ped, id)
    local textures = drawable < 0 and 1
        or (
            prop and GetNumberOfPedPropTextureVariations(ped, id, drawable)
            or GetNumberOfPedTextureVariations(ped, id, drawable)
        )
    return {
        gender = GetEntityModel(ped) == joaat('mp_f_freemode_01') and 'female' or 'male',
        key = entry[1],
        label = entry[2],
        drawable = drawable,
        texture = math.max(0, prop and GetPedPropTextureIndex(ped, id) or GetPedTextureVariation(ped, id)),
        min = prop and -1 or 0,
        max = count - 1,
        textureMax = math.max(0, textures - 1),
        slot = id,
        isProp = prop == true,
        imageRanges = clothingImageRanges(ped, id, prop == true, count),
    }
end

exports('getLockerClothing', function()
    local result = {}
    for _, entry in ipairs(lockerComponents) do
        result[#result + 1] = clothingSelection(cache.ped, entry)
    end
    return result
end)

exports('setLockerClothing', function(selection, apply)
    if type(selection) ~= 'table' then
        return false
    end
    local entry
    for _, item in ipairs(lockerComponents) do
        if item[1] == selection.key then
            entry = item
            break
        end
    end
    local ped = apply and cache.ped or GetPreviewEntity('ped')
    if not entry or not ped or ped == 0 or not DoesEntityExist(ped) then
        return false
    end
    local drawable, texture = selection.drawable, selection.texture
    if type(drawable) ~= 'number' or drawable % 1 ~= 0 or type(texture) ~= 'number' or texture % 1 ~= 0 then
        return false
    end
    local settings = clothingSelection(ped, entry)
    if drawable < settings.min or drawable > settings.max then
        return false
    end
    local id, prop = entry[3], entry[4]
    local textureCount = drawable < 0 and 1
        or (
            prop and GetNumberOfPedPropTextureVariations(ped, id, drawable)
            or GetNumberOfPedTextureVariations(ped, id, drawable)
        )
    if texture < 0 or texture >= math.max(1, textureCount) then
        return false
    end
    if not exports.gangclothing:CanWear(ped, prop == true, id, drawable, texture, nil, nil, true) then
        return false
    end
    if prop then
        if drawable < 0 then
            ClearPedProp(ped, id)
        else
            SetPedPropIndex(ped, id, drawable, texture, true)
        end
    else
        SetPedComponentVariation(ped, id, drawable, texture, 0)
    end
    return clothingSelection(ped, entry)
end)

function PrepareTattooPreview(ped)
    for _, ids in pairs(data.defaults) do
        for _, id in ipairs(ids) do
            ApplyClothingItemToPed(ped, id)
        end
    end
end

local zones = {
    ZONE_HEAD = 'head',
    ZONE_TORSO = 'torso',
    ZONE_LEFT_ARM = 'left_arm',
    ZONE_RIGHT_ARM = 'right_arm',
    ZONE_LEFT_LEG = 'left_leg',
    ZONE_RIGHT_LEG = 'right_leg',
}
local tattoos, tattooZones, tattooLists, ownedClothing = {}, {}, {}, {}
local function tattooKey(collection, overlay)
    return (collection & 0xffffffff) .. ':' .. (overlay & 0xffffffff)
end
for zone, entries in pairs(require '@appearance.data.tattoos') do
    for _, tattoo in ipairs(entries) do
        tattoos[tattoo.name] = tattoo
        for _, sex in ipairs({ 'Male', 'Female' }) do
            local hash = tattoo['hash' .. sex]
            if hash and hash ~= '' then
                tattooZones[tattooKey(joaat(tattoo.collection), joaat(hash))] = zones[zone]
            end
        end
    end
end

local function sex(ped)
    local model = GetEntityModel(ped)
    return model == joaat('mp_m_freemode_01') and 'male' or model == joaat('mp_f_freemode_01') and 'female'
end

local function sendWardrobe()
    if not LocalPlayer.state.uisReady or not LocalPlayer.state.isLoaded then
        return
    end
    local gender = sex(cache.ped)
    local clothing, seen, equipped, equippedTattoos = {}, {}, {}, {}
    local function insert(id)
        local item = ShopCatalog.clothing[id]
        if not seen[id] and item and gender and item[gender] and ShopCatalog.available[id] then
            seen[id] = true
            clothing[#clothing + 1] = {
                clothingId = id,
                label = item.name,
                category = item.category,
                rarity = item.rarity,
                imageKey = item.image ~= '' and item.image or '__nyrai/wardrobe/outfit.svg',
            }
        end
    end
    for id in pairs(ShopCatalog.clothing) do
        if ShopCatalog.isFree(id) then
            insert(id)
        end
    end
    for _, item in ipairs(ownedClothing) do
        insert(item.clothingId)
    end
    SortByRarity(clothing)
    local appearance = exports.appearance:getPedAppearance(cache.ped)
    local ok, ids = pcall(GetClothingItemsFromOutfit, appearance, true)
    for _, id in ipairs(ok and ids or {}) do
        local item = ShopCatalog.clothing[id]
        if item then
            equipped[item.category] = id
        end
    end
    for _, category in pairs(zones) do
        equippedTattoos[category] = {}
    end
    local active = {}
    for _, entry in ipairs(appearance.tattoos or {}) do
        active[tattooKey(entry[1], entry[2])] = true
    end
    local list = gender and tattooLists[gender]
    if gender and not list then
        list = {}
        for _, category in pairs(zones) do
            list[#list + 1] = {
                tattooId = 'default',
                label = 'Remove tattoos',
                category = category,
                rarity = 'common',
                imageKey = '__nyrai/wardrobe/clear.svg',
            }
        end
        for id, tattoo in pairs(tattoos) do
            local hash = gender == 'male' and tattoo.hashMale or tattoo.hashFemale
            local category = zones[tattoo.zone]
            if category and hash and hash ~= '' then
                list[#list + 1] = {
                    tattooId = id,
                    label = tattoo.label,
                    category = category,
                    rarity = 'common',
                    imageKey = ('__nyrai/tattoos/%s/%s.webp'):format(tattoo.collection, hash):lower(),
                }
            end
        end
        SortByRarity(list)
        tattooLists[gender] = list
    end
    for _, item in ipairs(list or {}) do
        local tattoo = tattoos[item.tattooId]
        if tattoo then
            local hash = gender == 'male' and tattoo.hashMale or tattoo.hashFemale
            if active[tattooKey(joaat(tattoo.collection), joaat(hash))] then
                local selected = equippedTattoos[item.category]
                selected[#selected + 1] = item.tattooId
            end
        end
    end
    exports.ui:setOwnedClothingItems(clothing)
    exports.ui:setEquippedClothing(equipped)
    exports.ui:setOwnedTattooItems(list or {})
    exports.ui:setEquippedTattoos(equippedTattoos)
end

function SetOwnedClothingItems(items)
    ownedClothing = items
    sendWardrobe()
end

function ApplyTattooItemToPed(ped, id)
    local tattoo = tattoos[id]
    if not tattoo or not DoesEntityExist(ped) then
        return false
    end
    local male = GetEntityModel(ped) == joaat('mp_m_freemode_01')
    local hash = male and tattoo.hashMale or tattoo.hashFemale
    if not hash or hash == '' then
        return false
    end
    AddPedDecorationFromHashes(ped, joaat(tattoo.collection), joaat(hash))
    return true
end
exports('ApplyTattooItemToPed', ApplyTattooItemToPed)

exports('equipClothing', function(category, id)
    local item = ShopCatalog.clothing[id]
    if not item or not ShopCatalog.available[id] or (category and category ~= item.category) then
        return false
    end
    if not lib.callback.await('shop:server:canEquipItem', false, id) then
        return false
    end
    local applied = ApplyClothingItemToPed(cache.ped, id)
    local preview = GetPreviewEntity('ped')
    if applied and preview ~= 0 then
        ApplyClothingItemToPed(preview, id)
    end
    if applied then
        sendWardrobe()
    end
    return applied
end)

exports('equipTattoo', function(category, id, enabled)
    local tattoo = tattoos[id]
    if type(enabled) ~= 'boolean' or not sex(cache.ped) then
        return false
    end
    if id ~= 'default' and (not tattoo or zones[tattoo.zone] ~= category) then
        return false
    end
    local appearance = exports.appearance:getPedAppearance(cache.ped)
    local current = appearance.tattoos or {}
    local hash = tattoo and (sex(cache.ped) == 'male' and tattoo.hashMale or tattoo.hashFemale)
    if id ~= 'default' and (not hash or hash == '') then
        return false
    end
    local collectionHash, overlayHash = tattoo and joaat(tattoo.collection), hash and joaat(hash)
    for index = #current, 1, -1 do
        local key = tattooKey(current[index][1], current[index][2])
        if
            (id == 'default' and tattooZones[key] == category)
            or (collectionHash and key == tattooKey(collectionHash, overlayHash))
        then
            table.remove(current, index)
        end
    end
    if enabled and id ~= 'default' then
        current[#current + 1] = { collectionHash, overlayHash }
    end
    exports.appearance:setPedTattoos(cache.ped, current)
    local preview = GetPreviewEntity('ped')
    if preview ~= 0 then
        exports.appearance:setPedTattoos(preview, current)
    end
    sendWardrobe()
    return true
end)

AddEventHandler('uis:onReady', sendWardrobe)
lib.onCache('ped', sendWardrobe)
CreateThread(function()
    while not LocalPlayer.state.uisReady or not LocalPlayer.state.isLoaded do
        Wait(100)
    end
    sendWardrobe()
end)

-- Saved outfits use global drawable IDs; resolve them through the running ped's
-- collection indices, just like the clothing grid, rather than catalog placeholders.
exports('getOutfitRenderImages', function(outfit)
    local images = {}
    local ped = cache.ped
    local gender = GetEntityModel(ped) == joaat('mp_f_freemode_01') and 'female' or 'male'
    local function insert(piece, prop)
        local slot = piece.component_id or piece.prop_id
        local drawable = piece.drawable
        if type(slot) ~= 'number' or type(drawable) ~= 'number' or drawable < 0 then
            return
        end
        local collection = prop and GetPedCollectionNameFromProp(ped, slot, drawable)
            or GetPedCollectionNameFromDrawable(ped, slot, drawable)
        collection = type(collection) == 'string'
                and collection:gsub('^mp_[mf]_freemode_01_p_', ''):gsub('^mp_[mf]_freemode_01_', '')
            or 'base'
        if collection == '' or collection:match('^mp_[mf]_freemode_01') then
            collection = 'base'
        end
        local index = prop and GetPedCollectionLocalIndexFromProp(ped, slot, drawable)
            or GetPedCollectionLocalIndexFromDrawable(ped, slot, drawable)
        local texture = (collection:match('^mp_[mf]_nvm%d*$') or collection:match('^mp_[mf]_nvm_gangs$')) and math.max(0, tonumber(piece.texture) or 0)
            or 0
        images[#images + 1] = ('clothing/%s/%s%s_%s%s_%s.webp'):format(
            collection,
            texture > 0 and ('textures/' .. texture .. '/') or '',
            gender,
            prop and 'prop_' or '',
            slot,
            index
        )
    end
    -- Prioritize the largest visible pieces over undershirts and invisible slots.
    for _, wanted in ipairs({ 11, 4, 6, 1, 3, 7, 8, 9, 10 }) do
        for _, piece in ipairs(outfit.components or {}) do
            if piece.component_id == wanted then
                insert(piece, false)
            end
        end
    end
    for _, piece in ipairs(outfit.props or {}) do
        insert(piece, true)
    end
    while #images > 5 do
        table.remove(images)
    end
    return images
end)
