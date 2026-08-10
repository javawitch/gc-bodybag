local activeBagId = nil -- bagId currently being processed by THIS client (as the bagger or burner)

---------------------------------------------------------------------------
-- HELPERS
---------------------------------------------------------------------------

local function IsServerIdDowned(serverId)
    local ps = Player(serverId).state
    if ps[Config.DownedStateKeys.dead] then return false end -- fully dead != flat-backed/downable
    return ps[Config.DownedStateKeys.laststand] == true
end

-- Finds the closest OTHER player who is currently downed (laststand) within range
local function GetClosestDownedPlayer()
    local myPed = PlayerPedId()
    local myCoords = GetEntityCoords(myPed)
    local closest, closestDist = nil, Config.InteractDistance

    for _, playerId in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(playerId)
        if ped ~= myPed and ped ~= 0 then
            local dist = #(myCoords - GetEntityCoords(ped))
            if dist <= closestDist then
                local serverId = GetPlayerServerId(playerId)
                if IsServerIdDowned(serverId) then
                    closest, closestDist = serverId, dist
                end
            end
        end
    end

    return closest
end

-- Finds the closest active bodybag prop entity within range, returns entity, netId
local function GetClosestBagProp(maxDist)
    local myCoords = GetEntityCoords(PlayerPedId())
    local objects = GetGamePool('CObject')
    local closestEntity, closestNet, closestDist = nil, nil, maxDist

    for _, obj in ipairs(objects) do
        if GetEntityModel(obj) == Config.BodybagProp then
            local dist = #(myCoords - GetEntityCoords(obj))
            if dist <= closestDist then
                closestEntity, closestNet, closestDist = obj, NetworkGetNetworkIdFromEntity(obj), dist
            end
        end
    end

    return closestEntity, closestNet
end

---------------------------------------------------------------------------
-- BAGGING (used by the item)
---------------------------------------------------------------------------

RegisterNetEvent('jr-bodybag:client:startBagging', function()
    local targetServerId = GetClosestDownedPlayer()
    if not targetServerId then
        lib.notify({ description = 'Nobody flat-backed nearby.', type = 'error' })
        return
    end

    local confirm = lib.alertDialog({
        header = 'Bodybag',
        content = 'Place this person in a bodybag?',
        centered = true,
        cancel = true,
    })
    if confirm ~= 'confirm' then return end

    TriggerServerEvent('jr-bodybag:server:requestBag', targetServerId)
end)

RegisterNetEvent('jr-bodybag:client:doBagProgress', function(bagId)
    activeBagId = bagId

    local success = lib.progressCircle({
        duration = Config.BagTime,
        label = 'Placing body in bag...',
        useWhileDead = false,
        canCancel = true,
        disable = { move = true, car = true, combat = true, mouse = false },
        anim = { dict = 'anim@heists@ornate_bank@grab_cash', clip = 'grab' },
    })

    activeBagId = nil
    TriggerServerEvent('jr-bodybag:server:finishBag', bagId, success)
end)

-- Fired at the victim so they know what's happening to them
RegisterNetEvent('jr-bodybag:client:beingBagged', function()
    lib.notify({ description = 'Someone is bagging you...', type = 'inform' })
end)

-- Remote-cancel support so an interrupt can kill an in-flight progress bar
RegisterNetEvent('jr-bodybag:client:forceCancelProgress', function()
    if activeBagId then
        exports.ox_lib:progressCancel()
    end
end)

