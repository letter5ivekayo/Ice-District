local camActive = false
local cam = nil
local gaps = { ahead = nil, behind = nil }

local freeLook = false
local lookYaw, lookPitch = 0.0, 0.0
local facing = 'forward'    -- which way the camera points by default: 'forward' or 'rear'
local zoomOffset, zoomTarget = 0.0, 0.0   -- camera push-in (+) / pull-back (-) in meters along its view direction (mouse wheel zoom)

local target = nil          -- locked-on vehicle entity
local targetData = nil      -- { ahead, dist, time, closing, visible }
local occludedSince = nil   -- game timer when the target first went out of line of sight

local lastSend = 0          -- last time the HUD was pushed to the overlay
local hudVisible = false

-- cached natives / math (cheaper lookups inside hot loops)
local abs, max, min, floor = math.abs, math.max, math.min, math.floor

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

-- Model dimensions never change, so read them once per model instead of every frame / scan.
local dimsCache = {}

local function getDims(veh)
    local model = GetEntityModel(veh)
    local d = dimsCache[model]
    if not d then
        local mn, mx = GetModelDimensions(model)
        d = { minY = mn.y, maxZ = mx.z, len = mx.y - mn.y }
        dimsCache[model] = d
    end
    return d
end

local function vehicleLength(veh)
    return getDims(veh).len
end

local function rearMount(veh, d)
    local m = Config.RearMount
    return GetOffsetFromEntityInWorldCoords(veh, 0.0, d.minY + m.y, d.maxZ + m.z)
end

-- ---------------------------------------------------------------------------
-- Line of sight (non-blocking)
--
-- The old version used StartExpensiveSynchronousShapeTestLosProbe, which freezes the game thread
-- until the probe finishes. These use the asynchronous probe instead: start it, collect the
-- result a tick or two later. The slot is always collected, so handles never leak.
-- ---------------------------------------------------------------------------

local losHandle = nil
local losVisible = true

local function pollLos()
    if not losHandle then return end
    local state, hit = GetShapeTestResult(losHandle)
    if state ~= 1 then                       -- 1 = still running; 0 = invalid; 2 = ready
        if state == 2 then losVisible = (hit == 0) end
        losHandle = nil
    end
end

local function resetLos()
    losVisible = true                        -- a pending probe (if any) is still collected by pollLos
end

-- Returns the last known visibility and keeps one probe in flight at a time
local function updateLos(veh, other)
    pollLos()
    if not losHandle then
        local from = rearMount(veh, getDims(veh))
        local to = GetOffsetFromEntityInWorldCoords(other, 0.0, 0.0, getDims(other).maxZ * 0.6)
        -- flag 1 = world/map geometry only
        losHandle = StartShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, veh, 4)
    end
    return losVisible
end

-- One-off blocking check, only used when the player presses the lock key
local function hasLineOfSightNow(veh, other)
    local from = rearMount(veh, getDims(veh))
    local to = GetOffsetFromEntityInWorldCoords(other, 0.0, 0.0, getDims(other).maxZ * 0.6)
    local handle = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, veh, 4)
    local _, hit = GetShapeTestResult(handle)
    return hit == 0
end

local function distParts(m)
    if Config.Units == 'imperial' then
        return floor(m * 3.28084 + 0.5), 'ft'
    end
    return floor(m + 0.5), 'm'
end

local function speedParts(ms)
    if Config.Units == 'imperial' then
        return floor(ms * 2.23694 + 0.5), 'mph'
    end
    return floor(ms * 3.6 + 0.5), 'km/h'
end

local function fmtDistance(m)
    local v, u = distParts(m)
    return ('%d %s'):format(v, u)
end

local function tier(t)
    if not t then return 'none' end
    if t < Config.CloseGap then return 'close' end
    if t < Config.MidGap then return 'mid' end
    return 'ok'
end

local function notify(msg)
    SendNUIMessage({ type = 'toast', text = msg })
end

-- ---------------------------------------------------------------------------
-- Gap detection (nearest car ahead / behind)
-- ---------------------------------------------------------------------------

