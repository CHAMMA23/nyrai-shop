local clothingConfig = require 'config.clothing.items'
local clothingData = require 'config.clothing.data'
local handsConfig = require 'config.clothing.hands'
local emptyConfig = require 'config.clothing.empty'

local modelSexLookup = {
    ['mp_m_freemode_01'] = 'male',
    ['mp_f_freemode_01'] = 'female',
}

---@type ShopSexComponentLookup
local componentsLookup = {}
---@type ShopSexComponentLookup
local propsLookup = {}

---@param itemId string
---@param componentId integer
---@param componentData ShopClothingComponent
---@param componentsBySex ShopComponentLookup
local function insertComponent(itemId, componentId, componentData, componentsBySex)
    local drawablesByCollection = componentsBySex[componentId]
    if not drawablesByCollection then
        drawablesByCollection = {}
        componentsBySex[componentId] = drawablesByCollection
    end

    local collectionName = tostring(componentData.collectionName)

    ---@type ShopDrawableLookup?
    local texturesByDrawable = drawablesByCollection[collectionName]
    if not texturesByDrawable then
        texturesByDrawable = {}
        drawablesByCollection[collectionName] = texturesByDrawable
    end

    local itemsByTexture = texturesByDrawable[componentData.localIndex]
    if not itemsByTexture then
        itemsByTexture = {}
        texturesByDrawable[componentData.localIndex] = itemsByTexture
    end

    local existingItemId = itemsByTexture[componentData.textureIndex]
    if existingItemId and existingItemId ~= itemId then
        error(
            ('Texture %s of drawable %s of component %s in collection %s is defined in multiple items %s/%s'):format(
                componentData.textureIndex,
                componentData.localIndex,
                componentId,
                componentData.collectionName,
                existingItemId,
                itemId
            )
        )
    end
    itemsByTexture[componentData.textureIndex] = itemId
end

---@param itemId string
---@param componentId integer
---@param handItemId string
---@param componentsBySex table
---@param isMale boolean
local function insertHandComponent(itemId, componentId, handItemId, componentsBySex, isMale)
    local handData = handsConfig[handItemId]
    if not handData then
        return
    end

    local handVariations = isMale and handData.male or handData.female
    if not handVariations then
        return
    end

    for _, handComponent in pairs(handVariations) do
        insertComponent(itemId, componentId, handComponent, componentsBySex)
    end
end

---@param sex string
---@param itemId string
---@param collection ShopClothingGenderCollection?
local function insertSexIntoTable(sex, itemId, collection)
    if not collection then
        return
    end

    local componentsBySex = componentsLookup[sex]
    if not componentsBySex then
        componentsBySex = {}
        componentsLookup[sex] = componentsBySex
    end

    local propsBySex = propsLookup[sex]
    if not propsBySex then
        propsBySex = {}
        propsLookup[sex] = propsBySex
    end

    for componentType, componentData in pairs(collection) do
        local componentId = clothingData.components[componentType]
        if componentId then
            if componentType == 'uppr' then
                insertHandComponent(itemId, componentId, componentData, componentsBySex, sex == 'male')
            else
                insertComponent(itemId, componentId, componentData, componentsBySex)
            end
        end

        local propId = clothingData.props[componentType]
        if propId then
            insertComponent(itemId, propId, componentData, propsBySex)
        end
    end
end

for itemId, itemData in pairs(clothingConfig) do
    insertSexIntoTable('male', itemId, itemData.male)
    insertSexIntoTable('female', itemId, itemData.female)
end

---@param isMale boolean
---@param componentId integer
---@param collectionName string
---@param localIndex integer
---@param texture integer
---@return string?
function GetClothingItemByComponent(isMale, componentId, collectionName, localIndex, texture)
    local componentsBySex = isMale and componentsLookup.male or componentsLookup.female
    return componentsBySex[componentId]?[collectionName]?[localIndex]?[texture]
end

---@param isMale boolean
---@param anchorPoint integer
---@param collectionName string
---@param localIndex integer
---@param texture integer
---@return string?
function GetClothingItemByProp(isMale, anchorPoint, collectionName, localIndex, texture)
    local propsBySex = isMale and propsLookup.male or propsLookup.female
    return propsBySex[anchorPoint]?[collectionName]?[localIndex]?[texture]
end

---@param model string
---@return string?
function GetSexFromOutfitModel(model)
    return modelSexLookup[model]
end

---@param data string|table
---@param componentId integer
---@param lookupTable table
local function getItemFromEntry(data, componentId, lookupTable)
    if type(data) == 'string' then
        return data
    else
        return lookupTable[componentId]?[tostring(data.collectionName)]?[data.localIndex]?[data.texture]
    end
end

---@param outfit table
---@param includeEmpty boolean
---@return string[]?
function GetClothingItemsFromOutfit(outfit, includeEmpty)
    local modelSex = GetSexFromOutfitModel(outfit.model)
    if not modelSex then
        return nil
    end

    if not outfit.components or not outfit.props then
        return nil
    end

    local itemIds = {}

    local componentsBySex = componentsLookup[modelSex]
    for _, componentData in pairs(outfit.components) do
        local itemId = getItemFromEntry(componentData, componentData.component_id, componentsBySex)
        if itemId and (includeEmpty or not emptyConfig[itemId]) then
            table.insert(itemIds, itemId)
        end
    end

    local propsBySex = propsLookup[modelSex]
    for _, propData in pairs(outfit.props) do
        local itemId = getItemFromEntry(propData, propData.prop_id, propsBySex)
        if itemId and (includeEmpty or not emptyConfig[itemId]) then
            table.insert(itemIds, itemId)
        end
    end

    return itemIds
end

exports('GetClothingItemsFromOutfit', GetClothingItemsFromOutfit)
