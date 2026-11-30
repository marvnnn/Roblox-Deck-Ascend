--!strict
local process = require("@lune/process")
local T = require("./TestKit")

_G.__TEST = true

-- Cada task acrescenta o seu spec aqui.
local SPECS = {
	"rng",
	"deck",
	"data",
	"combat_play",
	"combat_turn",
	"combat_fx",
	"modifiers_loot",
	"map_vote",
	"rewards_shop",
	"run_flow",
	"net",
}

for _, name in SPECS do
	local ok, spec = pcall(require, "./" .. name .. ".spec")
	if ok then
		spec(T)
	else
		T.test("carregar " .. name, function()
			error(spec)
		end)
	end
end

process.exit(if T.run() > 0 then 1 else 0)