local function scanGaps(veh)
    local myPos = GetEntityCoords(veh)
    local fwd = GetEntityForwardVector(veh)
    local fx, fy = fwd.x, fwd.y
    local rightX, rightY = fy, -fx
    local mySpeed = GetEntitySpeed(veh)
    local myHalf = vehicleLength(veh) / 2
    local maxLat, maxRange = Config.MaxLateral, Config.MaxRange
    local playersOnly = Config.PlayersOnly

    local aheadE, aheadD, behindE, behindD

    local pool = GetGamePool('CVehicle')
    for i = 1, #pool do
        local other = pool[i]
        if other ~= veh then
            -- cheap geometry first; the more expensive checks only run for cars that could win
            local pos = GetEntityCoords(other)
            local rx, ry = pos.x - myPos.x, pos.y - myPos.y
            local f = rx * fx + ry * fy                -- distance along my heading
            if abs(f) <= maxRange then
                local l = rx * rightX + ry * rightY    -- distance sideways
                if abs(l) <= maxLat then
                    -- bumper-to-bumper distance
                    local dist = max(0.0, abs(f) - myHalf - vehicleLength(other) / 2)
                    local isAhead = f > 0

                    local beats
                    if isAhead then beats = (not aheadD) or dist < aheadD
                    else beats = (not behindD) or dist < behindD end

                    if beats then
                        local driver = GetPedInVehicleSeat(other, -1)
                        if driver ~= 0 and (not playersOnly or IsPedAPlayer(driver)) then
                            if isAhead then aheadE, aheadD = other, dist
                            else behindE, behindD = other, dist end
                        end
                    end
                end
            end
        end
    end

    -- Time gap = how long the trailing car needs to cover the distance at its own speed
    local ahead, behind
    if aheadE then
        ahead = {
            entity = aheadE, dist = aheadD, speed = GetEntitySpeed(aheadE),
            time = mySpeed >= Config.MinSpeedForTime and (aheadD / mySpeed) or nil,
        }
    end
    if behindE then
        local s = GetEntitySpeed(behindE)
        behind = {
            entity = behindE, dist = behindD, speed = s,
            time = s >= Config.MinSpeedForTime and (behindD / s) or nil,
        }
    end

    gaps.ahead, gaps.behind = ahead, behind
end

-- ---------------------------------------------------------------------------
-- Locked target (closest vehicle)
-- ---------------------------------------------------------------------------

local function clearTarget()
    target, targetData, occludedSince = nil, nil, nil
    resetLos()
end

local function updateTarget(veh)
    if not target then
        targetData = nil
        occludedSince = nil
        return
    end

    local myPos = GetEntityCoords(veh)
    local keepRange = max(Config.LockKeepRange, Config.LockRange)
    if not DoesEntityExist(target) or #(GetEntityCoords(target) - myPos) > keepRange then
        clearTarget()
        return
    end

    local rel = GetEntityCoords(target) - myPos
    local straight = #rel
    local fwd = GetEntityForwardVector(veh)
    local isAhead = (rel.x * fwd.x + rel.y * fwd.y) > 0

    local dist = max(0.0, straight - (vehicleLength(veh) + vehicleLength(target)) / 2)

    -- Time gap uses the trailing car's speed
    local trailingSpeed = isAhead and GetEntitySpeed(veh) or GetEntitySpeed(target)
    local time = trailingSpeed >= Config.MinSpeedForTime and (dist / trailingSpeed) or nil

    -- Closing speed: positive = gap shrinking, negative = gap growing
    local closing = 0.0
    if straight > 0.01 then
        local dir = rel / straight
        local relVel = GetEntityVelocity(target) - GetEntityVelocity(veh)
        closing = -(relVel.x * dir.x + relVel.y * dir.y + relVel.z * dir.z)
    end

    -- Line of sight: if a building/terrain blocks the view, hide the arrow and drop the lock after a while
    local visible = updateLos(veh, target)
    if visible then
        occludedSince = nil
    else
        occludedSince = occludedSince or GetGameTimer()
        if GetGameTimer() - occludedSince > Config.LockLostTime * 1000 then
            clearTarget()
            notify('Gap cam: lock lost (blocked from view).')
            return
        end
    end

    targetData = { ahead = isAhead, dist = dist, time = time, closing = closing, visible = visible }
end

-- ---------------------------------------------------------------------------
-- Camera (rear mount)
-- ---------------------------------------------------------------------------

local camToken = 0
local updateCam   -- defined below

-- Zoom collision: one async probe at a time, at most every ZoomCollisionInterval ms.
-- clipAllowed is how far (meters) the camera may travel before it would hit the map.
local clipHandle = nil
local clipFrom, clipLen = nil, 0.0
local clipWant, clipCur = 1000.0, 1000.0
local nextClipAt = 0

