local categoriesConfig = require 'config.categories' ---@type ShopCategoryConfig
local itemsConfig = require 'config.items' ---@type ShopItemsConfig

local ui = exports.ui
local playerState = LocalPlayer.state
local nextDailyRefresh, nextFeaturedRefresh

---NOTE: This code is messy, but we're less than 2 hours before launch. I will clean this up later :(
---@param itemIds string[]
---@param outTable table[]
---@param includeCategories table<string, boolean>?
---@param excludeCategories table<string, boolean>?
local function formatItemsIntoTable(itemIds, outTable, includeCategories, excludeCategories)
    for _, itemId in pairs(itemIds) do
        local itemData = itemsConfig[itemId]
        if
            itemData
            and categoriesConfig[itemData.category]
            and (not includeCategories or includeCategories[itemData.category])
            and (not excludeCategories or not excludeCategories[itemData.category])
        then
            local presentation = ShopCatalog.present(itemId)
            local individualItems = {}

            if itemData.linkedItems then
                for _, linkedItemId in pairs(itemData.linkedItems) do
                    local linkedItemData = itemsConfig[linkedItemId]
                    if linkedItemData then
                        table.insert(individualItems, linkedItemData.image)
                    end
                end
            end

            table.insert(outTable, {
                category = itemData.category,
                previewType = presentation.previewType,
                label = itemData.name,
                coins = itemData.price,
                image = itemData.image,
                rarity = itemData.rarity,
                isLarge = itemData.isLarge,
                description = itemData.description,
                tags = itemData.tags,
                individualItems = #individualItems > 0 and individualItems or nil,
                previews = presentation.previews,
                cards = presentation.cards,
                itemId = itemId,
            })
        end
    end
end

---@param refreshTimestamp integer
---@param featuredItems string[]
---@param otherItems string[]
RegisterNetEvent('shop:updateFeaturedStore', function(refreshTimestamp, featuredItems, otherItems)
    nextFeaturedRefresh = refreshTimestamp
    ui:setShopFeaturedRefreshTimestamp(refreshTimestamp * 1000)

    local leftItems = {}
    formatItemsIntoTable(featuredItems, leftItems)

    local rightItems = {}
    formatItemsIntoTable(otherItems, rightItems)

    ui:setShopFeaturedItems({
        leftItems = leftItems,
        rightItems = rightItems,
    })
end)
---@param refreshTimestamp integer
---@param itemIds string[]
RegisterNetEvent('shop:updateDailyStore', function(refreshTimestamp, itemIds, refreshesRemaining)
    nextDailyRefresh = refreshTimestamp
    ui:setShopDailyRefreshTimestamp(refreshTimestamp * 1000)
    ui:setShopDailyRefreshCount(refreshesRemaining or 0)

    -- Spotlight supports every installed shop category, even when no outfits are available.
    local spotlight, collection = {}, {}
    for index, id in ipairs(itemIds) do
        local target = index <= math.min(8, math.ceil(#itemIds / 2)) and spotlight or collection
        target[#target + 1] = id
    end
    local leftItems, rightItems = {}, {}
    formatItemsIntoTable(spotlight, leftItems)
    formatItemsIntoTable(collection, rightItems)

    ui:setShopDailyItems({
        leftItems = leftItems,
        rightItems = rightItems,
    })
end)

CreateThread(function()
    while not playerState.uisReady do
        Wait(0)
    end

    while not playerState.isLoaded do
        Wait(0)
    end

    TriggerServerEvent('shop:server:fetchStore')
    while true do
        Wait(30000)
        local now = GetCloudTimeAsInt()
        if
            playerState.isLoaded
            and (
                (nextDailyRefresh and now >= nextDailyRefresh)
                or (nextFeaturedRefresh and now >= nextFeaturedRefresh)
            )
        then
            TriggerServerEvent('shop:server:fetchStore')
        end
    end
end)

---@param itemIds string[]
RegisterNetEvent('shop:setPurchasedItems', function(itemIds)
    while not playerState.uisReady do
        Wait(0)
    end

    ui:setPurchasedShopItems(itemIds)
end)
