--!strict

local GameConfig = require(script.Parent.Parent.Config.GameConfig)

local Logger = {}
Logger.__index = Logger

export type Logger = typeof(setmetatable({} :: { Scope: string }, Logger))

function Logger.new(scope: string): Logger
	return setmetatable({
		Scope = scope,
	}, Logger)
end

function Logger.Info(self: Logger, message: string, ...: any)
	print(`[{GameConfig.ProjectName}][{self.Scope}] {message}`, ...)
end

function Logger.Warn(self: Logger, message: string, ...: any)
	warn(`[{GameConfig.ProjectName}][{self.Scope}] {message}`, ...)
end

return table.freeze(Logger)
