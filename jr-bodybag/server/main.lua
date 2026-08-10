local QBX = exports.qbx_core

-- ActiveBags[bagId] = {
--   stage = 'bagging' | 'bagged' | 'burning',
--   bagger = source,          -- who is/was performing the current action
--   target = source | nil,    -- the player who got bagged (nil once CK'd/offline)
--   citizenid = string,
--   propNetId = number | nil,
--   cancelled = boolean,
-- }
local ActiveBags = {}

-- Reverse lookup: source -> bagId, for anyone currently mid-action (bagging or burning)
local BusySource = {}

local nextBagId = 0
local function GenerateBagId()
    nextBagId += 1
    return ('bag_%s_%s'):format(os.time(), nextBagId)
end

local function GetCitizenId(source)
    local player = QBX:GetPlayer(source)
    return player and player.PlayerData.citizenid or nil
end

local function Notify(source, description, type)
    TriggerClientEvent('ox_lib:notify', source, { description = description, type = type or 'inform' })
end

local function CleanupBusy(bagId)
    local bag = ActiveBags[bagId]
    if not bag then return end
    if bag.bagger then BusySource[bag.bagger] = nil end
end

---------------------------------------------------------------------------
-- ITEM REGISTRATION
---------------------------------------------------------------------------

exports.ox_inventory:CreateUseableItem('bodybag', function(event, item, inventory, slot, data)
    local src = inventory.id
    if type(src) ~= 'number' then return end
    TriggerClientEvent('jr-bodybag:client:startBagging', src)
end)

-- gasoline + lighter are treated as a combo: using either one while near a
-- bagged prop attempts to start burning it. Adjust to your existing
-- gasoline/lighter item behaviour if they already do something else.
local function RegisterBurnTrigger(itemName)
    exports.ox_inventory:CreateUseableItem(itemName, function(event, item, inventory, slot, data)
        local src = inventory.id
        if type(src) ~= 'number' then return end

        if exports.ox_inventory:Search(src, 'count', 'gasoline') < 1 or exports.ox_inventory:Search(src, 'count', 'lighter') < 1 then
            Notify(src, 'You need both gasoline and a lighter.', 'error')
            return
        end

        TriggerClientEvent('jr-bodybag:client:startBurning', src)
    end)
end
RegisterBurnTrigger('gasoline')
RegisterBurnTrigger('lighter')

exports.ox_inventory:CreateUseableItem('ashes', function(event, item, inventory, slot, data)
    local src = inventory.id
    if type(src) ~= 'number' then return end

    local ashCount = exports.ox_inventory:Search(src, 'count', 'ashes')
    if ashCount < Config.AshesPerOpPack then
        Notify(src, ('You need %s ashes.'):format(Config.AshesPerOpPack), 'error')
        return
    end

    local confirm = lib.callback.await('jr-bodybag:client:confirmCraft', src)
    if not confirm then return end

    if exports.ox_inventory:RemoveItem(src, 'ashes', Config.AshesPerOpPack) then
        exports.ox_inventory:AddItem(src, 'op_pack', Config.OpPackYield)
        Notify(src, 'You process the ashes into an op pack.', 'success')
    end
end)

exports.ox_inventory:CreateUseableItem('op_pack', function(event, item, inventory, slot, data)
    local src = inventory.id
    if type(src) ~= 'number' then return end
    if not exports.ox_inventory:RemoveItem(src, 'op_pack', 1) then return end
    TriggerClientEvent('jr-bodybag:client:smokeOpPack', src)
end)

RegisterNetEvent('jr-bodybag:server:finishSmoke', function()
    local src = source
    -- hook into your hunger/stress/status export here, e.g.:
    -- exports.qbx_core:GetPlayer(src).Functions.SetMetaData('stress', math.max(0, stress - Config.OpPack.stressRemoved))
    if Config.Debug then
        print(('[jr-bodybag] %s smoked an op pack'):format(src))
    end
end)

---------------------------------------------------------------------------
-- BAGGING
---------------------------------------------------------------------------

RegisterNetEvent('jr-bodybag:server:requestBag', function(targetId)
    local src = source

    if BusySource[src] then
        Notify(src, 'You are already busy.', 'error')
        return
    end
    if BusySource[targetId] then
        Notify(src, 'Someone already has them.', 'error')
        return
    end

    local srcPed, targetPed = GetPlayerPed(src), GetPlayerPed(targetId)
    if srcPed == 0 or targetPed == 0 then return end

    local dist = #(GetEntityCoords(srcPed) - GetEntityCoords(targetPed))
    if dist > Config.InteractDistance + 1.0 then
        Notify(src, 'Get closer.', 'error')
        return
    end

    if exports.ox_inventory:Search(src, 'count', 'bodybag') < 1 then
        Notify(src, "You don't have a bodybag.", 'error')
        return
    end

    local citizenid = GetCitizenId(targetId)
    if not citizenid then return end

    local bagId = GenerateBagId()
    ActiveBags[bagId] = {
        stage = 'bagging',
        bagger = src,
        target = targetId,
        citizenid = citizenid,
        cancelled = false,
    }
    BusySource[src] = bagId

    TriggerClientEvent('jr-bodybag:client:doBagProgress', src, bagId)
    TriggerClientEvent('jr-bodybag:client:beingBagged', targetId)
end)

RegisterNetEvent('jr-bodybag:server:finishBag', function(bagId, success)
    local src = source
    local bag = ActiveBags[bagId]
    if not bag or bag.bagger ~= src or bag.stage ~= 'bagging' then return end

    if not success or bag.cancelled then
        Notify(src, 'Bagging was interrupted.', 'error')
        ActiveBags[bagId] = nil
        CleanupBusy(bagId)
        return
    end

    if not exports.ox_inventory:RemoveItem(src, 'bodybag', 1) then
        ActiveBags[bagId] = nil
        CleanupBusy(bagId)
        return
    end

    bag.stage = 'bagged'
    TriggerClientEvent('jr-bodybag:client:applyBagState', bag.target, bagId)

    -- offer CK immediately once bagged, per config
    if Config.CKEnabled then
        local canCK = Config.CKPermission == 'anyone' or IsPlayerAceAllowed(src, Config.CKAce)
        if canCK then
            local doCK = lib.callback.await('jr-bodybag:client:confirmCraft', src, {
                header = 'Permanently kill?',
                content = 'This will permanently delete this character. This cannot be undone.',
            })
            if doCK then
                exports['jr-bodybag']:CKCharacter(bag.citizenid, bag.target)
                bag.target = nil -- no longer tied to a live player
            end
        end
    end

    CleanupBusy(bagId)
    -- bag stays in ActiveBags until it is burned or an admin releases it
end)

RegisterNetEvent('jr-bodybag:server:reportBagProp', function(bagId, netId)
    local bag = ActiveBags[bagId]
    if not bag then return end
    bag.propNetId = netId
end)

---------------------------------------------------------------------------
-- INTERRUPTING
---------------------------------------------------------------------------

RegisterNetEvent('jr-bodybag:server:requestInterrupt', function()
    local src = source
    local srcPed = GetPlayerPed(src)
    if srcPed == 0 then return end
    local srcCoords = GetEntityCoords(srcPed)

    for bagId, bag in pairs(ActiveBags) do
        if (bag.stage == 'bagging' or bag.stage == 'burning') and bag.bagger and bag.bagger ~= src then
            local baggerPed = GetPlayerPed(bag.bagger)
            if baggerPed ~= 0 then
                local dist = #(srcCoords - GetEntityCoords(baggerPed))
                if dist <= Config.InterruptDistance then
                    bag.cancelled = true
                    TriggerClientEvent('jr-bodybag:client:forceCancelProgress', bag.bagger)
                    Notify(bag.bagger, 'You were interrupted!', 'error')
                    Notify(src, 'You interrupted them.', 'success')
                    return
                end
            end
        end
    end

    Notify(src, 'Nothing nearby to interrupt.', 'error')
end)

---------------------------------------------------------------------------
-- BURNING
---------------------------------------------------------------------------

RegisterNetEvent('jr-bodybag:server:requestBurn', function(propNetId)
    local src = source
    if BusySource[src] then
        Notify(src, 'You are already busy.', 'error')
        return
    end

    local foundBagId
    for bagId, bag in pairs(ActiveBags) do
        if bag.propNetId == propNetId and bag.stage == 'bagged' then
            foundBagId = bagId
            break
        end
    end

    if not foundBagId then
        Notify(src, 'Nothing here to burn.', 'error')
        return
    end

    local bag = ActiveBags[foundBagId]
    if bag.target then
        Notify(src, 'This person is still alive in there. They need to be released or CKd first.', 'error')
        return
    end

    if exports.ox_inventory:Search(src, 'count', 'gasoline') < 1 or exports.ox_inventory:Search(src, 'count', 'lighter') < 1 then
        Notify(src, 'You need both gasoline and a lighter.', 'error')
        return
    end

    bag.stage = 'burning'
    bag.bagger = src
    bag.cancelled = false
    BusySource[src] = foundBagId

    TriggerClientEvent('jr-bodybag:client:doBurnProgress', src, foundBagId)
end)

RegisterNetEvent('jr-bodybag:server:finishBurn', function(bagId, success)
    local src = source
    local bag = ActiveBags[bagId]
    if not bag or bag.bagger ~= src or bag.stage ~= 'burning' then return end

    if not success or bag.cancelled then
        Notify(src, 'Burning was interrupted.', 'error')
        bag.stage = 'bagged' -- prop survives, can be tried again
        CleanupBusy(bagId)
        return
    end

    if not exports.ox_inventory:RemoveItem(src, 'gasoline', 1) or not exports.ox_inventory:RemoveItem(src, 'lighter', 1) then
        bag.stage = 'bagged'
        CleanupBusy(bagId)
        return
    end

    if bag.propNetId then
        TriggerClientEvent('jr-bodybag:client:removeBagProp', -1, bag.propNetId)
    end

    exports.ox_inventory:AddItem(src, 'ashes', Config.AshesYield)
    Notify(src, ('You burn the body down to ashes. (+%s ashes)'):format(Config.AshesYield), 'success')

    ActiveBags[bagId] = nil
    CleanupBusy(bagId)
end)

---------------------------------------------------------------------------
-- ADMIN CANCEL
---------------------------------------------------------------------------

RegisterCommand('cancelbodybag', function(source, args)
    local src = source
    if src ~= 0 and not IsPlayerAceAllowed(src, Config.AdminAce) then
        Notify(src, 'No permission.', 'error')
        return
    end

    local targetId = tonumber(args[1])
    if not targetId then
        Notify(src, 'Usage: /cancelbodybag [serverId]', 'error')
        return
    end

    local foundBagId
    for bagId, bag in pairs(ActiveBags) do
        if bag.target == targetId or bag.bagger == targetId then
            foundBagId = bagId
            break
        end
    end

    if not foundBagId then
        Notify(src, 'No active bodybag process found for that player.', 'error')
        return
    end

    local bag = ActiveBags[foundBagId]

    -- interrupt any in-progress action
    if bag.bagger then
        bag.cancelled = true
        TriggerClientEvent('jr-bodybag:client:forceCancelProgress', bag.bagger)
        BusySource[bag.bagger] = nil
    end

    -- release the victim if they're still alive/tied to this bag
    if bag.target then
        TriggerClientEvent('jr-bodybag:client:releaseFromBag', bag.target)
    end

    -- remove the physical prop if one exists
    if bag.propNetId then
        TriggerClientEvent('jr-bodybag:client:removeBagProp', -1, bag.propNetId)
    end

    ActiveBags[foundBagId] = nil
    Notify(src, 'Bodybag process cancelled and player released.', 'success')
end, true) -- restricted true: also requires an ace via add_ace in server.cfg
