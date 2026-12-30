---@type ShopSharedConfig
return {
    usernameChangeCost = 1000,
    -- Featured resets Monday 00:00 UTC; daily inventory and refreshes reset at 00:00 UTC.
    store = { featuredItems = 18, dailyItems = 30, dailyRefreshes = 1 },
    rarityOrder = {
        ['battlepass'] = 5,
        ['event'] = 10,
        ['gang'] = 20,
        ['mythical'] = 25,
        ['legendary'] = 30,
        ['epic'] = 40,
        ['rare'] = 50,
        ['uncommon'] = 60,
        ['common'] = 70,
    },
}
