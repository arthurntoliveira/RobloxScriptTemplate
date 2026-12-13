--!strict

-- Persisted player data: type, defaults, migrations, and validation.
-- Lives in Shared so the client gets the same types for the replicated snapshot.
-- Everything in PlayerData is replicated to its owner: never store secrets here.
--
-- To add a field:
--   1. Add it to PlayerData, Template, and validateData.
--   2. Bump CURRENT_VERSION and add a migration that fills it for older profiles.

local GameConfig = require(script.Parent.Parent.Config.GameConfig)
local Schema = require(script.Parent.Parent.Validation.Schema)

export type PlayerData = {
	SchemaVersion: number,
	Coins: number,
	Inventory: { string },
	-- Developer product receipts already granted. Managed by DataService only.
	PurchaseIds: { string },
}

local CURRENT_VERSION = 1
local MAX_INVENTORY_ITEMS = 1_000
local MAX_ITEM_ID_LENGTH = 64
local MAX_PURCHASE_ID_LENGTH = 128

local Template: PlayerData = {
	SchemaVersion = CURRENT_VERSION,
	Coins = 0,
	Inventory = {},
	PurchaseIds = {},
}

local validateData = Schema.object({
	SchemaVersion = Schema.literal(CURRENT_VERSION),
	Coins = Schema.integer(0),
	Inventory = Schema.array(Schema.string(MAX_ITEM_ID_LENGTH, { MinLength = 1 }), MAX_INVENTORY_ITEMS),
	PurchaseIds = Schema.array(
		Schema.string(MAX_PURCHASE_ID_LENGTH, { MinLength = 1 }),
		GameConfig.DataStore.PurchaseHistorySize
	),
})

-- migrations[n] upgrades data from version n - 1 to version n, in place.
local migrations: { [number]: (data: any) -> () } = {
	[1] = function(data: any)
		data.Coins = if type(data.Coins) == "number" then data.Coins else 0
		data.Inventory = if type(data.Inventory) == "table" then data.Inventory else {}
		data.PurchaseIds = if type(data.PurchaseIds) == "table" then data.PurchaseIds else {}
	end,
}

local function cloneValue(value: any): any
	if type(value) ~= "table" then
		return value
	end

	local result = {}
	for key, child in value do
		result[cloneValue(key)] = cloneValue(child)
	end
	return result
end

local DataSchema = {
	CurrentVersion = CURRENT_VERSION,
	Template = Template,
}

function DataSchema.Clone(data: PlayerData): PlayerData
	return cloneValue(data) :: PlayerData
end

function DataSchema.Migrate(data: any)
	local version = data.SchemaVersion
	if version == nil then
		version = 0
	end
	assert(type(version) == "number" and version % 1 == 0, "SchemaVersion must be an integer")
	assert(version >= 0, "SchemaVersion cannot be negative")
	assert(version <= CURRENT_VERSION, "Saved data is newer than this server")

	for targetVersion = version + 1, CURRENT_VERSION do
		local migration = migrations[targetVersion]
		assert(migration ~= nil, `Missing data migration for version {targetVersion}`)
		migration(data)
		data.SchemaVersion = targetVersion
	end
end

function DataSchema.Validate(data: any): (boolean, string?)
	return Schema.check(validateData, data)
end

for version = 1, CURRENT_VERSION do
	assert(migrations[version] ~= nil, `Missing data migration for version {version}`)
end

table.freeze(Template.Inventory)
table.freeze(Template.PurchaseIds)
table.freeze(Template)
return table.freeze(DataSchema)
