--!strict
local T = {}

type Case = { name: string, fn: () -> () }
local cases: { Case } = {}

local function deepEq(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if not deepEq(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function show(v: any): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local parts = {}
	for k, x in v do
		table.insert(parts, tostring(k) .. "=" .. show(x))
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ", ") .. "}"
end

function T.test(name: string, fn: () -> ())
	table.insert(cases, { name = name, fn = fn })
end

function T.eq(actual: any, expected: any, msg: string?)
	if not deepEq(actual, expected) then
		error(
			string.format("%sexpected %s, got %s", msg and (msg .. ": ") or "", show(expected), show(actual)),
			2
		)
	end
end

function T.truthy(v: any, msg: string?)
	if not v then
		error((msg or "expected truthy") .. ", got " .. show(v), 2)
	end
end

function T.run(): number
	local failed = 0
	for _, c in cases do
		local ok, err = pcall(c.fn)
		if not ok then
			failed += 1
			print("FAIL  " .. c.name .. "\n      " .. tostring(err))
		end
	end
	print(string.format("%d passed, %d failed", #cases - failed, failed))
	cases = {}
	return failed
end

return T
