--!strict

local Logger = require(script.Parent.Logger)

export type App = {
	Destroy: (self: App) -> (),
}

local log = Logger.new("Bootstrap")
local App = {}
App.__index = App

local function callLifecycle(module: any, methodName: "Init" | "Start" | "Destroy"): (boolean, string?)
	local method = module[methodName]
	if method == nil then
		return true, nil
	end

	local ok, result = xpcall(function()
		method(module)
	end, debug.traceback)

	if not ok then
		return false, tostring(result)
	end

	return true, nil
end

function App.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true

	for index = #self._modules, 1, -1 do
		local module = self._modules[index]
		local ok, message = callLifecycle(module, "Destroy")
		if not ok then
			log:Warn(`Destroy failed for {module.Name}: {message}`)
		end
	end
end

local Bootstrap = {}

function Bootstrap.Start(modules: { any }): App
	local ordered = table.clone(modules)
	local names: { [string]: boolean } = {}

	for _, module in ordered do
		assert(type(module.Name) == "string" and module.Name ~= "", "Every lifecycle module needs a non-empty Name")
		assert(module.Order == nil or type(module.Order) == "number", `{module.Name}.Order must be a number`)
		for _, methodName in { "Init", "Start", "Destroy" } do
			assert(
				module[methodName] == nil or type(module[methodName]) == "function",
				`{module.Name}.{methodName} must be a function`
			)
		end
		assert(not names[module.Name], `Duplicate lifecycle module: {module.Name}`)
		names[module.Name] = true
	end

	table.sort(ordered, function(left, right)
		local leftOrder = left.Order or 100
		local rightOrder = right.Order or 100
		if leftOrder == rightOrder then
			return left.Name < right.Name
		end
		return leftOrder < rightOrder
	end)

	local initialized: { any } = {}
	for _, module in ordered do
		local ok, message = callLifecycle(module, "Init")
		if not ok then
			callLifecycle(module, "Destroy")
			for index = #initialized, 1, -1 do
				callLifecycle(initialized[index], "Destroy")
			end
			error(`Init failed for {module.Name}:\n{message}`, 0)
		end
		table.insert(initialized, module)
	end

	local app = setmetatable({
		_modules = initialized,
		_destroyed = false,
	}, App) :: any

	for _, module in ordered do
		local ok, message = callLifecycle(module, "Start")
		if not ok then
			app:Destroy()
			error(`Start failed for {module.Name}:\n{message}`, 0)
		end
	end

	log:Info(`Started {#ordered} lifecycle modules`)
	return app
end

return table.freeze(Bootstrap)
