-- NYRA-I Shop Server
-- Prices, ownership and equips are decided here from the shared catalog; nothing the client
-- sends about prices or ownership is trusted.
local core = exports.core
local Guard = require '@core.modules.guard'
local sharedConfig = require 'config.shared'
local slots = require 'config.skin-slots'
local skinBases = require 'config.skinbases'
local emotes = require 'config.emotes'
local backgrounds = require 'config.backgrounds'
local smokes = require '@core.data.smokes'
local gangWeapons = require '@core.data.gang-weapons'
local C = ShopCatalog

local REFUND_WINDOW_SECONDS = 7 * 86400
local REFUND_TOKENS_PER_MONTH = 1
local EMOTE_SLOT_COUNT = 8
local TOP_SPENDERS_PAGE = 27

---------------------------------------------------------------------------
-- Ownership
---------------------------------------------------------------------------

local function metadataOf(player)
    player.metadata = player.metadata or {}
    return player.metadata
end

local function unlockedOf(player)
    local unlocked = metadataOf(player).unlocked_items
    return type(unlocked) == 'table' and unlocked or {}
end

---@return boolean
local function owns(source, player, itemId)
    if type(itemId) ~= 'string' then return false end
    if gangWeapons[itemId] then
        return core:CanUseGangWeapon(source, itemId)
    end
    if C.isFree(itemId) then
        return true
    end
    return unlockedOf(player)[itemId] == true
end

--- Grants an item (and a bundle's or outfit's linked items) to a player.
local function grant(source, player, itemId)
    local unlocked = unlockedOf(player)
    unlocked[itemId] = true
    local item = C.get(itemId)
    for _, linked in ipairs(item and item.linkedItems or {}) do
        unlocked[linked] = true
    end
    core:SetMetadata(source, 'unlocked_items', unlocked)
end

