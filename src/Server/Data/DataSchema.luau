--!strict

export type PlayerData = {
	SchemaVersion: number,
	Coins: number,
	Inventory: { string },
}

local CURRENT_VERSION = 1

local Template: PlayerData = {
	SchemaVersion = CURRENT_VERSION,
	Coins = 0,
	Inventory = {},
}

local ALLOWED_KEYS = table.freeze({
	SchemaVersion = true,
	Coins = true,
	Inventory = true,
})

local migrations: { [number]: (data: any) -> () } = {
	[1] = function(data: any)
		data.Coins = if type(data.Coins) == "number" then data.Coins else 0
		data.Inventory = if type(data.Inventory) == "table" then data.Inventory else {}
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
	if type(data) ~= "table" then
		return false, "data must be a table"
	end

	for key in data do
		if type(key) ~= "string" or not ALLOWED_KEYS[key] then
			return false, `unexpected data field: {tostring(key)}`
		end
	end

	if data.SchemaVersion ~= CURRENT_VERSION then
		return false, `expected SchemaVersion {CURRENT_VERSION}`
	end
	if type(data.Coins) ~= "number" or data.Coins ~= data.Coins or data.Coins < 0 or data.Coins == math.huge then
		return false, "Coins must be a finite non-negative number"
	end
	if type(data.Inventory) ~= "table" then
		return false, "Inventory must be an array"
	end

	local inventoryEntries = 0
	for index, itemId in data.Inventory do
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or type(itemId) ~= "string" then
			return false, "Inventory must contain only string item IDs in an array"
		end
		inventoryEntries += 1
	end
	if inventoryEntries ~= #data.Inventory then
		return false, "Inventory cannot contain gaps"
	end

	return true, nil
end

table.freeze(Template.Inventory)
table.freeze(Template)
return table.freeze(DataSchema)
