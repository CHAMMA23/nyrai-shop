local backgrounds = require 'config.backgrounds'
local ui = exports.ui
local preview = false
local stageTextures = CreateRuntimeTxd('nyrai_lobby_stage')
for _, name in ipairs({ 'field', 'pad-idle', 'pad-active', 'beam' }) do
    CreateRuntimeTextureFromImage(stageTextures, name, 'images/lobby-' .. name .. '.png')
end

local selected = 'nyrai_default'
local scenery = { nyrai_emerald = true, nyrai_harbor = true }
local loaded = {}
local sceneDui, sceneId, sceneReady, sceneDeadline
local sceneGeneration, nextFrame = 0, 0
local function stopScene()
    sceneGeneration = sceneGeneration + 1
    sceneReady, sceneId = false, nil
    if sceneDui then SetDuiUrl(sceneDui, "about:blank") end
end
RegisterNUICallback('lobbyBackgroundReady', function(data, cb)
    if sceneDui and tostring(data.token) == tostring(sceneGeneration) and data.scene == sceneId then
        sceneReady = true
    end
    cb(true)
end)
local function ensureScene()
    if not scenery[selected] and not sceneId then return end
    if sceneId == selected then return end
    stopScene()
    if not scenery[selected] then return end
    sceneId = selected
    local url = ('https://cfx-nui-%s/scenes/index.html?scene=%s&generation=%s&resource=%s')
        :format(GetCurrentResourceName(), selected, sceneGeneration, GetCurrentResourceName())
    sceneDeadline = GetGameTimer() + 10000
    if sceneDui then
        SetDuiUrl(sceneDui, url)
    else
        sceneDui = CreateDui(url, 1280, 720)
        if sceneDui then
            CreateRuntimeTextureFromDuiHandle(stageTextures, 'animated-scene', GetDuiHandle(sceneDui))
        end
    end
end
AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() and sceneDui then DestroyDui(sceneDui) end
end)
local ownsRift = false
local function apply(override)
    if type(override) == 'string' then
        selected = scenery[override] and override or 'nyrai_default'
    end
    if selected == 'nyrai_harbor' and not ownsRift then selected = 'nyrai_default' end
    -- Load each texture once, only when selected. Never create a browser per frame.
    if scenery[selected] and not loaded[selected] then
        loaded[selected] = CreateRuntimeTextureFromImage(stageTextures, selected, 'images/' .. selected .. '.png') ~= nil
    end
    local available = {}
    for _, item in ipairs(backgrounds) do
        if item.id ~= 'nyrai_harbor' or ownsRift then available[#available + 1] = item end
    end
    ui:setBackgrounds(available)
    ui:setEquippedBackgroundId(selected)
end

-- Locker previews retain the reference's black-key game texture.
function DrawProfileBackground(camera, depth)
    if not DoesCamExist(camera) or not IsCamActive(camera) then
        return false
    end
    local right, forward, up, origin = GetCamMatrix(camera)
    local width, height = GetActiveScreenResolution()
    if height <= 0 then
        return false
    end
    local halfHeight = math.tan(math.rad(math.max(GetCamFov(camera), 25.0) * 0.5)) * depth * 1.02
    local halfWidth = halfHeight * width / height
    local plane = origin + forward * depth
    local points = {
        plane - right * halfWidth + up * halfHeight,
        plane - right * halfWidth - up * halfHeight,
        plane + right * halfWidth - up * halfHeight,
        plane + right * halfWidth + up * halfHeight,
    }
    local function triangle(a, b, c)
        DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, 0, 0, 0, 255)
    end
    triangle(points[1], points[2], points[3])
    triangle(points[3], points[4], points[1])
    return true
end

