--[[
    Permanently deletes a character across every table listed in
    Config.CKTables, then drops the player's session if they're still
    online for that character.

    This does NOT run unless Config.CKEnabled is true and the caller in
    server/main.lua already checked permission (Config.CKPermission).
    This file only performs the deletion + disconnect, it does not gate
    on config/permission itself, so double-check any other place you call
    this export from.
]]

local function PurgeCharacterRows(citizenid)
    for _, entry in ipairs(Config.CKTables) do
        local ok, err = pcall(function()
            MySQL.query.await(('DELETE FROM `%s` WHERE `%s` = ?'):format(entry.table, entry.column), { citizenid })
        end)

        if not ok and Config.Debug then
            print(('[jr-bodybag] CK purge failed on table %s: %s'):format(entry.table, err))
        elseif Config.Debug then
            print(('[jr-bodybag] CK purge: cleared %s for %s'):format(entry.table, citizenid))
        end
    end
end

---@param citizenid string
---@param source number|nil -- server id of the player being CK'd, if still online
exports('CKCharacter', function(citizenid, source)
    if not citizenid then return false end

    PurgeCharacterRows(citizenid)

    if source then
        DropPlayer(source, Config.CKDropReason)
    end

    if Config.Debug then
        print(('[jr-bodybag] CK complete for citizenid %s'):format(citizenid))
    end

    return true
end)
