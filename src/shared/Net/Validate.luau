--!strict
-- Validação de argumentos vindos do cliente. Nunca confie no tipo do que chega.

local Validate = {}

function Validate.int(x: any, min: number, max: number): boolean
	return type(x) == "number" and x == x and x % 1 == 0 and x >= min and x <= max
end

function Validate.optionalInt(x: any, min: number, max: number): boolean
	return x == nil or Validate.int(x, min, max)
end

function Validate.oneOf(x: any, set: { string }): boolean
	return type(x) == "string" and table.find(set, x) ~= nil
end

-- Ids internos: letras minúsculas, números e "_", 1..maxLen caracteres.
function Validate.idString(x: any, maxLen: number): boolean
	return type(x) == "string" and #x >= 1 and #x <= maxLen and string.match(x, "^[%l%d_]+$") ~= nil
end

return Validate
