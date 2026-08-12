--!strict

local ServerScriptService = game:GetService("ServerScriptService")

local TestEZ = require(ServerScriptService.DevPackages.TestEZ)

print("TESTEZ_RUN_STARTED")
local results = TestEZ.TestBootstrap:run({ ServerScriptService.Tests }, TestEZ.Reporters.TextReporter)
print(`TESTEZ_RUN_FINISHED failures={results.failureCount}`)

if results.failureCount > 0 then
	error(`TestEZ failed with {results.failureCount} failing tests`, 0)
end