local function startCam(veh)
    if cam then return end
    local ease = Config.CamEase or 0
    zoomOffset, zoomTarget = 0.0, 0.0
    clipWant, clipCur = 1000.0, 1000.0

    cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamFov(cam, Config.Fov)
    updateCam(veh)   -- put the camera in place BEFORE it starts rendering, so it never shows a wrong spot
    SetCamActive(cam, true)
    RenderScriptCams(true, ease > 0, ease, true, false)

    -- Dedicated per-frame update so the camera tracks the car from the very first frame
    camToken = camToken + 1
    local token = camToken
    CreateThread(function()
        while cam and camToken == token do
            local v = GetVehiclePedIsIn(PlayerPedId(), false)
            if v ~= 0 then updateCam(v) end
            Wait(0)
        end
    end)
end

local function stopCam()
    if not cam then return end
    local ease = Config.CamEase or 0
    RenderScriptCams(false, ease > 0, ease, true, false)
    DestroyCam(cam, false)
    cam = nil
    camToken = camToken + 1   -- stops the per-frame thread right away
end

function updateCam(veh)
    if not cam then return end

    local d = getDims(veh)
    local mount = rearMount(veh, d)

    -- Zoom (mouse wheel) slides the camera along the way it is looking. The FOV never changes.
    if Config.ZoomEnabled then
        DisableControlAction(0, 241, true)  -- also stops the wheel doing its normal in-car action
        DisableControlAction(0, 242, true)
        if IsDisabledControlJustPressed(0, 241) then
            zoomTarget = min(Config.ZoomMaxIn, zoomTarget + Config.ZoomStep)      -- scroll up = push in
        elseif IsDisabledControlJustPressed(0, 242) then
            zoomTarget = max(-Config.ZoomMaxOut, zoomTarget - Config.ZoomStep)    -- scroll down = pull back
        end
    end
    local dt = GetFrameTime()
    zoomOffset = zoomOffset + (zoomTarget - zoomOffset) * min(1.0, dt * Config.ZoomSpeed)

    -- Free-look input (mouse / right stick)
    if freeLook then
        local dx = GetDisabledControlNormal(0, 1)  -- look left/right
        local dy = GetDisabledControlNormal(0, 2)  -- look up/down
        lookYaw = lookYaw - dx * Config.LookSensitivity
        lookPitch = max(Config.LookPitchMin,
            min(Config.LookPitchMax, lookPitch - dy * Config.LookSensitivity))
    end

    -- View direction: straight ahead or straight back, with free-look offsets applied on top
    local m = Config.RearMount
    local pitch = m.pitch + (freeLook and lookPitch or 0.0)
    local yaw = GetEntityHeading(veh) + (facing == 'rear' and 180.0 or 0.0) + (freeLook and lookYaw or 0.0)
    local yr, pr = math.rad(yaw), math.rad(pitch)
    local dir = vector3(-math.sin(yr) * math.cos(pr), math.cos(yr) * math.cos(pr), math.sin(pr))

    -- Zoom moves the camera itself along that direction
    local zoomLen = abs(zoomOffset)
    local travel = zoomLen

    -- Don't let the camera push through buildings or the ground (async, throttled)
    if Config.ZoomCollision then
        if clipHandle then
            local state, hit, endCoords = GetShapeTestResult(clipHandle)
            if state ~= 1 then
                if state == 2 then
                    if hit == 1 then
                        clipWant = #(endCoords - clipFrom) * 0.9
                    else
                        clipWant = 1000.0
                    end
                end
                clipHandle = nil
            end
        end

        if zoomLen > 0.05 then
            local now = GetGameTimer()
            if not clipHandle and now >= nextClipAt then
                nextClipAt = now + (Config.ZoomCollisionInterval or 50)
                local far = mount + dir * (zoomOffset >= 0 and zoomLen or -zoomLen)
                clipFrom = mount
                clipHandle = StartShapeTestLosProbe(mount.x, mount.y, mount.z, far.x, far.y, far.z, 1, veh, 4)
            end

            -- pull in instantly, ease back out (no popping through walls)
            if clipWant < clipCur then
                clipCur = clipWant
            else
                clipCur = min(clipWant, clipCur + 20.0 * dt)
            end
            travel = min(zoomLen, clipCur)
        else
            clipWant, clipCur = 1000.0, 1000.0
        end
    end

    local pos = mount + dir * (zoomOffset >= 0 and travel or -travel)

    SetCamCoord(cam, pos.x, pos.y, pos.z)
    SetCamRot(cam, pitch, 0.0, yaw, 2)
end

-- ---------------------------------------------------------------------------
-- HUD (sent to the NUI overlay)
-- ---------------------------------------------------------------------------

