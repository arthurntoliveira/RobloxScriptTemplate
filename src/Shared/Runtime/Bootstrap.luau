--!strict

-- Deterministic lifecycle runner shared by the server and client entrypoints.
--
-- Contract for lifecycle modules:
--   Init    runs for every module, in order, before any Start. It must not yield.
--   Start   runs in order, each in its own thread. Errors raised before the first
--           yield abort the boot; a Start that yields keeps running in the background
--           without blocking the modules after it, and later errors are logged.
--   Destroy runs in reverse order, may yield, and must be idempotent.

local Logger = require(script.Parent.Logger)

export type LifecycleModule = {
	Name: string,
	Order: number?,
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
	Destroy: ((self: any) -> ())?,
}

export type App = {
	Destroy: (self: App) -> (),
	IsDestroyed: (self: App) -> boolean,
}

local DEFAULT_ORDER = 100

local log = Logger.new("Bootstrap")
local App = {}
App.__index = App

-- Runs a lifecycle method that must finish without yielding.
local function callSynchronously(module: any, methodName: string): (boolean, string?)
	local method = module[methodName]
	if method == nil then
		return true, nil
	end

	local thread = coroutine.create(function()
		local ok, result = xpcall(method, debug.traceback, module)
		if not ok then
			error(result, 0)
		end
	end)
	local ok, result = coroutine.resume(thread)

	if not ok then
		return false, tostring(result)
	end
	if coroutine.status(thread) ~= "dead" then
		coroutine.close(thread)
		return false, `{module.Name}.{methodName} yielded; move asynchronous work to Start`
	end
	return true, nil
end

-- Runs a lifecycle method that may yield, such as Destroy during shutdown.
local function callProtected(module: any, methodName: string): (boolean, string?)
	local method = module[methodName]
	if method == nil then
		return true, nil
	end

	local ok, result = xpcall(method, debug.traceback, module)
	if not ok then
		return false, tostring(result)
	end
	return true, nil
end

-- Runs Start in its own thread. Returns the synchronous failure, if any.
local function callStart(module: any): (boolean, string?)
	local method = module.Start
	if method == nil then
		return true, nil
	end

	local finishedSynchronously = false
	local failure: string? = nil

	task.spawn(function()
		local ok, result = xpcall(method, debug.traceback, module)
		if not ok then
			if finishedSynchronously then
				log:Error(`Start failed for {module.Name} after yielding:\n{result}`)
			else
				failure = tostring(result)
			end
		end
	end)
	finishedSynchronously = true

	return failure == nil, failure
end

local function destroyModules(modules: { any })
	for index = #modules, 1, -1 do
		local module = modules[index]
		local ok, message = callProtected(module, "Destroy")
		if not ok then
			log:Warn(`Destroy failed for {module.Name}: {message}`)
		end
	end
end

function App.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true
	destroyModules(self._modules)
end

function App.IsDestroyed(self: any): boolean
	return self._destroyed
end

local Bootstrap = {}

function Bootstrap.Start(modules: { any }): App
	local ordered = table.clone(modules)
	local names: { [string]: boolean } = {}

	for _, module in ordered do
		assert(type(module) == "table", "Every lifecycle module must be a table")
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
		local leftOrder = left.Order or DEFAULT_ORDER
		local rightOrder = right.Order or DEFAULT_ORDER
		if leftOrder == rightOrder then
			return left.Name < right.Name
		end
		return leftOrder < rightOrder
	end)

	local initialized: { any } = {}
	for _, module in ordered do
		local ok, message = callSynchronously(module, "Init")
		if not ok then
			-- The failing module may have acquired resources before failing.
			callProtected(module, "Destroy")
			destroyModules(initialized)
			error(`Init failed for {module.Name}:\n{message}`, 0)
		end
		table.insert(initialized, module)
	end

	local app = setmetatable({
		_modules = initialized,
		_destroyed = false,
	}, App) :: any

	for _, module in ordered do
		local ok, message = callStart(module)
		if not ok then
			app:Destroy()
			error(`Start failed for {module.Name}:\n{message}`, 0)
		end
	end

	log:Debug(`Started {#ordered} lifecycle modules`)
	return app
end

return table.freeze(Bootstrap)
