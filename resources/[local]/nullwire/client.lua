local opened = false
local function close()
    opened = false
    SetNuiFocus(false,false)
    SendNUIMessage({action='hide'})
    TriggerServerEvent('nullwire:logout')
end
RegisterCommand('nullwire', function()
    if opened then close() return end
    opened = true
    SetNuiFocus(true,true)
    SendNUIMessage({action='open'})
end,false)
RegisterNUICallback('close',function(_,cb) close() cb('ok') end)
RegisterNUICallback('login',function(data,cb)
    if opened then TriggerServerEvent('nullwire:login',data.password) end
    cb('ok')
end)
RegisterNUICallback('publish',function(data,cb)
    if opened then TriggerServerEvent('nullwire:publish',data.board,data.title,data.body,data.item) end
    cb('ok')
end)
RegisterNetEvent('nullwire:reply',function(action,payload)
    if opened then SendNUIMessage({action=action,payload=payload}) end
end)
AddEventHandler('onClientResourceStop',function(name)
    if name == GetCurrentResourceName() and opened then SetNuiFocus(false,false) end
end)

RegisterNUICallback('logout',function(_,cb)
    if opened then
        TriggerServerEvent('nullwire:logout')
        SendNUIMessage({action='appLogout'})
    end
    cb('ok')
end)
RegisterNUICallback('message',function(data,cb)
    if opened then TriggerServerEvent('nullwire:message',data.listing,data.thread,data.text) end
    cb('ok')
end)
RegisterNUICallback('alias',function(data,cb)
    if opened then TriggerServerEvent('nullwire:alias',data.current,data.price) end
    cb('ok')
end)
RegisterNUICallback('public',function(data,cb)
    if opened then TriggerServerEvent('nullwire:public',data.text,data.replyId) end
    cb('ok')
end)

RegisterNetEvent('nullwire:ping',function(sender,messageId,signedIn)
    PlaySoundFrontend(-1,'SELECT','HUD_FRONTEND_DEFAULT_SOUNDSET',true)
    if opened and signedIn then
        SendNUIMessage({action='ping',payload={sender=sender,id=messageId}})
    else
        BeginTextCommandThefeedPost('STRING')
        AddTextComponentSubstringPlayerName('NULLWIRE: @' .. sender .. ' replied to you in Dark Chat.')
        EndTextCommandThefeedPostTicker(false,false)
    end
end)
RegisterNUICallback('deletePublic',function(data,cb)
    if opened then TriggerServerEvent('nullwire:deletePublic',data.id) end
    cb('ok')
end)
RegisterNUICallback('deleteListing',function(data,cb)
    if opened then TriggerServerEvent('nullwire:deleteListing',data.id) end
    cb('ok')
end)
RegisterNUICallback('intelSave',function(data,cb)
    if opened then TriggerServerEvent('nullwire:intelSave',json.encode(data)) end
    cb('ok')
end)
RegisterNUICallback('intelRemove',function(data,cb)
    if opened then TriggerServerEvent('nullwire:intelRemove',data.id,data.revision) end
    cb('ok')
end)

RegisterNUICallback('auditRequest',function(_,cb)
    if opened then TriggerServerEvent('nullwire:auditRequest') end
    cb('ok')
end)

RegisterNUICallback('storeRequest',function(_,cb)
    if opened then TriggerServerEvent('nullwire:storeRequest') end
    cb('ok')
end)
RegisterNUICallback('bundleSave',function(data,cb)
    if opened then TriggerServerEvent('nullwire:bundleSave',json.encode(data)) end
    cb('ok')
end)
RegisterNUICallback('bundleRemove',function(data,cb)
    if opened then TriggerServerEvent('nullwire:bundleRemove',data.id,data.revision) end
    cb('ok')
end)
RegisterNUICallback('bundleBuy',function(data,cb)
    if opened then TriggerServerEvent('nullwire:bundleBuy',data.id,data.revision) end
    cb('ok')
end)

RegisterNUICallback('desktop',function(_,cb)
    if opened then
        TriggerServerEvent('nullwire:logout')
        SendNUIMessage({action='desktop'})
    end
    cb('ok')
end)

RegisterNUICallback('browser',function(_,cb)
    if opened then
        TriggerServerEvent('nullwire:logout')
        SendNUIMessage({action='browser'})
    end
    cb('ok')
end)

-- Restore the correct visibility state if the NUI finishes loading after /nullwire was used.
RegisterNUICallback('ready',function(_,cb)
    SendNUIMessage({action=opened and 'open' or 'hide'})
    cb('ok')
end)

RegisterNUICallback('siteRead',function(data,cb)
    if opened then TriggerServerEvent('nullwire:siteRead',data.token,data.path) end
    cb('ok')
end)
RegisterNetEvent('nullwire:siteResult',function(payload)
    if opened then SendNUIMessage({action='siteResult',payload=payload}) end
end)

RegisterNUICallback('autosOpen',function(_,cb)
    if opened then
        TriggerServerEvent('nullwire:logout')
        SendNUIMessage({action='autos'})
    end
    cb('ok')
end)
RegisterNUICallback('autos',function(data,cb)
    if opened then TriggerServerEvent('nullwire:autos',data) end
    cb('ok')
end)
RegisterNetEvent('nullwire:autosResult',function(data)
    if opened then SendNUIMessage({action='autosResult',payload=data}) end
end)
