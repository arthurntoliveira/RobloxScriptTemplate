--!strict

-- Small runtime validators for untrusted values (remote payloads, saved data).
-- Every validator returns (true, nil) on success or (false, reason) on failure.
-- Reasons name the failing path, e.g. "Target.Position: expected a finite Vector3".
--
-- Defaults are strict on purpose: numbers must be finite, strings must be valid
-- UTF-8 with an explicit maximum length, arrays must be dense and bounded, and
-- objects reject unknown keys.

export type Validator = (value: any) -> (boolean, string?)

export type NumberOptions = {
	Min: number?,
	Max: number?,
	Integer: boolean?,
}

export type StringOptions = {
	MinLength: number?,
	Pattern: string?,
}

local Schema = {}

local function isFinite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function prefix(path: string, reason: string?): string
	return `{path}: {reason or "invalid value"}`
end

function Schema.number(options: NumberOptions?): Validator
	local min = if options then options.Min else nil
	local max = if options then options.Max else nil
	local integer = if options then options.Integer == true else false

	return function(value: any): (boolean, string?)
		if type(value) ~= "number" or not isFinite(value) then
			return false, "expected a finite number"
		end
		if integer and value % 1 ~= 0 then
			return false, "expected an integer"
		end
		if min ~= nil and value < min then
			return false, `expected a number >= {min}`
		end
		if max ~= nil and value > max then
			return false, `expected a number <= {max}`
		end
		return true, nil
	end
end

function Schema.integer(min: number?, max: number?): Validator
	return Schema.number({ Min = min, Max = max, Integer = true })
end

-- maxLength counts bytes, which bounds memory and bandwidth for any encoding.
function Schema.string(maxLength: number, options: StringOptions?): Validator
	assert(maxLength >= 0 and maxLength % 1 == 0, "maxLength must be a non-negative integer")
	local minLength = if options and options.MinLength then options.MinLength else 0
	local pattern = if options then options.Pattern else nil

	return function(value: any): (boolean, string?)
		if type(value) ~= "string" then
			return false, "expected a string"
		end
		if #value > maxLength then
			return false, `expected at most {maxLength} bytes`
		end
		if #value < minLength then
			return false, `expected at least {minLength} bytes`
		end
		if utf8.len(value) == nil then
			return false, "expected valid UTF-8"
		end
		if pattern ~= nil and string.match(value, pattern) == nil then
			return false, "has an invalid format"
		end
		return true, nil
	end
end

function Schema.boolean(): Validator
	return function(value: any): (boolean, string?)
		if type(value) ~= "boolean" then
			return false, "expected a boolean"
		end
		return true, nil
	end
end

-- Accepts exactly one of the given primitive values, e.g. Schema.literal("Sword", "Bow").
function Schema.literal(...: string | number | boolean): Validator
	local allowed = table.pack(...)
	assert(allowed.n > 0, "literal needs at least one value")
	local labels: { string } = {}
	for index = 1, allowed.n do
		table.insert(labels, tostring(allowed[index]))
	end
	local description = table.concat(labels, ", ")

	return function(value: any): (boolean, string?)
		for index = 1, allowed.n do
			if value == allowed[index] then
				return true, nil
			end
		end
		return false, `expected one of: {description}`
	end
end

function Schema.enumItem(enum: Enum): Validator
	return function(value: any): (boolean, string?)
		if typeof(value) ~= "EnumItem" or value.EnumType ~= enum then
			return false, `expected an Enum.{tostring(enum)} item`
		end
		return true, nil
	end
end

function Schema.vector3(maxMagnitude: number?): Validator
	return function(value: any): (boolean, string?)
		if typeof(value) ~= "Vector3" or not (isFinite(value.X) and isFinite(value.Y) and isFinite(value.Z)) then
			return false, "expected a finite Vector3"
		end
		if maxMagnitude ~= nil and value.Magnitude > maxMagnitude then
			return false, `expected a Vector3 with magnitude <= {maxMagnitude}`
		end
		return true, nil
	end
end

-- Instances sent by a client can be any replicated instance. Still check that the
-- player is allowed to target it (ownership, distance, ancestry) in the handler.
function Schema.instance(className: string): Validator
	return function(value: any): (boolean, string?)
		if typeof(value) ~= "Instance" or not value:IsA(className) then
			return false, `expected a {className}`
		end
		return true, nil
	end
end

function Schema.optional(validator: Validator): Validator
	return function(value: any): (boolean, string?)
		if value == nil then
			return true, nil
		end
		return validator(value)
	end
end

function Schema.array(item: Validator, maxLength: number): Validator
	assert(maxLength >= 0 and maxLength % 1 == 0, "maxLength must be a non-negative integer")

	return function(value: any): (boolean, string?)
		if type(value) ~= "table" then
			return false, "expected an array"
		end

		local count = 0
		for key in value do
			if type(key) ~= "number" or key % 1 ~= 0 or key < 1 then
				return false, "expected an array without non-index keys"
			end
			count += 1
			if count > maxLength then
				return false, `expected at most {maxLength} entries`
			end
		end
		if count ~= #value then
			return false, "expected an array without gaps"
		end

		for index = 1, count do
			local valid, reason = item(value[index])
			if not valid then
				return false, prefix(`[{index}]`, reason)
			end
		end
		return true, nil
	end
end

function Schema.map(key: Validator, item: Validator, maxEntries: number): Validator
	assert(maxEntries >= 0 and maxEntries % 1 == 0, "maxEntries must be a non-negative integer")

	return function(value: any): (boolean, string?)
		if type(value) ~= "table" then
			return false, "expected a map"
		end

		local count = 0
		for entryKey, entryValue in value do
			count += 1
			if count > maxEntries then
				return false, `expected at most {maxEntries} entries`
			end
			local validKey, keyReason = key(entryKey)
			if not validKey then
				return false, prefix(`key {tostring(entryKey)}`, keyReason)
			end
			local validValue, valueReason = item(entryValue)
			if not validValue then
				return false, prefix(tostring(entryKey), valueReason)
			end
		end
		return true, nil
	end
end

-- Strict object: every declared field is validated and unknown keys are rejected.
-- Wrap a field with Schema.optional to allow it to be missing.
function Schema.object(shape: { [string]: Validator }): Validator
	local fields: { string } = {}
	for name in shape do
		table.insert(fields, name)
	end
	table.sort(fields)

	return function(value: any): (boolean, string?)
		if type(value) ~= "table" then
			return false, "expected an object"
		end
		for key in value do
			if type(key) ~= "string" or shape[key] == nil then
				return false, `unexpected field {tostring(key)}`
			end
		end
		for _, name in fields do
			local valid, reason = shape[name](value[name])
			if not valid then
				return false, prefix(name, reason)
			end
		end
		return true, nil
	end
end

-- Runs a validator without letting a buggy validator throw into the caller.
function Schema.check(validator: Validator, value: any): (boolean, string?)
	local ok, valid, reason = pcall(validator, value)
	if not ok then
		return false, `validator error: {tostring(valid)}`
	end
	if valid ~= true then
		return false, reason or "invalid value"
	end
	return true, nil
end

return table.freeze(Schema)
