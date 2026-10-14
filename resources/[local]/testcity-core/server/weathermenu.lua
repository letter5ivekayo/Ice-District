local QBCore = exports['qb-core']:GetCoreObject()

local allowedWeather = {
    clear = true, extrasunny = true, clouds = true, overcast = true, foggy = true,
    smog = true, rain = true, thunder = true, snow = true, blizzard = true,
    neutral = true, clearing = true,
}
local allowedToggles = { freezetime = true, freezeweather = true, blackout = true }

local function ok(src)
    return true
end

local function notify(src, msg, kind)
    TriggerClientEvent('QBCore:Notify', src, msg, kind or 'success')
end

QBCore.Commands.Add('wmenu', 'Weather and time menu (dev)', {}, false, function(src)
    if not ok(src) then return end
    TriggerClientEvent('testcity-core:wmenu:open', src)
end, 'user')

RegisterNetEvent('testcity-core:server:wSetWeather', function(w)
    local src = source
    if not ok(src) then return end
    w = type(w) == 'string' and w:lower() or ''
    if not allowedWeather[w] then return end
    ExecuteCommand(('weather %s'):format(w))
    notify(src, ('Weather: %s'):format(w))
end)

RegisterNetEvent('testcity-core:server:wSetTime', function(h, m)
    local src = source
    if not ok(src) then return end
    h = math.floor(tonumber(h) or -1)
    m = math.floor(tonumber(m) or 0)
    if h < 0 or h > 23 or m < 0 or m > 59 then
        return notify(src, 'Hour must be 0-23 and minute 0-59', 'error')
    end
    ExecuteCommand(('time %d %d'):format(h, m))
    notify(src, ('Time set to %02d:%02d'):format(h, m))
end)

RegisterNetEvent('testcity-core:server:wToggle', function(what)
    local src = source
    if not ok(src) then return end
    if type(what) ~= 'string' or not allowedToggles[what] then return end
    ExecuteCommand(what)
    notify(src, ('Toggled %s'):format(what), 'primary')
end)

QBCore.Commands.Add('day', 'Set the time to noon', {}, false, function()
    ExecuteCommand('time 12 0')
end, 'user')