local function gapPayload(data)
    if not data then return nil end
    local dv, du = distParts(data.dist)
    -- pct: how close the car is (1.0 = touching, 0.0 = at the edge of the detection range), drives the bar
    local pct = max(0.0, min(1.0, 1.0 - data.dist / Config.MaxRange))
    return { time = data.time, dist = dv, unit = du, tier = tier(data.time), pct = pct }
end

local function buildPayload(veh)
    local payload = {
        type = 'update',
        accent = Config.AccentColor,
        bg = Config.HudBackgroundOpacity,
        ahead = gapPayload(gaps.ahead),
        behind = gapPayload(gaps.behind),
    }

    local sv, su = speedParts(GetEntitySpeed(veh))
    local zoomInfo = nil
    if abs(zoomOffset) > 0.3 then
        local zv, zu = distParts(abs(zoomOffset))
        zoomInfo = { dir = zoomOffset > 0 and 'in' or 'out', val = zv, unit = zu }
    end
    payload.info = { speed = sv, speedUnit = su, free = freeLook, cam = camActive, facing = facing, zoom = zoomInfo }

    if target and targetData then
        local dv, du = distParts(targetData.dist)
        local cv, cu = speedParts(abs(targetData.closing))
        payload.target = {
            ahead = targetData.ahead,
            time = targetData.time,
            dist = dv,
            unit = du,
            tier = tier(targetData.time),
            closing = targetData.closing >= 0,
            closingVal = cv,
            closingUnit = cu,
            visible = targetData.visible,
        }

        if Config.ShowTracker then
            local fwd = GetEntityForwardVector(veh)
            local rel = GetEntityCoords(target) - GetEntityCoords(veh)
            payload.tracker = {
                l = rel.x * fwd.y - rel.y * fwd.x,                 -- meters to my right
                f = rel.x * fwd.x + rel.y * fwd.y,                 -- meters ahead of me
                rh = GetEntityHeading(target) - GetEntityHeading(veh),
                myLen = vehicleLength(veh),
                tLen = vehicleLength(target),
                range = Config.Tracker.range,
                rangeLabel = fmtDistance(Config.Tracker.range),
            }
        end
    end

    return payload
end

-- Arrow floating above the locked car (hidden while it is behind buildings/terrain)
local function drawTargetMarker()
    local p = GetEntityCoords(target)
    DrawMarker(0, p.x, p.y, p.z + 2.2, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        0.6, 0.6, 0.6, 255, 70, 70, 200, true, true, 2, false, nil, nil, false)
end

-- ---------------------------------------------------------------------------
-- Main loops
-- ---------------------------------------------------------------------------

-- Scan for nearby cars
CreateThread(function()
    while true do
        pollLos()   -- always collect any finished probe, even when idle

        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped and (camActive or Config.ShowHudWithoutCam) then
            scanGaps(veh)
            updateTarget(veh)
            Wait(Config.ScanInterval)
        else
            gaps.ahead, gaps.behind = nil, nil
            if target then clearTarget() else targetData = nil end
            Wait(500)
        end
    end
end)

-- HUD push + target arrow. Only runs every frame while an arrow actually has to be drawn;
-- otherwise it sleeps until the next HUD refresh.
CreateThread(function()
    while true do
        local sleep = 250
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        local inDriverSeat = veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped

        if camActive and not inDriverSeat then
            -- left the vehicle: shut everything down
            camActive = false
            freeLook, lookYaw, lookPitch = false, 0.0, 0.0
            stopCam()
        end

        if inDriverSeat and (camActive or Config.ShowHudWithoutCam) then
            local now = GetGameTimer()
            if now - lastSend >= Config.HudUpdateInterval then
                lastSend = now
                SendNUIMessage(buildPayload(veh))
                hudVisible = true
            end

            if target and targetData and targetData.visible then
                drawTargetMarker()
                sleep = 0
            else
                sleep = Config.HudUpdateInterval
            end
        elseif hudVisible then
            SendNUIMessage({ type = 'hide' })
            hudVisible = false
        end

        Wait(sleep)
    end
end)

-- ---------------------------------------------------------------------------
-- Commands & keybinds
-- ---------------------------------------------------------------------------

local function inDriverSeat()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return nil end
    return veh
end

local function toggleCam()
    local veh = inDriverSeat()
    if not veh then return end

    camActive = not camActive
    freeLook, lookYaw, lookPitch = Config.FreeLookDefault, 0.0, 0.0
    facing = (Config.StartFacing == 'rear') and 'rear' or 'forward'
    if camActive then startCam(veh) else stopCam() end
