local stateKey = 'meshy_hover_planet:enabled'

RegisterCommand('planet', function(source)
    if source <= 0 then return end
    local player = Player(source)
    if not player then return end
    player.state:set(stateKey, player.state[stateKey] ~= true, true)
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, id in ipairs(GetPlayers()) do
        local player = Player(tonumber(id))
        if player then player.state:set(stateKey, nil, true) end
    end
end)
