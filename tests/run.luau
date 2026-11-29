--!strict
local process = require("@lune/process")
local T = require("./TestKit")

_G.__TEST = true

local SPECS = {
	function()
		return require("./smoke.spec")
	end,
}

for _, load in SPECS do
	local ok, spec = pcall(load)
	if ok then
		spec(T)
	else
		T.test("load spec", function()
			error(spec)
		end)
	end
end

process.exit(if T.run() > 0 then 1 else 0)
