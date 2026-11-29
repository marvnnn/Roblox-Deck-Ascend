--!strict
return function(T)
	T.test("string require relativo", function()
		T.eq(require("../src/shared/Core/Smoke").value(), 42)
	end)
end
