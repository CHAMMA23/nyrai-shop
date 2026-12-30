local componentsConfig = require 'config.clothing.components' ---@type ShopClothingConfig
local emptyConfig = require 'config.clothing.empty' ---@type ShopClothingConfig
local defaultConfig = require 'config.clothing.default' ---@type ShopClothingConfig
local gangConfig = require 'config.clothing.gang' ---@type ShopClothingConfig

---@type ShopClothingConfig
local config = {}

lib.table.merge(config, componentsConfig)
lib.table.merge(config, defaultConfig)
lib.table.merge(config, emptyConfig)
lib.table.merge(config, gangConfig)

return config
