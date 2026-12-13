--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Runtime.Bootstrap)

local function recorder()
	local calls: { string } = {}
	local function module(name: string, order: number?, overrides: { [string]: any }?): any
		local result: any = {
			Name = name,
			Order = order,
			Init = function()
				table.insert(calls, `{name}.Init`)
			end,
			Start = function()
				table.insert(calls, `{name}.Start`)
			end,
			Destroy = function()
				table.insert(calls, `{name}.Destroy`)
			end,
		}
		for key, value in overrides or {} do
			result[key] = value
		end
		return result
	end
	return calls, module
end

return function()
	describe("Bootstrap", function()
		it("runs every Init before any Start, sorted by Order then Name", function()
			local calls, module = recorder()

			local app = Bootstrap.Start({ module("B", 10), module("C"), module("A", 10) })

			expect(table.concat(calls, " ")).to.equal("A.Init B.Init C.Init A.Start B.Start C.Start")
			app:Destroy()
		end)

		it("destroys in reverse order exactly once", function()
			local calls, module = recorder()
			local app = Bootstrap.Start({ module("A", 1), module("B", 2) })
			table.clear(calls)

			app:Destroy()
			app:Destroy()

			expect(table.concat(calls, " ")).to.equal("B.Destroy A.Destroy")
			expect(app:IsDestroyed()).to.equal(true)
		end)

		it("rejects duplicate module names", function()
			local _, module = recorder()
			expect(function()
				Bootstrap.Start({ module("A"), module("A") })
			end).to.throw()
		end)

		it("rejects a yielding Init and cleans up initialized modules", function()
			local calls, module = recorder()
			local yielding = module("B", 2, {
				Init = function()
					coroutine.yield()
				end,
			})

			expect(function()
				Bootstrap.Start({ module("A", 1), yielding })
			end).to.throw()
			expect(table.find(calls, "A.Destroy")).to.be.ok()
			expect(table.find(calls, "B.Destroy")).to.be.ok()
		end)

		it("aborts and destroys everything when Start fails before yielding", function()
			local calls, module = recorder()
			local failing = module("A", 1, {
				Start = function()
					error("start failed")
				end,
			})

			expect(function()
				Bootstrap.Start({ failing, module("B", 2) })
			end).to.throw()
			expect(table.find(calls, "B.Start")).to.never.be.ok()
			expect(table.find(calls, "A.Destroy")).to.be.ok()
			expect(table.find(calls, "B.Destroy")).to.be.ok()
		end)

		it("does not let a yielding Start block later modules", function()
			local calls, module = recorder()
			local slow = module("A", 1, {
				Start = function()
					coroutine.yield()
					table.insert(calls, "A.Resumed")
				end,
			})

			local app = Bootstrap.Start({ slow, module("B", 2) })

			expect(table.find(calls, "B.Start")).to.be.ok()
			expect(table.find(calls, "A.Resumed")).to.never.be.ok()
			app:Destroy()
		end)
	end)
end
