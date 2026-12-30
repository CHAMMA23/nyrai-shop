local soundsConfig = require 'config.sounds' ---@type ShopSoundsConfig
local weaponsConfig = require 'config.weapons' ---@type ShopWeaponsConfig
local clothingConfig = require 'config.clothing.items' ---@type ShopClothingConfig
local outfitsConfig = require 'config.clothing.outfits' ---@type ShopItemsConfig
local vehiclesConfig = require 'config.vehicles' ---@type ShopVehiclesConfig

---@type ShopItemsConfig
local config = {}

---@param itemsBase table<string, ShopItemBase>
---@param category ShopItemCategory
local function insertItemsFromConfig(itemsBase, category)
    for itemName, itemData in pairs(itemsBase) do
        config[itemName] = {
            name = itemData.name,
            price = itemData.price,
            rarity = itemData.rarity,
            category = category,
            image = itemData.image,
            grantedAces = {
                ---@diagnostic disable-next-line: undefined-field
                itemData.ace,
            },
            isLarge = itemData.isLarge,
            description = itemData.description,
            tags = itemData.tags,
        }
    end
end

---@param linkedItemIds string[]
local function getLinkedItemsGenderTag(linkedItemIds)
    for _, clothingItemId in pairs(linkedItemIds) do
        local clothingData = clothingConfig[clothingItemId]
        if clothingData then
            if not clothingData.male then
                return 'Female'
            elseif not clothingData.female then
                return 'Male'
            end
        end
    end
    return 'Unisex'
end

local function insertAndPreProcessOutfits()
    for outfitId, outfitData in pairs(outfitsConfig) do
        outfitData.tags = outfitData.tags or {}

        local genderTag = getLinkedItemsGenderTag(outfitData.linkedItems)
        if not lib.table.contains(outfitData.tags, genderTag) then
            table.insert(outfitData.tags, genderTag)
        end

        config[outfitId] = outfitData
    end
end

insertItemsFromConfig(soundsConfig, 'sounds')
insertItemsFromConfig(weaponsConfig, 'weapons')
insertItemsFromConfig(clothingConfig, 'clothing')
insertItemsFromConfig(vehiclesConfig, 'livery')
insertAndPreProcessOutfits()

for id, item in pairs(require 'config.bundles') do
    item.category = 'bundles'
    config[id] = item
end
for id, item in pairs(require '@core.data.chat-colors') do
    config[id] = {
        name = item.name,
        price = item.price,
        rarity = item.rarity,
        category = 'chat_colors',
        image = '__nyrai/chat-colors/' .. id .. '.svg',
        description = 'Use this color for your messages. Select it in Settings after purchase.',
    }
end
for id, item in pairs((require '@core.data.smokes').items) do
    if item.price then
        config[id] = {
            name = item.name,
            price = item.price,
            rarity = item.rarity,
            category = 'smokes',
            image = item.image,
            description = item.description,
            tags = item.tags,
        }
    end
end

config.nyrai_harbor = {
    name = 'Verdant Rift', price = 1000, rarity = 'epic', category = 'backgrounds',
    image = '__assets/backgrounds/nyrai_harbor.webp',
    description = 'Animated lobby scenery. Equip in Locker after purchase.',
}
return config
