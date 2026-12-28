local key='astro_auto_ads_v1'
local ads=json.decode(GetResourceKvpString(key) or '{}')
local busy,last={},{}
local function character(src)
    local player=exports['qb-core']:GetPlayer(src)
    return player and player.PlayerData.citizenid
end
local function clean(value,limit)
    if type(value)~='string' or #value>limit then return nil end
    return value:gsub('%c',' '):match('^%s*(.-)%s*$')
end
local function respond(src,data)
    TriggerClientEvent('nullwire:autosResult',src,data)
end
local function process(src,req,cid)
    local cars=MySQL.query.await('SELECT id, vehicle, plate, citizenid FROM player_vehicles WHERE citizenid = ? OR id IN ('..table.concat(req.ids,',')..')',{cid})
    if not cars or character(src)~=cid then return end
    local mine,valid,market={}, {}, {}
    for _,car in ipairs(cars) do
        local id='car-'..tostring(car.id)
        local spec=exports['qb-core']:GetShared('Vehicles',car.vehicle)
        local name=spec and ((spec.brand or '')..' '..(spec.name or car.vehicle)) or car.vehicle
        local owned=car.citizenid==cid
        valid[id]={name=name,owner=car.citizenid,model=car.vehicle,plate=car.plate}
        if owned then mine[#mine+1]={id=id,name=name,plate=car.plate} end
    end
    local changed=false
    for id,ad in pairs(ads) do
        local car=valid[id]
        if req.checked[id] and (not car or ad.owner~=car.owner or ad.model~=car.model or ad.plate~=car.plate) then ads[id]=nil;changed=true end
    end
    local msg,err
    if req.action~='list' then
        local id=req.id
        local car=valid[id]
        local old=ads[id]
        if not car or car.owner~=cid then err='You can only list your own vehicle.'
        elseif (old and old.revision or 0)~=req.revision then err='Listing changed. Refresh and try again.'
        elseif req.action=='remove' then
            if old and old.owner==cid then ads[id]=nil;changed=true;msg='Listing removed.' else err='Listing unavailable.' end
        elseif req.action=='save' then
            local contact,notes=clean(req.contact,80),clean(req.notes,600)
            local price=req.price
            if not contact or contact=='' or not notes or type(price)~='number' or price%1~=0 or price<1 or price>999999999 then err='Enter a whole dollar price and in-city contact.'
            else
                ads[id]={owner=cid,plate=car.plate,model=car.model,contact=contact,notes=notes,price=price,revision=req.revision+1,posted=os.time()}
                changed=true;msg=old and 'Listing updated.' or 'Listing published.'
            end
        end
    end
    if changed then SetResourceKvp(key,json.encode(ads)) end
    for id,ad in pairs(ads) do
        local car=valid[id]
        if car and car.owner==ad.owner and car.plate==ad.plate and car.model==ad.model then
            market[#market+1]={id=id,name=car.name,mine=ad.owner==cid,price=ad.price,contact=ad.contact,notes=ad.notes,posted=ad.posted,revision=ad.revision}
        end
    end
    table.sort(market,function(a,b) return a.posted>b.posted end)
    respond(src,{cars=mine,market=market,message=msg,error=err})
end
RegisterNetEvent('nullwire:autos',function(data)
    local src=source
    if type(data)~='table' or not (data.action=='list' or data.action=='save' or data.action=='remove') then return end
    if busy[src] then return end
    if (last[src] or 0)>GetGameTimer() then return respond(src,{error='Please wait a moment and try again.'}) end
    local cid=character(src)
    if not cid then return respond(src,{error='Load your character first.'}) end
    local req={action=data.action,id=tostring(data.id),revision=data.revision,price=data.price,contact=data.contact,notes=data.notes,ids={-1},checked={}}
    for id in pairs(ads) do req.ids[#req.ids+1]=tonumber(id:sub(5));req.checked[id]=true end
    last[src]=GetGameTimer()+350;busy[src]=true
    local ok,reason=pcall(process,src,req,cid)
    busy[src]=nil
    if not ok then print('[Astro Autos] '..tostring(reason));respond(src,{error='Garage unavailable. Try refreshing.'}) end
end)
AddEventHandler('playerDropped',function() last[source]=nil end)