-- Server tells the bagger's client to actually spawn+attach the prop and
-- freeze/hide the victim's own ped (run on the VICTIM's client so they own
-- their own entity)
RegisterNetEvent('jr-bodybag:client:applyBagState', function(bagId)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)

    lib.requestModel(Config.BodybagProp)
    local prop = CreateObject(Config.BodybagProp, coords.x, coords.y, coords.z - 0.9, true, true, false)
    SetEntityHeading(prop, heading)
    PlaceObjectOnGroundProperly(prop)
    FreezeEntityPosition(prop, true)
    SetModelAsNoLongerNeeded(Config.BodybagProp)

    SetEntityVisible(ped, false, false)
    FreezeEntityPosition(ped, true)
    SetEntityCollision(ped, false, false)
    SetPlayerInvincible(PlayerId(), true)

    local netId = NetworkGetNetworkIdFromEntity(prop)
    TriggerServerEvent('jr-bodybag:server:reportBagProp', bagId, netId)

    lib.notify({ description = 'You are inside the bodybag. An admin can release you with /cancelbodybag.', type = 'inform', duration = 8000 })
end)

-- Server tells the (formerly) bagged player's client to restore them
RegisterNetEvent('jr-bodybag:client:releaseFromBag', function()
    local ped = PlayerPedId()
    SetEntityVisible(ped, true, true)
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    SetPlayerInvincible(PlayerId(), false)
    lib.notify({ description = 'You have been released from the bodybag.', type = 'success' })
end)

---------------------------------------------------------------------------
-- BURNING (gasoline + lighter on a bodybag prop)
---------------------------------------------------------------------------

local function TryStartBurn()
    local propEntity, propNetId = GetClosestBagProp(Config.BurnDistance)
    if not propEntity then
        lib.notify({ description = 'No bodybag nearby.', type = 'error' })
        return
    end

    TriggerServerEvent('jr-bodybag:server:requestBurn', propNetId)
end

RegisterNetEvent('jr-bodybag:client:startBurning', function()
    TryStartBurn()
end)

RegisterNetEvent('jr-bodybag:client:doBurnProgress', function(bagId)
    activeBagId = bagId

    local success = lib.progressCircle({
        duration = Config.BurnTime,
        label = 'Burning...',
        canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = { dict = 'amb@world_human_leaning@male@wall@back@sole@base', clip = 'base' },
    })

    activeBagId = nil
    TriggerServerEvent('jr-bodybag:server:finishBurn', bagId, success)
end)

RegisterNetEvent('jr-bodybag:client:removeBagProp', function(netId)
    local timeout = GetGameTimer() + 2000
    while not NetworkDoesEntityExistWithNetworkId(netId) and GetGameTimer() < timeout do
        Wait(0)
    end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity and entity ~= 0 and DoesEntityExist(entity) then
        DeleteEntity(entity)
    end
end)

---------------------------------------------------------------------------
-- SMOKING THE OP PACK
---------------------------------------------------------------------------

RegisterNetEvent('jr-bodybag:client:smokeOpPack', function()
    lib.progressCircle({
        duration = Config.SmokeTime,
        label = 'Smoking...',
        canCancel = false,
        disable = { move = true, car = true, combat = true },
        anim = { dict = 'amb@world_human_smoking@male@male_a@enter', clip = 'enter' },
    })

    TriggerServerEvent('jr-bodybag:server:finishSmoke')

    -- lightweight local "high" fx, tweak/replace with your own screen fx resource
    StartScreenEffect('DrugsMichaelAliensFight', 0, false)
    CreateThread(function()
        Wait(Config.OpPack.highDurationMs)
        StopScreenEffect('DrugsMichaelAliensFight')
    end)
end)

---------------------------------------------------------------------------
-- SHARED CONFIRM DIALOG (used for CK prompt + ashes->op pack craft)
---------------------------------------------------------------------------

lib.callback.register('jr-bodybag:client:confirmCraft', function(payload)
    local header = (payload and payload.header) or 'Confirm'
    local content = (payload and payload.content) or 'Are you sure?'

    local confirm = lib.alertDialog({
        header = header,
        content = content,
        centered = true,
        cancel = true,
    })

    return confirm == 'confirm'
end)

---------------------------------------------------------------------------
-- INTERRUPT COMMAND
---------------------------------------------------------------------------

RegisterCommand(Config.InterruptCommand, function()
    TriggerServerEvent('jr-bodybag:server:requestInterrupt')
end, false)
