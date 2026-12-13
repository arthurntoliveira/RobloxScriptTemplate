--!strict

local RunService = game:GetService("RunService")

local GameConfig = require(script.Parent.Parent.Config.GameConfig)

type LogLevel = GameConfig.LogLevel

local DEBUG = 1
local INFO = 2
local WARN = 3
local ERROR = 4

local function rankOf(level: LogLevel): number
	if level == "Debug" then
		return DEBUG
	elseif level == "Info" then
		return INFO
	elseif level == "Warn" then
		return WARN
	end
	return ERROR
end

local minimumRank = if RunService:IsStudio() then DEBUG else rankOf(GameConfig.Logging.MinimumLevel)
local realm = if RunService:IsServer() then "Server" else "Client"

local Logger = {}
Logger.__index = Logger

export type Logger = typeof(setmetatable({} :: { Scope: string, _prefix: string }, Logger))

function Logger.new(scope: string): Logger
	return setmetatable({
		Scope = scope,
		_prefix = `[{GameConfig.ProjectName}][{realm}][{scope}]`,
	}, Logger)
end

-- Verbose diagnostics. Dropped outside Studio unless Logging.MinimumLevel is "Debug".
function Logger.Debug(self: Logger, message: string, ...: any)
	if minimumRank <= DEBUG then
		print(`{self._prefix} {message}`, ...)
	end
end

function Logger.Info(self: Logger, message: string, ...: any)
	if minimumRank <= INFO then
		print(`{self._prefix} {message}`, ...)
	end
end

function Logger.Warn(self: Logger, message: string, ...: any)
	if minimumRank <= WARN then
		warn(`{self._prefix} {message}`, ...)
	end
end

-- Reports an error in red, with the Roblox error pipeline, without stopping the caller.
function Logger.Error(self: Logger, message: string)
	task.spawn(error, `{self._prefix} {message}`, 0)
end

return table.freeze(Logger)