local function purchasedList(source, player)
    local list = {}
    for itemId, owned in pairs(unlockedOf(player)) do
        if owned and C.get(itemId) then
            list[#list + 1] = itemId
        end
    end
    for itemId in pairs(core:GetGangWeaponPermissions(source)) do
        list[#list + 1] = itemId
    end
    return list
end

local function pushPurchased(source, player)
    TriggerClientEvent('shop:setPurchasedItems', source, purchasedList(source, player))
end

local function getPlayer(source)
    return core:GetPlayer(source)
end

exports('IsItemOwned', function(source, itemId)
    local player = getPlayer(source)
    return player and owns(source, player, itemId) or false
end)

exports('GrantItem', function(source, itemId)
    local player = getPlayer(source)
    if not player or not C.get(itemId) then return false end
    grant(source, player, itemId)
    pushPurchased(source, player)
    return true
end)

--- Weapons the player may spawn with, keyed by weapon name (owned skins and gang weapons).
exports('GetOwnedWeapons', function(source)
    local player = getPlayer(source)
    local owned = {}
    if not player then return owned end
    for weaponId in pairs(C.weapons) do
        if owns(source, player, weaponId) then
            owned[weaponId] = true
        end
    end
    return owned
end)

---------------------------------------------------------------------------
-- Store rotation (featured: weekly, Monday 00:00 UTC; daily: 00:00 UTC per player)
---------------------------------------------------------------------------

local featuredLeft = { 'dark_matter_bundle', 'cloud_galaxy_bundle', 'dragon_matter_bundle' }
local featuredRight = {
    'kung_pao_guard_outfit', 'night_agent_outfit', 'wager_basics_outfit', 'fresh_cuts_outfit',
    'steezy_outfit', 'white_out_outfit', 'street_certified_outfit', 'smooth_operator_outfit',
}

local function filterAvailable(list)
    local result = {}
    for _, id in ipairs(list) do
        if C.available[id] and C.get(id) then
            result[#result + 1] = id
        end
    end
    return result
end
featuredLeft, featuredRight = filterAvailable(featuredLeft), filterAvailable(featuredRight)

local featuredSet = {}
for _, id in ipairs(featuredLeft) do featuredSet[id] = true end
for _, id in ipairs(featuredRight) do featuredSet[id] = true end

local dailyPool = {}
for id in pairs(C.available) do
    local item = C.get(id)
    if item and not featuredSet[id] and not gangWeapons[id] and item.category ~= 'clothing'
        and (C.isForSale(id) or item.category == 'outfits') then
        dailyPool[#dailyPool + 1] = id
    end
end
table.sort(dailyPool)

local function utcDay(now) return (now or os.time()) // 86400 end
local function nextDailyReset(now) return (utcDay(now) + 1) * 86400 end
local function nextFeaturedReset(now)
    local day = utcDay(now)
    local weekday = (day + 3) % 7 -- 1970-01-01 was a Thursday; Monday = 0
    return (day - weekday + 7) * 86400
end

local function hashString(text)
    local h = 2166136261
    for i = 1, #text do
        h = ((h ~ text:byte(i)) * 16777619) & 0xFFFFFFFF
    end
    return h
end

--- Deterministic shuffle so a player's daily store is stable across reconnects.
local function pickDaily(seedText, count)
    local pool = {}
    for i = 1, #dailyPool do pool[i] = dailyPool[i] end
    local state = hashString(seedText)
    local picked = {}
    for _ = 1, math.min(count, #pool) do
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        local index = state % #pool + 1
        picked[#picked + 1] = pool[index]
        table.remove(pool, index)
    end
    return picked
end

local function dailyState(source, player)
    local day = utcDay()
    local state = metadataOf(player).shopDaily
    if type(state) ~= 'table' or state.day ~= day then
        state = { day = day, refreshes = 0 }
        state.items = pickDaily(('%s:%s:0'):format(player.identifier, day), sharedConfig.store.dailyItems or 30)
        core:SetMetadata(source, 'shopDaily', state)
    end
    return state
end

local function sendStore(source, player)
    local state = dailyState(source, player)
    local now = os.time()
    local remaining = math.max(0, (sharedConfig.store.dailyRefreshes or 1) - (state.refreshes or 0))
    TriggerClientEvent('shop:updateFeaturedStore', source, nextFeaturedReset(now), featuredLeft, featuredRight)
    TriggerClientEvent('shop:updateDailyStore', source, nextDailyReset(now), state.items, remaining)
end

lib.callback.register('shop:server:refreshDailyStore', function(source)
    local player = getPlayer(source)
    if not player then return false, 'Player not loaded' end
    if not Guard.rateLimit(source, 'shopRefresh', 2, 5000) then return false, 'Please wait a moment.' end
    local state = dailyState(source, player)
    local maxRefreshes = sharedConfig.store.dailyRefreshes or 1
    if (state.refreshes or 0) >= maxRefreshes then
        return false, 'No daily refreshes left. Come back tomorrow.'
    end
    state.refreshes = (state.refreshes or 0) + 1
    state.items = pickDaily(('%s:%s:%s'):format(player.identifier, state.day, state.refreshes), sharedConfig.store.dailyItems or 30)
    core:SetMetadata(source, 'shopDaily', state)
    TriggerClientEvent('shop:updateDailyStore', source, nextDailyReset(), state.items, math.max(0, maxRefreshes - state.refreshes))
    return true
end)

---------------------------------------------------------------------------
-- Creator codes
---------------------------------------------------------------------------

local function normalizeCode(code)
    if type(code) ~= 'string' then return nil end
    code = code:upper():gsub('%s+', '')
    if #code < 2 or #code > 32 or not code:match('^[%w_%-]+$') then return nil end
    return code
end

local function findCreatorCode(code)
    code = normalizeCode(code)
    return code and MySQL.single.await('SELECT * FROM creator_codes WHERE code = ?', { code }) or nil
end

lib.callback.register('shop:server:validateCreatorCode', function(source, code)
    if not Guard.rateLimit(source, 'creatorValidate', 5, 5000) then return false, 'Please wait a moment.' end
    local entry = findCreatorCode(code)
    if not entry then return false, 'That creator code does not exist.' end
    local player = getPlayer(source)
    if player and entry.identifier == player.identifier then
        return false, 'You cannot use your own creator code.'
    end
    return true
end)

local timespans = {
    Day = { buckets = 24, unit = 3600, format = '%H' },
    Week = { buckets = 7, unit = 86400, format = '%a' },
    Month = { buckets = 30, unit = 86400, format = '%d' },
    Year = { buckets = 12, unit = 'month', format = '%b' },
}

local function timespanStart(name)
    local span = timespans[name] or timespans.Day
    local now = os.time()
    if span.unit == 'month' then
        local t = os.date('!*t', now)
        t.month = t.month - 11
        t.day, t.hour, t.min, t.sec = 1, 0, 0, 0
        return os.time(t), span
    end
    return now - span.buckets * span.unit, span
end

local function ownCode(player)
    return player and MySQL.single.await('SELECT * FROM creator_codes WHERE identifier = ? LIMIT 1', { player.identifier }) or nil
end

lib.callback.register('shop:server:getCreatorSelfInfo', function(source)
    local player = getPlayer(source)
    local entry = ownCode(player)
    if not entry then return nil end
    local lifetime = tonumber(MySQL.scalar.await('SELECT COALESCE(SUM(creator_earning), 0) FROM shop_purchases WHERE creator_code = ? AND refunded = 0', { entry.code })) or 0
    local last = tonumber(MySQL.scalar.await('SELECT creator_earning FROM shop_purchases WHERE creator_code = ? AND refunded = 0 ORDER BY id DESC LIMIT 1', { entry.code })) or 0
    local rows = MySQL.query.await([[
        SELECT p.id, p.item_id, UNIX_TIMESTAMP(p.created_at) AS time, u.username, u.metadata
        FROM shop_purchases p LEFT JOIN users u ON u.identifier = p.identifier
        WHERE p.creator_code = ? AND p.refunded = 0 ORDER BY p.id DESC LIMIT 6
    ]], { entry.code }) or {}
    local recent = {}
    for _, row in ipairs(rows) do
        local item = C.get(row.item_id)
        local ok, meta = pcall(json.decode, row.metadata or '{}')
        recent[#recent + 1] = {
            id = row.id,
            avatar = core:GetAvatar(ok and meta or nil),
            username = row.username or 'Player',
            description = ('Purchased %s'):format(item and item.name or row.item_id),
            time = tonumber(row.time) or os.time(),
        }
    end
    return { code = entry.code, lastPayment = last, lifetimeEarnings = lifetime, recentPurchases = recent }
end)

lib.callback.register('shop:server:getCreatorTimespanStats', function(source, timespan)
    local entry = ownCode(getPlayer(source))
    if not entry then return nil end
    local since = timespanStart(timespan)
    local row = MySQL.single.await([[
        SELECT COUNT(DISTINCT identifier) AS supporters, COALESCE(SUM(creator_earning), 0) AS earnings
        FROM shop_purchases WHERE creator_code = ? AND refunded = 0 AND created_at >= FROM_UNIXTIME(?)
    ]], { entry.code, since }) or {}
    return { numSupporters = tonumber(row.supporters) or 0, totalEarnings = tonumber(row.earnings) or 0 }
end)

lib.callback.register('shop:server:getCreatorTimespanEarnings', function(source, timespan)
    local entry = ownCode(getPlayer(source))
    if not entry then return nil end
    local since, span = timespanStart(timespan)
    local rows = MySQL.query.await([[
        SELECT UNIX_TIMESTAMP(created_at) AS t, creator_earning AS e FROM shop_purchases
        WHERE creator_code = ? AND refunded = 0 AND created_at >= FROM_UNIXTIME(?)
    ]], { entry.code, since }) or {}

    local points = {}
    local now = os.time()
    if span.unit == 'month' then
        local start = os.date('!*t', since)
        for i = 0, span.buckets - 1 do
            local t = os.time({ year = start.year, month = start.month + i, day = 1, hour = 0 })
            points[i + 1] = { label = os.date('!' .. span.format, t), earnings = 0, key = os.date('!%Y-%m', t) }
        end
        local index = {}
        for i, p in ipairs(points) do index[p.key] = i end
        for _, row in ipairs(rows) do
            local i = index[os.date('!%Y-%m', tonumber(row.t))]
            if i then points[i].earnings = points[i].earnings + (tonumber(row.e) or 0) end
        end
        for _, p in ipairs(points) do p.key = nil end
    else
        local first = now - (span.buckets - 1) * span.unit
        for i = 0, span.buckets - 1 do
            points[i + 1] = { label = os.date('!' .. span.format, first + i * span.unit), earnings = 0 }
        end
        for _, row in ipairs(rows) do
            local i = math.floor((tonumber(row.t) - first) / span.unit) + 1
            i = math.max(1, math.min(span.buckets, i))
            points[i].earnings = points[i].earnings + (tonumber(row.e) or 0)
        end
    end
    return points
end)

lib.callback.register('shop:server:getCreatorTopSpenders', function(source, page, timespan)
    local entry = ownCode(getPlayer(source))
    if not entry then return nil end
    page = Guard.toInt(page, 1, 10000) or 1
    local since = timespanStart(timespan)
    local total = tonumber(MySQL.scalar.await([[
        SELECT COUNT(DISTINCT identifier) FROM shop_purchases
        WHERE creator_code = ? AND refunded = 0 AND created_at >= FROM_UNIXTIME(?)
    ]], { entry.code, since })) or 0
    local rows = MySQL.query.await([[
        SELECT p.identifier, SUM(p.creator_earning) AS earned, MAX(p.id) AS last_id, u.username, u.metadata
        FROM shop_purchases p LEFT JOIN users u ON u.identifier = p.identifier
        WHERE p.creator_code = ? AND p.refunded = 0 AND p.created_at >= FROM_UNIXTIME(?)
        GROUP BY p.identifier, u.username, u.metadata ORDER BY earned DESC LIMIT ? OFFSET ?
    ]], { entry.code, since, TOP_SPENDERS_PAGE, (page - 1) * TOP_SPENDERS_PAGE }) or {}
    local spenders = {}
    for _, row in ipairs(rows) do
        local lastItem = MySQL.scalar.await('SELECT item_id FROM shop_purchases WHERE id = ?', { row.last_id })
        local item = lastItem and C.get(lastItem)
        local ok, meta = pcall(json.decode, row.metadata or '{}')
        spenders[#spenders + 1] = {
            avatar = core:GetAvatar(ok and meta or nil),
            username = row.username or 'Player',
            latestPurchase = item and item.name or (lastItem or ''),
            totalEarned = tonumber(row.earned) or 0,
        }
    end
    return { spenders = spenders, maxPage = math.max(1, math.ceil(total / TOP_SPENDERS_PAGE)) }
end)

-- /creatorcode add <code> <userId> [sharePercent] | /creatorcode remove <code>
RegisterCommand('creatorcode', function(source, args)
    if not Guard.hasPermission(source, 'nyra-i.manage') then return end
    local function reply(text)
        if source == 0 then print(text) else core:Notify(source, 'inform', text) end
    end
    local action, code = args[1], normalizeCode(args[2])
    if action == 'add' then
        local userId = Guard.toInt(args[3], 1)
        local share = Guard.toInt(args[4] or 10, 0, 100)
        if not code or not userId or not share then return reply('Usage: /creatorcode add <code> <userId> [sharePercent]') end
        local user = MySQL.single.await('SELECT identifier, username FROM users WHERE id = ?', { userId })
        if not user then return reply('Unknown user id.') end
        MySQL.query.await('REPLACE INTO creator_codes (code, identifier, label, share_percent) VALUES (?, ?, ?, ?)', { code, user.identifier, user.username, share })
        reply(('Creator code %s now belongs to %s (%s%%).'):format(code, user.username, share))
    elseif action == 'remove' and code then
        MySQL.update.await('DELETE FROM creator_codes WHERE code = ?', { code })
        reply(('Creator code %s removed.'):format(code))
    else
        reply('Usage: /creatorcode add <code> <userId> [sharePercent] | /creatorcode remove <code>')
    end
end, false)

---------------------------------------------------------------------------
-- Purchases, gifts and refunds
---------------------------------------------------------------------------

local busy = {}

--- Charges the buyer and records the purchase. Returns success, error.
local function charge(source, player, itemId, creatorCode, reason)
    local item = C.get(itemId)
    local price = math.floor(tonumber(item.price) or 0)
    local entry = creatorCode and creatorCode ~= '' and findCreatorCode(creatorCode) or nil
    if entry and entry.identifier == player.identifier then entry = nil end

    if price > 0 then
        if (player.coins or 0) < price then
            return false, 'Insufficient coins'
        end
        if not core:RemoveCoins(source, price, reason) then
            return false, 'Transaction failed'
        end
    end

    local earning = entry and math.floor(price * (tonumber(entry.share_percent) or 0) / 100) or 0
    MySQL.insert.await('INSERT INTO shop_purchases (identifier, item_id, price, creator_code, creator_earning) VALUES (?, ?, ?, ?, ?)', {
        player.identifier, itemId, price, entry and entry.code or nil, earning,
    })
    if entry and earning > 0 then
        core:AddCoinsByIdentifier(entry.identifier, earning, ('Creator code %s'):format(entry.code))
    end
    return true
end

lib.callback.register('shop:server:purchaseItem', function(source, itemId, creatorCode)
    local player = getPlayer(source)
    if not player then return false, 'Player not loaded' end
    if type(itemId) ~= 'string' or not C.get(itemId) then return false, 'Unknown item' end
    if not Guard.rateLimit(source, 'shopPurchase', 4, 4000) or busy[source] then return false, 'Please wait a moment.' end
    if not (C.isForSale(itemId) or C.isFree(itemId)) then return false, 'This item is not for sale.' end
    if owns(source, player, itemId) and not C.isFree(itemId) then return false, 'You already own this item.' end

    busy[source] = true
    local ok, err = charge(source, player, itemId, type(creatorCode) == 'string' and creatorCode or nil, ('Purchased %s'):format(itemId))
    if ok then
        grant(source, player, itemId)
        pushPurchased(source, player)
        core:Log('SUCCESS', ('Purchased %s for %s coins'):format(itemId, C.get(itemId).price or 0), source)
    end
    busy[source] = nil
    return ok, err
end)

local function areFriends(identifierA, identifierB)
    return MySQL.scalar.await([[
        SELECT 1 FROM friends WHERE status = 'accepted' AND
        ((identifier = ? AND friend_identifier = ?) OR (identifier = ? AND friend_identifier = ?)) LIMIT 1
    ]], { identifierA, identifierB, identifierB, identifierA }) ~= nil
end

local function giftsFor(identifier)
    local rows = MySQL.query.await([[
        SELECT g.id, g.item_id, u.username, u.metadata FROM shop_gifts g
        LEFT JOIN users u ON u.identifier = g.sender_identifier
        WHERE g.receiver_identifier = ? AND g.claimed = 0 ORDER BY g.id
    ]], { identifier }) or {}
    local gifts = {}
    for _, row in ipairs(rows) do
        local item = C.present(row.item_id)
        if item then
            local ok, meta = pcall(json.decode, row.metadata or '{}')
            gifts[#gifts + 1] = {
                giftId = row.id,
                fromUsername = row.username or 'Player',
                fromAvatar = core:GetAvatar(ok and meta or nil),
                item = item,
            }
        end
    end
    return gifts
end

lib.callback.register('shop:server:giftItem', function(source, itemId, targetUserId, creatorCode)
    local player = getPlayer(source)
    if not player then return false, 'Player not loaded' end
    if not Guard.rateLimit(source, 'shopGift', 3, 5000) or busy[source] then return false, 'Please wait a moment.' end
    if type(itemId) ~= 'string' or not C.get(itemId) or not C.isForSale(itemId) then return false, 'This item cannot be gifted.' end
    targetUserId = Guard.toInt(targetUserId, 1)
    if not targetUserId or targetUserId == player.userId then return false, 'Choose a friend to gift.' end

    local target = MySQL.single.await('SELECT identifier, metadata FROM users WHERE id = ?', { targetUserId })
    if not target then return false, 'Player not found.' end
    if not areFriends(player.identifier, target.identifier) then return false, 'You can only gift friends.' end

    local ok, targetMeta = pcall(json.decode, target.metadata or '{}')
    local targetUnlocked = ok and type(targetMeta) == 'table' and type(targetMeta.unlocked_items) == 'table' and targetMeta.unlocked_items or {}
    local online = core:GetPlayerByIdentifier(target.identifier)
    if online then targetUnlocked = unlockedOf(online) end
    if targetUnlocked[itemId] then return false, 'Your friend already owns this item.' end
    if MySQL.scalar.await('SELECT 1 FROM shop_gifts WHERE receiver_identifier = ? AND item_id = ? AND claimed = 0', { target.identifier, itemId }) then
        return false, 'Your friend already has this gift waiting.'
    end

    busy[source] = true
    local charged, err = charge(source, player, itemId, type(creatorCode) == 'string' and creatorCode or nil, ('Gifted %s'):format(itemId))
    if charged then
        MySQL.insert.await('INSERT INTO shop_gifts (sender_identifier, receiver_identifier, item_id, price) VALUES (?, ?, ?, ?)', {
            player.identifier, target.identifier, itemId, math.floor(tonumber(C.get(itemId).price) or 0),
        })
        if online then
            TriggerClientEvent('shop:setGifts', online.source, giftsFor(target.identifier))
        end
        core:Log('SUCCESS', ('Gifted %s to user %s'):format(itemId, targetUserId), source)
    end
    busy[source] = nil
    return charged, err
end)

lib.callback.register('shop:server:claimGift', function(source, giftId)
    local player = getPlayer(source)
    giftId = Guard.toInt(giftId, 1)
    if not player or not giftId then return false, 'Gift not found' end
    local gift = MySQL.single.await('SELECT * FROM shop_gifts WHERE id = ? AND receiver_identifier = ?', { giftId, player.identifier })
    if not gift then return false, 'Gift not found' end
    if gift.claimed == 1 or gift.claimed == true then return true end
    local changed = MySQL.update.await('UPDATE shop_gifts SET claimed = 1 WHERE id = ? AND claimed = 0', { giftId })
    if (changed or 0) == 0 then return true end
    grant(source, player, gift.item_id)
    pushPurchased(source, player)
    return true
end)

lib.callback.register('shop:server:getOutfitLinkedItems', function(source, itemId)
    local player = getPlayer(source)
    local item = type(itemId) == 'string' and C.get(itemId)
    if not player or not item or item.category ~= 'outfits' or not owns(source, player, itemId) then
        return nil
    end
    return item.linkedItems or {}
end)

local function refundTokens(source, player)
    local month = os.date('!%Y-%m')
    local state = metadataOf(player).refundTokens
    if type(state) ~= 'table' or state.month ~= month then
        state = { month = month, used = 0 }
        core:SetMetadata(source, 'refundTokens', state)
    end
    return math.max(0, REFUND_TOKENS_PER_MONTH - (state.used or 0)), state
end

local function refundable(player)
    return MySQL.query.await([[
        SELECT id, item_id, price FROM shop_purchases
        WHERE identifier = ? AND refunded = 0 AND price > 0 AND created_at >= FROM_UNIXTIME(?) ORDER BY id DESC
    ]], { player.identifier, os.time() - REFUND_WINDOW_SECONDS }) or {}
end

local function pushRefunds(source, player)
    local items = {}
    for _, row in ipairs(refundable(player)) do
        local presentation = C.present(row.item_id)
        if presentation and unlockedOf(player)[row.item_id] then
            presentation.coins = row.price
            items[#items + 1] = presentation
        end
    end
    TriggerClientEvent('shop:setRefunds', source, items, (refundTokens(source, player)))
end

lib.callback.register('shop:server:refundItem', function(source, itemId)
    local player = getPlayer(source)
    if not player or type(itemId) ~= 'string' then return false end
    if not Guard.rateLimit(source, 'shopRefund', 2, 5000) or busy[source] then return false end
    local tokens, state = refundTokens(source, player)
    if tokens <= 0 then
        core:Notify(source, 'error', 'You have no refund tokens left this month.')
        return false
    end
    local purchase
    for _, row in ipairs(refundable(player)) do
        if row.item_id == itemId then purchase = row break end
    end
    if not purchase or not unlockedOf(player)[itemId] then
        core:Notify(source, 'error', 'This purchase can no longer be refunded.')
        return false
    end

    busy[source] = true
    local changed = MySQL.update.await('UPDATE shop_purchases SET refunded = 1 WHERE id = ? AND refunded = 0', { purchase.id })
    if (changed or 0) > 0 then
        local unlocked = unlockedOf(player)
        unlocked[itemId] = nil
        local item = C.get(itemId)
        for _, linked in ipairs(item and item.linkedItems or {}) do
            unlocked[linked] = nil
        end
        core:SetMetadata(source, 'unlocked_items', unlocked)
        state.used = (state.used or 0) + 1
        core:SetMetadata(source, 'refundTokens', state)
        core:AddCoins(source, purchase.price, ('Refund %s'):format(itemId))
        pushPurchased(source, player)
        pushRefunds(source, player)
    end
    busy[source] = nil
    return (changed or 0) > 0
end)

---------------------------------------------------------------------------
-- Usernames
---------------------------------------------------------------------------

local function validateUsername(source, player, username)
    local limits = { min = 3, max = 20 }
    local clean = Guard.username(username, limits.min, limits.max)
    if not clean then
        return nil, ('Usernames are %s-%s letters, numbers, _ - or .'):format(limits.min, limits.max)
    end
    if player and clean == player.username then
        return nil, 'That is already your username.'
    end
    if GetResourceState('profanity') == 'started' then
        local ok, isClean = pcall(function() return exports.profanity:IsClean(clean) end)
        if ok and isClean == false then return nil, 'That username is not allowed.' end
    end
    if MySQL.scalar.await('SELECT id FROM users WHERE username = ? LIMIT 1', { clean }) then
        return nil, 'Username already taken'
    end
    return clean
end

lib.callback.register('shop:server:checkUsername', function(source, username)
    if not Guard.rateLimit(source, 'usernameCheck', 10, 5000) then return false, 'Please wait a moment.' end
    local clean, err = validateUsername(source, getPlayer(source), username)
    return clean ~= nil, err
end)

lib.callback.register('shop:server:purchaseUsernameChange', function(source, username)
    local player = getPlayer(source)
    if not player then return false, 'Player not loaded' end
    if not Guard.rateLimit(source, 'usernameBuy', 2, 5000) or busy[source] then return false, 'Please wait a moment.' end
    local clean, err = validateUsername(source, player, username)
    if not clean then return false, err end
    local price = sharedConfig.usernameChangeCost or 1000
    if (player.coins or 0) < price then return false, 'Insufficient coins' end

    busy[source] = true
    local ok = core:RemoveCoins(source, price, 'Username change')
    if ok then
        local previous = player.username
        core:SetUsername(source, clean)
        MySQL.insert('INSERT INTO shop_purchases (identifier, item_id, price) VALUES (?, ?, ?)', { player.identifier, 'username_change', price })
        core:Log('INFO', ('Username changed from %s to %s'):format(previous, clean), source)
    end
    busy[source] = nil
    return ok, ok and nil or 'Transaction failed'
end)

---------------------------------------------------------------------------
-- Locker: skins, favorites, emotes, backgrounds, lobby weapon
---------------------------------------------------------------------------

local function isVehicleBase(base) return skinBases.vehicles[base] ~= nil end

--- Whether `skinId` is a valid, owned skin for `baseWeapon`.
local function canUseSkin(source, player, baseWeapon, skinId)
    if skinId == 'default' or skinId == 'random' then return true end
    if type(skinId) ~= 'string' then return false end
    if baseWeapon == smokes.base then
        return smokes.items[skinId] ~= nil and owns(source, player, skinId)
    end
    if isVehicleBase(baseWeapon) then
        local livery = C.vehicles[skinId]
        return livery ~= nil and owns(source, player, skinId)
    end
    local weapon = C.weapons[skinId]
    if not weapon or slots.base(weapon.baseWeapon or '') ~= slots.base(baseWeapon) then
        return false
    end
    return owns(source, player, skinId)
end

local function isKnownBase(base)
    return type(base) == 'string' and (skinBases.weapons[slots.base(base)] ~= nil or isVehicleBase(base) or base == smokes.base)
end

--- The weapon to actually give: the player's equipped (owned) skin for this weapon's slot, or the weapon itself.
--- Used by match loadouts and the K-menu so equipped skins show in hand.
exports('ResolveWeaponSkin', function(source, weaponName)
    if type(weaponName) ~= 'string' then return weaponName end
    -- AP pistols share the pistol locker slot but fire full-auto; keep them as they are.
    if weaponName:find('APPISTOL', 1, true) then return weaponName end
    local player = getPlayer(source)
    local base = slots.base(weaponName)
    if not player or not skinBases.weapons[base] then return weaponName end
    local skinId = slots.selected(metadataOf(player), base)
    if skinId == 'random' then
        local owned = {}
        for id, weapon in pairs(C.weapons) do
            if slots.base(weapon.baseWeapon or '') == base and owns(source, player, id) then owned[#owned + 1] = id end
        end
        skinId = #owned > 0 and owned[math.random(#owned)] or 'default'
    end
    if skinId == 'default' or not canUseSkin(source, player, base, skinId) or not core:GetWeapon(skinId) then
        return weaponName
    end
    return skinId
end)

lib.callback.register('shop:server:equipProfileSkin', function(source, categoryKey, baseWeapon, skinId)
    local player = getPlayer(source)
    if not player or not Guard.rateLimit(source, 'equipSkin', 10, 3000) then return false end
    if not isKnownBase(baseWeapon) or not canUseSkin(source, player, baseWeapon, skinId) then return false end
    local base = isVehicleBase(baseWeapon) and baseWeapon or slots.base(baseWeapon)
    core:SetMetadata(source, GetSkinKey(base), skinId ~= 'default' and skinId or nil)
    return true
end)

lib.callback.register('shop:server:getOwnedSkins', function(source, baseWeapon)
    local player = getPlayer(source)
    local weaponIds, liveryIds = {}, {}
    if not player or not isKnownBase(baseWeapon) then return weaponIds, liveryIds, {} end

    if baseWeapon == smokes.base then
        for id in pairs(smokes.items) do
            if owns(source, player, id) then weaponIds[#weaponIds + 1] = id end
        end
    elseif isVehicleBase(baseWeapon) then
        for id in pairs(C.vehicles) do
            if owns(source, player, id) then liveryIds[#liveryIds + 1] = id end
        end
    else
        local base = slots.base(baseWeapon)
        for id, weapon in pairs(C.weapons) do
            if slots.base(weapon.baseWeapon or '') == base and owns(source, player, id) then
                weaponIds[#weaponIds + 1] = id
            end
        end
    end
    table.sort(weaponIds)
    table.sort(liveryIds)

    local favorites = metadataOf(player).favorite_skins
    favorites = type(favorites) == 'table' and favorites[baseWeapon] or nil
    return weaponIds, liveryIds, type(favorites) == 'table' and favorites or {}
end)

lib.callback.register('shop:server:setFavoriteSkin', function(source, baseWeapon, skinId, enabled)
    local player = getPlayer(source)
    if not player or not Guard.rateLimit(source, 'favorite', 15, 5000) then return false end
    if not isKnownBase(baseWeapon) or type(skinId) ~= 'string' or not canUseSkin(source, player, baseWeapon, skinId) then return false end
    local favorites = metadataOf(player).favorite_skins
    favorites = type(favorites) == 'table' and favorites or {}
    local entry = type(favorites[baseWeapon]) == 'table' and favorites[baseWeapon] or {}
    entry[skinId] = enabled == true or nil
    favorites[baseWeapon] = next(entry) and entry or nil
    core:SetMetadata(source, 'favorite_skins', favorites)
    return true
end)

lib.callback.register('shop:server:setFavoriteClothing', function(source, clothingId, enabled)
    local player = getPlayer(source)
    if not player or not Guard.rateLimit(source, 'favorite', 15, 5000) then return false end
    if type(clothingId) ~= 'string' or not C.clothing[clothingId] then return false end
    local favorites = metadataOf(player).favorite_clothing
    favorites = type(favorites) == 'table' and favorites or {}
    favorites[clothingId] = enabled == true or nil
    core:SetMetadata(source, 'favorite_clothing', favorites)
    return true
end)

lib.callback.register('shop:server:canEquipItem', function(source, itemId)
    local player = getPlayer(source)
    if not player or type(itemId) ~= 'string' or not C.available[itemId] then return false end
    return owns(source, player, itemId)
end)

lib.callback.register('shop:server:equipEmoteSlot', function(source, slotIndex, emoteId)
    local player = getPlayer(source)
    slotIndex = Guard.toInt(slotIndex, 1, EMOTE_SLOT_COUNT)
    if not player or not slotIndex then return false end
    if emoteId ~= nil and (type(emoteId) ~= 'string' or not emotes[emoteId]) then return false end
    local current = metadataOf(player).emoteSlots
    current = type(current) == 'table' and current or {}
    current[tostring(slotIndex)] = emoteId
    core:SetMetadata(source, 'emoteSlots', current)
    return true
end)

local backgroundIds = {}
for _, item in ipairs(backgrounds) do backgroundIds[item.id] = true end

lib.callback.register('shop:server:equipBackground', function(source, backgroundId)
    local player = getPlayer(source)
    if not player or type(backgroundId) ~= 'string' or not backgroundIds[backgroundId] then return false end
    if C.get(backgroundId) and not owns(source, player, backgroundId) then return false end
    core:SetMetadata(source, 'equippedBackground', backgroundId)
    return true
end)

local function lobbyModel(display)
    if type(display) ~= 'table' then return false end
    return display.skin ~= 'default' and display.skin ~= 'random' and display.skin or display.base
end

lib.callback.register('shop:server:getLobbyDisplayWeapon', function(source)
    local player = getPlayer(source)
    local display = player and metadataOf(player).lobbyWeapon
    return type(display) == 'table' and display or false
end)

lib.callback.register('shop:server:setLobbyDisplayWeapon', function(source, data)
    local player = getPlayer(source)
    if not player or not Guard.rateLimit(source, 'lobbyWeapon', 5, 3000) then return false end
    local display = false
    if type(data) == 'table' then
        local base, skin = data.base, data.skin
        if type(base) ~= 'string' or not skinBases.weapons[slots.base(base)] or skin == 'random' then return false end
        if not canUseSkin(source, player, base, skin) then return false end
        display = { base = base, skin = skin }
    elseif data ~= false and data ~= nil then
        return false
    end
    core:SetMetadata(source, 'lobbyWeapon', display or nil)
    if GetResourceState('ranked') == 'started' then
        pcall(function() exports.ranked:SetLobbyWeapon(source, lobbyModel(display)) end)
    end
    return true
end)

exports('GetLobbyWeaponModel', function(source)
    local player = getPlayer(source)
    return player and lobbyModel(metadataOf(player).lobbyWeapon) or false
end)

---------------------------------------------------------------------------
-- Gang weapons and the test range
---------------------------------------------------------------------------

lib.callback.register('shop:server:getGangWeapons', function(source)
    local player = getPlayer(source)
    if not player then return {} end
    local allowed = core:GetGangWeaponPermissions(source)
    local unlocked = unlockedOf(player)
    local list = {}
    for id, weapon in pairs(gangWeapons) do
        list[#list + 1] = {
            id = id,
            label = weapon.label,
            gang = weapon.gang,
            type = weapon.type,
            image = weapon.image,
            allowed = allowed[id] == true,
            claimed = unlocked[id] == true,
        }
    end
    table.sort(list, function(a, b)
        if a.gang == b.gang then return a.label < b.label end
        return a.gang < b.gang
    end)
    return list
end)

lib.callback.register('shop:server:claimGangWeapon', function(source, weaponId)
    local player = getPlayer(source)
    if not player then return { success = false, message = 'Player not loaded.' } end
    local weapon = type(weaponId) == 'string' and gangWeapons[weaponId]
    if not weapon then return { success = false, message = 'Unknown gang weapon.' } end
    if not core:CanUseGangWeapon(source, weaponId) then
        return { success = false, message = ('You need the %s Discord role to claim this weapon.'):format(weapon.gang) }
    end
    if unlockedOf(player)[weaponId] then
        return { success = true, message = ('%s is already in your Locker.'):format(weapon.label) }
    end
    grant(source, player, weaponId)
    pushPurchased(source, player)
    return { success = true, message = ('%s claimed. Equip it from Locker > Skins.'):format(weapon.label) }
end)

lib.callback.register('shop:server:enterTestGun', function(source, itemId)
    local player = getPlayer(source)
    if not player then return false, 'Player not loaded' end
    if not Guard.rateLimit(source, 'testGun', 2, 5000) then return false, 'Please wait a moment.' end
    local weapon = type(itemId) == 'string' and C.weapons[itemId]
    if not weapon or not C.available[itemId] then return false, 'This item cannot be tested.' end
    if gangWeapons[itemId] and not core:CanUseGangWeapon(source, itemId) then
        return false, ('You need the %s Discord role to use this weapon.'):format(gangWeapons[itemId].gang)
    end
    local activity = Guard.activity(source)
    if activity and activity ~= 'aimtraining' then return false, 'Leave your current activity first.' end
    if GetResourceState('aimtraining') ~= 'started' then return false, 'The test range is unavailable.' end
    local ok, err = exports.aimtraining:EnterTestRange(source, itemId, weapon.type)
    return ok == true, err
end)

---------------------------------------------------------------------------
-- Initial sync
---------------------------------------------------------------------------

local function syncPlayer(source)
    local player = getPlayer(source)
    if not player then return end
    local metadata = metadataOf(player)
    sendStore(source, player)
    pushPurchased(source, player)
    TriggerClientEvent('shop:setGifts', source, giftsFor(player.identifier))
    TriggerClientEvent('shop:setFavorites', source, type(metadata.favorite_clothing) == 'table' and metadata.favorite_clothing or {})
    pushRefunds(source, player)
    local background = metadata.equippedBackground
    TriggerClientEvent('shop:setBackground', source, backgroundIds[background] and background or 'nyrai_default', owns(source, player, 'nyrai_harbor'))
end

RegisterNetEvent('shop:server:fetchStore', function()
    local src = source
    if not Guard.rateLimit(src, 'fetchStore', 3, 10000) then return end
    syncPlayer(src)
end)

AddEventHandler('playerDropped', function()
    busy[source] = nil
end)
