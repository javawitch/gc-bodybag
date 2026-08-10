Config = {}

Config.Debug = false

---------------------------------------------------------------------------
-- BAGGING
---------------------------------------------------------------------------

-- How close you need to be to a downed player to bag them
Config.InteractDistance = 2.5

-- How long (ms) the bag action takes
Config.BagTime = 8000

-- randol_medical exposes downed status on the player's statebag as
-- state.laststand (downed, revivable) and state.dead (fully dead).
-- "Flat backed" = laststand. Change these if your randol_medical version
-- uses different statebag keys.
Config.DownedStateKeys = {
    laststand = 'laststand',
    dead = 'dead',
}

-- Prop that represents the bagged body once bagging completes
Config.BodybagProp = `xm_prop_x17_bodybag_01a`

---------------------------------------------------------------------------
-- INTERRUPTING
---------------------------------------------------------------------------

-- Distance another player needs to be within (to the BAGGER, not the
-- victim) to interrupt an in-progress bagging
Config.InterruptDistance = 3.0

-- Command any player can run while standing near an active bagging to
-- interrupt it
Config.InterruptCommand = 'interruptbodybag'

---------------------------------------------------------------------------
-- CK (PERMANENT KILL)
---------------------------------------------------------------------------

-- Master switch. When false, bagging never offers/permits a CK, the
-- character is only ever released via /cancelbodybag.
Config.CKEnabled = false

-- Who can pull the trigger on a CK once Config.CKEnabled is true.
-- 'anyone'   = whoever placed the bag can CK immediately after bagging
-- 'ace'      = must hold Config.CKAce
Config.CKPermission = 'ace'
Config.CKAce = 'command.ckplayer'

-- Reason shown to the dropped player when their character is CK'd
Config.CKDropReason = 'Your character has been permanently killed.'

-- Tables + citizenid column that must be purged when a character is CK'd.
-- THIS IS SERVER-SPECIFIC. Audit every resource you run that stores rows
-- against citizenid and add it here before you ever flip Config.CKEnabled
-- to true. Missing a table just leaves orphaned rows; it won't error, but
-- it also won't actually clean up your database.
Config.CKTables = {
    { table = 'players',         column = 'citizenid' },
    { table = 'player_vehicles', column = 'citizenid' },
    { table = 'player_outfits',  column = 'citizenid' },
    { table = 'player_contacts', column = 'citizenid' },
    { table = 'phone_phones',    column = 'citizenid' },
    { table = 'bank_accounts',   column = 'citizenid' },
    -- add every other resource table tied to citizenid here
}

---------------------------------------------------------------------------
-- BURNING / ASHES / OP PACK
---------------------------------------------------------------------------

Config.BurnDistance = 2.0
Config.BurnTime = 12000

-- Ashes produced from burning one bagged body
Config.AshesYield = 5

-- Ashes consumed -> op packs produced
Config.AshesPerOpPack = 3
Config.OpPackYield = 1

Config.SmokeTime = 4000
Config.OpPack = {
    stressRemoved = 30,
    hungerAdded = 5,
    highDurationMs = 5 * 60000,
}

---------------------------------------------------------------------------
-- ADMIN
---------------------------------------------------------------------------

-- Ace permission required for /cancelbodybag
Config.AdminAce = 'command.cancelbodybag'
