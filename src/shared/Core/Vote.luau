--!strict
-- Votação de portal: votes[playerId] = índice do portal escolhido.

local Vote = {}

export type Votes = { [number]: number }

function Vote.tally(votes: Votes, optionCount: number): { winner: number?, tied: { number } }
	local counts = {}
	for _, option in votes do
		if option >= 1 and option <= optionCount then
			counts[option] = (counts[option] or 0) + 1
		end
	end
	local best = 0
	for _, n in counts do
		best = math.max(best, n)
	end
	local tied = {}
	for option = 1, optionCount do
		if (counts[option] or 0) == best then
			table.insert(tied, option)
		end
	end
	if #tied == 1 then
		return { winner = tied[1], tied = tied }
	end
	return { winner = nil, tied = tied }
end

-- Remove os eliminados; se todos os votos restantes forem no mesmo portal, ele vence.
function Vote.resolveStep(votes: Votes, eliminated: { number }): { winner: number?, votes: Votes }
	local remaining: Votes = {}
	for playerId, option in votes do
		if not table.find(eliminated, playerId) then
			remaining[playerId] = option
		end
	end
	local only: number? = nil
	local single = true
	for _, option in remaining do
		if only == nil then
			only = option
		elseif only ~= option then
			single = false
		end
	end
	return { winner = if single then only else nil, votes = remaining }
end

return Vote
