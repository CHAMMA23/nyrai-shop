local sharedConfig = require 'config.shared' ---@type ShopSharedConfig

---@param baseSkinId any
---@return string
function GetSkinKey(baseSkinId)
    return ('skin:%s'):format(baseSkinId)
end

exports('GetSkinKey', GetSkinKey)

---Sorts the table in place by rarity then label
---@param items {rarity: ShopItemRarity, label: string}[]
function SortByRarity(items)
    table.sort(items, function(lhs, rhs)
        local lhsRarity = sharedConfig.rarityOrder[lhs.rarity] or 1000
        local rhsRarity = sharedConfig.rarityOrder[rhs.rarity] or 1000
        if lhsRarity == rhsRarity then
            return lhs.label < rhs.label
        else
            return lhsRarity < rhsRarity
        end
    end)
end