end

local MAX_LOCK_PROBES = 6   -- at most this many blocking probes per key press

-- Lock onto the closest visible vehicle; press again to release
local function toggleLock()
    local veh = inDriverSeat()
    if not veh then
        notify('Gap cam: you must be in the driver seat.')
        return
    end
    if not (camActive or Config.ShowHudWithoutCam) then
        notify('Gap cam: turn the camera on first.')
        return
    end

    if target then
        clearTarget()
        notify('Gap cam: lock released.')
        return
    end

    -- collect candidates in range, nearest first, then probe only until one is visible
    local myPos = GetEntityCoords(veh)
    local range = Config.LockRange
    local candidates = {}
    local pool = GetGamePool('CVehicle')
    for i = 1, #pool do
        local other = pool[i]
        if other ~= veh then
            local d = #(GetEntityCoords(other) - myPos)
            if d <= range then
                local driver = GetPedInVehicleSeat(other, -1)
                if driver ~= 0 and (not Config.LockPlayersOnly or IsPedAPlayer(driver)) then
                    candidates[#candidates + 1] = { entity = other, dist = d }
                end
            end
        end
    end
    table.sort(candidates, function(a, b) return a.dist < b.dist end)

    local best, bestDist
    for i = 1, min(#candidates, MAX_LOCK_PROBES) do
        if hasLineOfSightNow(veh, candidates[i].entity) then
            best, bestDist = candidates[i].entity, candidates[i].dist
            break
        end
    end

    target = best
    occludedSince = nil
    resetLos()
    updateTarget(veh)

    if target then
        notify(('Gap cam: locked on (%s).'):format(fmtDistance(bestDist)))
    elseif Config.LockPlayersOnly then
        notify(('Gap cam: no visible players within %s.'):format(fmtDistance(Config.LockRange)))
    else
        notify(('Gap cam: no visible driven vehicle within %s.'):format(fmtDistance(Config.LockRange)))
    end
end

local function toggleFreeLook()
    if not camActive then return end
    freeLook = not freeLook
    lookYaw, lookPitch = 0.0, 0.0  -- re-centers when switching
end

-- Printed in the F8 console when the overlay page has loaded
RegisterNUICallback('ready', function(_, cb)
    print('[gapcam] overlay loaded')
    cb('ok')
end)

-- /gapcamtest shows the overlay with fake data for 6 seconds (works on foot, no camera needed)
RegisterCommand('gapcamtest', function()
    print('[gapcam] sending test overlay')
    CreateThread(function()
        notify('Gap cam: UI test')
        local stop = GetGameTimer() + 6000
        while GetGameTimer() < stop do
            SendNUIMessage({
                type = 'update',
                accent = Config.AccentColor,
                bg = Config.HudBackgroundOpacity,
                ahead = { time = 0.84, dist = 23, unit = 'm', tier = 'mid', pct = 0.85 },
                behind = { time = 2.31, dist = 61, unit = 'm', tier = 'ok', pct = 0.6 },
                info = { speed = 120, speedUnit = 'km/h', free = true, cam = true, facing = 'forward' },
                target = {
                    ahead = true, time = 0.84, dist = 23, unit = 'm', tier = 'mid',
                    closing = true, closingVal = 8, closingUnit = 'km/h', visible = true,
                },
                tracker = {
                    l = 6.0, f = 24.0, rh = 20.0, myLen = 4.5, tLen = 4.5,
                    range = Config.Tracker.range, rangeLabel = fmtDistance(Config.Tracker.range),
                },
            })
            Wait(100)
        end
        SendNUIMessage({ type = 'hide' })
    end)
end, false)

RegisterCommand(Config.Command, toggleCam, false)
RegisterCommand(Config.LockCommand, toggleLock, false)
RegisterCommand(Config.FreeLookCommand, toggleFreeLook, false)
RegisterKeyMapping(Config.Command, 'Toggle gap cam', 'keyboard', Config.ToggleKey)
RegisterKeyMapping(Config.LockCommand, 'Gap cam: lock closest vehicle', 'keyboard', Config.LockKey)
RegisterKeyMapping(Config.FreeLookCommand, 'Gap cam: free-look', 'keyboard', Config.FreeLookKey)

-- Other resources can read the current gaps: exports.gapcam:GetGaps()
exports('GetGaps', function()
    return gaps
end)

-- exports.gapcam:GetTarget() -> { ahead, dist, time, closing, visible } or nil
exports('GetTarget', function()
    return targetData
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then stopCam() end
end)