-- The lobby follows the reference's native camera path. Static artwork sits
-- behind the peds; one isolated animation texture supplies scenery only.
local function drawLobbyStage(camera, scene)
    -- Script-camera parameters can already describe the destination while GTA
    -- is still interpolating. Follow the camera actually rendering this frame.
    local rotation = GetFinalRenderedCamRot(2)
    local origin = GetFinalRenderedCamCoord()
    local pitch, roll, yaw = math.rad(rotation.x), math.rad(rotation.y), math.rad(rotation.z)
    local cp, sp, cy, sy = math.cos(pitch), math.sin(pitch), math.cos(yaw), math.sin(yaw)
    local forward = vector3(-sy * cp, cy * cp, sp)
    local baseRight, baseUp = vector3(cy, sy, 0.0), vector3(sy * sp, -cy * sp, cp)
    local right = baseRight * math.cos(roll) - baseUp * math.sin(roll)
    local up = baseRight * math.sin(roll) + baseUp * math.cos(roll)
    local width, height = GetActiveScreenResolution()
    if not height or height <= 0 or width <= 0 then
        return
    end
    local aspect = width / height
    local tangent = math.tan(math.rad(GetFinalRenderedCamFov() * 0.5))
    local function quad(texture, x, y, w, h, depth, alpha)
        local halfHeight = tangent * depth
        local halfWidth = halfHeight * aspect
        local center = origin
            + forward * depth
            + right * ((x - 0.5) * 2.0 * halfWidth)
            + up * ((0.5 - y) * 2.0 * halfHeight)
        local horizontal, vertical = right * (w * halfWidth), up * (h * halfHeight)
        local a, b = center - horizontal + vertical, center - horizontal - vertical
        local c, d = center + horizontal - vertical, center + horizontal + vertical
        DrawTexturedPoly(
            a.x,
            a.y,
            a.z,
            b.x,
            b.y,
            b.z,
            c.x,
            c.y,
            c.z,
            255,
            255,
            255,
            alpha,
            'nyrai_lobby_stage',
            texture,
            0.0,
            0.0,
            1.0,
            0.0,
            1.0,
            1.0,
            1.0,
            1.0,
            1.0
        )
        DrawTexturedPoly(
            c.x,
            c.y,
            c.z,
            d.x,
            d.y,
            d.z,
            a.x,
            a.y,
            a.z,
            255,
            255,
            255,
            alpha,
            'nyrai_lobby_stage',
            texture,
            1.0,
            1.0,
            1.0,
            1.0,
            0.0,
            1.0,
            0.0,
            0.0,
            1.0
        )
    end
    if scenery[selected] and loaded[selected] then
        local imageAspect = 16.0 / 9.0
        local w = 1.04 * math.max(1.0, imageAspect / aspect)
        local h = 1.04 * math.max(1.0, aspect / imageAspect)
        local texture = sceneReady and 'animated-scene' or selected
        quad(texture, 0.5, 0.5, w, h, 15.0, 255)
    else
        quad('field', 0.5, 0.5, 1.04, 1.04, 15.0, 255)
    end
    if not scene.visible then
        return
    end
    for _, pad in ipairs(scene.pads) do
        local hovered = scene.hovered == pad.index
        local w = pad.platformWidth
        local characterHeight = pad.feetY - pad.headY
        local beamHeight = characterHeight * 1.5
        if pad.occupied or hovered then
            quad(
                'beam',
                pad.feetX,
                pad.feetY - characterHeight * 0.5,
                w * 2.0,
                beamHeight,
                14.95,
                hovered and 255 or 115
            )
        end
        -- Artwork includes transparent margins for the pad's surrounding glow.
        local textureWidth = w * 1536.0 / 640.0
        quad(
            (pad.occupied or hovered) and 'pad-active' or 'pad-idle',
            pad.feetX,
            pad.feetY,
            textureWidth,
            textureWidth * aspect / 3.0,
            14.9,
            255
        )
    end
end

RegisterNetEvent('shop:setBackground', function(id, owned)
    ownsRift = owned == true
    apply(id or 'nyrai_default')
end)
AddEventHandler('shop:backgroundEquipped', apply)
RegisterNetEvent('core:onSetMetadata', function(key, value)
    if key == 'equippedBackground' then
        apply(value or 'nyrai_default')
    end
end)
AddEventHandler('uis:onReady', apply)
-- The shop selection is synchronized by its server snapshot and equip acknowledgments.
CreateThread(function()
    while not LocalPlayer.state.uisReady or not LocalPlayer.state.isLoaded do
        Wait(100)
    end
    apply()
end)

AddEventHandler('shop:inPreview', function(active)
    preview = active
end)
CreateThread(function()
    while true do
        local cam = not preview
            and GetResourceState('ranked') == 'started'
            and exports.ranked:getPodiumCamera()
        if cam and DoesCamExist(cam) and IsCamActive(cam) then
            ensureScene()
            if sceneId and sceneDui and sceneDeadline and not sceneReady and GetGameTimer() > sceneDeadline then
                SetDuiUrl(sceneDui, "about:blank")
                sceneDeadline = nil -- Keep the static fallback; no retry loop during this visit.
            end
            local now = GetGameTimer()
            if sceneReady and sceneDui and now >= nextFrame then
                nextFrame = now + 40
                SendDuiMessage(sceneDui, json.encode({ type = 'lobby-clock', time = now / 1000 }))
            end
            drawLobbyStage(cam, exports.ranked:getLobbySceneState())
            Wait(0)
        else
            if sceneId then stopScene() end
            Wait(100)
        end
    end
end)
