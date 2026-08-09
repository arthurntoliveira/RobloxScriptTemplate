--!strict

local ServerScriptService = game:GetService("ServerScriptService")

local TestEZ = require(ServerScriptService.DevPackages.TestEZ)

local results = TestEZ.TestBootstrap:run({ ServerScriptService.Tests }, TestEZ.Reporters.TextReporter)

if results.failureCount > 0 then
	error(`TestEZ failed with {results.failureCount} failing tests`, 0)
end
