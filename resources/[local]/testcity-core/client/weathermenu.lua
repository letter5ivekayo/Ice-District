local function openMain()
    exports['qb-menu']:openMenu({
        { header = 'Weather & Time', isMenuHeader = true },
        { header = 'Weather', txt = 'Pick a weather type', params = { event = 'testcity-core:wmenu:weather' } },
        { header = 'Time of day', txt = 'Presets or an exact hour', params = { event = 'testcity-core:wmenu:time' } },
        { header = 'Freeze time', txt = 'Toggle', params = { event = 'testcity-core:wmenu:toggle', args = { what = 'freezetime' } } },
        { header = 'Freeze weather', txt = 'Toggle', params = { event = 'testcity-core:wmenu:toggle', args = { what = 'freezeweather' } } },
        { header = 'Blackout', txt = 'Toggle power outage', params = { event = 'testcity-core:wmenu:toggle', args = { what = 'blackout' } } },
        { header = 'Close', params = { event = 'qb-menu:client:closeMenu' } },
    })
end

local weather = {
    { 'Clear', 'clear' }, { 'Extra sunny', 'extrasunny' }, { 'Clouds', 'clouds' },
    { 'Overcast', 'overcast' }, { 'Foggy', 'foggy' }, { 'Smog', 'smog' },
    { 'Rain', 'rain' }, { 'Thunder', 'thunder' }, { 'Snow', 'snow' },
    { 'Blizzard', 'blizzard' }, { 'Neutral', 'neutral' }, { 'Clearing', 'clearing' },
}

local times = {
    { 'Midnight (0:00)', 0 }, { 'Dawn (6:00)', 6 }, { 'Morning (9:00)', 9 },
    { 'Noon (12:00)', 12 }, { 'Evening (18:00)', 18 }, { 'Night (23:00)', 23 },
}

RegisterNetEvent('testcity-core:wmenu:open', openMain)

AddEventHandler('testcity-core:wmenu:weather', function()
    local items = { { header = 'Weather', isMenuHeader = true } }
    for _, w in ipairs(weather) do
        items[#items + 1] = { header = w[1], params = { event = 'testcity-core:wmenu:setWeather', args = { w = w[2] } } }
    end
    items[#items + 1] = { header = '< Back', params = { event = 'testcity-core:wmenu:back' } }
    exports['qb-menu']:openMenu(items)
end)

AddEventHandler('testcity-core:wmenu:time', function()
    local items = { { header = 'Time of day', isMenuHeader = true } }
    for _, t in ipairs(times) do
        items[#items + 1] = { header = t[1], params = { event = 'testcity-core:wmenu:setTime', args = { h = t[2], m = 0 } } }
    end
    items[#items + 1] = { header = 'Custom time', txt = 'Type an exact hour and minute', params = { event = 'testcity-core:wmenu:custom' } }
    items[#items + 1] = { header = '< Back', params = { event = 'testcity-core:wmenu:back' } }
    exports['qb-menu']:openMenu(items)
end)

AddEventHandler('testcity-core:wmenu:custom', function()
    local input = exports['qb-input']:ShowInput({
        header = 'Set time',
        submitText = 'Set',
        inputs = {
            { text = 'Hour (0-23)', name = 'hour', type = 'number', isRequired = true },
            { text = 'Minute (0-59)', name = 'minute', type = 'number', isRequired = false },
        },
    })
    if input then
        TriggerServerEvent('testcity-core:server:wSetTime', tonumber(input.hour), tonumber(input.minute) or 0)
    end
    openMain()
end)

AddEventHandler('testcity-core:wmenu:setWeather', function(data)
    TriggerServerEvent('testcity-core:server:wSetWeather', data.w)
    openMain()
end)

AddEventHandler('testcity-core:wmenu:setTime', function(data)
    TriggerServerEvent('testcity-core:server:wSetTime', data.h, data.m)
    openMain()
end)

AddEventHandler('testcity-core:wmenu:toggle', function(data)
    TriggerServerEvent('testcity-core:server:wToggle', data.what)
    openMain()
end)

AddEventHandler('testcity-core:wmenu:back', openMain)
