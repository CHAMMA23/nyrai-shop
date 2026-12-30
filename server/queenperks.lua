-- NYRA-I Queen Perks server handler
local queenPerks = {}

lib.callback.register('shop:server:getQueenPerks', function(source)
    return queenPerks
end)

