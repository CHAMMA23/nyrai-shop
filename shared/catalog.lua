local available = require '@core.data.available-weapons'
local weapons = require 'config.weapons'
local native = require '@core.data.weapons'
local testWeapons = require '@core.data.test-weapons'
for name, data in pairs(testWeapons) do
    if not native[name] then
        native[name] = data
    end
end

-- The provided metadata contains models omitted from the supplied archive.
-- Register only profiles supported by the installed weapon models.
for name in pairs(available) do
    local weapon = native[name]
    if
        weapon
        and not weapons[name]
        and testWeapons[name]
        and testWeapons[name].ace
        and name ~= 'WEAPON_UNARMED'
        and not name:match('^WEAPON_NVM')
        and name ~= 'WEAPON_SMOKEGRENADENVM'
        and name ~= 'WEAPON_MOSIN'
    then
        weapons[name] = {
            name = weapon.label or name,
            price = 500,
            rarity = 'common',
            image = 'weapons/' .. name .. '.webp',
            type = weapon.type,
            baseWeapon = testWeapons[name]
                    and (weapon.type == 'rifle' and 'WEAPON_CARBINERIFLE' or weapon.type == 'pistol' and 'WEAPON_COMBATPISTOL')
                or nil,
            ace = weapon.ace,
        }
    end
end

ShopCatalog = {
    items = require 'config.items',
    weapons = weapons,
    clothing = require 'config.clothing.items',
    outfits = require 'config.clothing.outfits',
    sounds = require 'config.sounds',
    vehicles = require 'config.vehicles',
    available = {},
}
local C = ShopCatalog
C.available.nyrai_harbor = true
for name in pairs(weapons) do
    if available[name] then
        C.available[name] = true
    end
end
for name in pairs(require 'config.clothing.default') do
    C.available[name] = true
end
for name in pairs(require 'config.clothing.empty') do
    C.available[name] = true
end
for name, outfit in pairs(C.outfits) do
    local valid = type(outfit.linkedItems) == 'table' and #outfit.linkedItems > 0
    for _, item in ipairs(outfit.linkedItems or {}) do
        valid = valid and C.available[item] == true
    end
    if valid then
        C.available[name] = true
    end
end
for name in pairs(C.sounds) do
    C.available[name] = true
end
for name in pairs(require '@core.data.chat-colors') do
    C.available[name] = true
end
for name, item in pairs((require '@core.data.smokes').items) do
    if item.price then
        C.available[name] = true
    end
end
for name, bundle in pairs(require 'config.bundles') do
    local valid = #bundle.linkedItems > 0
    for _, id in ipairs(bundle.linkedItems) do
        local item = C.items[id]
        valid = valid
            and C.available[id] == true
            and item
            and item.category ~= 'clothing'
            and item.category ~= 'outfits'
    end
    if valid then
        C.available[name] = true
    end
end

function C.get(id)
    return C.items[id]
end
function C.isFree(id)
    if (require '@core.data.gang-weapons')[id] then return false end
    local item = C.items[id]
    return C.available[id]
        and item
        and (item.category == 'clothing' or item.category == 'outfits' or item.price == 0)
end

function C.isForSale(id)
    if (require '@core.data.gang-weapons')[id] then return false end
    local item = C.items[id]
    return C.available[id] and item and item.category ~= 'clothing' and item.category ~= 'outfits'
end

local previewTypes =
    { weapons = 'weapon', clothing = 'outfit', outfits = 'outfit', sounds = 'sound', livery = 'vehicle' }

function C.present(id)
    local item = C.get(id)
    if not item then
        return
    end
    local previews, cards = {}, {}
    local function insert(itemId)
        local entry = C.get(itemId)
        if not entry then
            return
        end
        previews[#previews + 1] = {
            itemId = itemId,
            label = entry.name,
            type = (C.available[itemId] and previewTypes[entry.category]) or 'image',
            image = entry.image or '__nyrai/wardrobe/outfit.svg',
            tags = entry.tags or {},
        }
        cards[#cards + 1] = {
            previewItemId = itemId,
            label = entry.name,
            image = entry.image or '__nyrai/wardrobe/outfit.svg',
            rarity = entry.rarity or 'common',
        }
    end
    if item.category ~= 'bundles' then
        insert(id)
    end
    for _, linked in ipairs(item.linkedItems or {}) do
        insert(linked)
    end
    return {
        itemId = id,
        category = item.category,
        previewType = previews[1] and previews[1].type or 'image',
        label = item.name,
        coins = item.price,
        image = item.image or '__nyrai/wardrobe/outfit.svg',
        rarity = item.rarity or 'common',
        isLarge = item.isLarge,
        description = item.description or '',
        tags = item.tags or {},
        previews = previews,
        cards = cards,
    }
end

exports('GetItemById', C.get)
exports('GetAvailableItem', function(id)
    return C.available[id] and C.get(id) or nil
end)
exports('GetCatalog', function()
    return C.items
end)
exports('GetEmoteById', function(id)
    return (require 'config.emotes')[id]
end)
exports('GetWeaponSkinById', function(id)
    return C.weapons[id]
end)

exports('GetOutfitImages', function(outfit)
    local ok, items = pcall(GetClothingItemsFromOutfit, outfit, false)
    local images, seen = {}, {}
    for _, id in ipairs(ok and items or {}) do
        local item = C.clothing[id]
        local image = item and item.image
        if image and image ~= '' and not seen[image] then
            seen[image] = true
            images[#images + 1] = image
            if #images == 5 then
                break
            end
        end
    end
    if #images == 0 then
        images[1] = '__nyrai/wardrobe/outfit.svg'
    end
    return images
end)
