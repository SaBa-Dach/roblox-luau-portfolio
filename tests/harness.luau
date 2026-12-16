-- Minimal dependency-free test harness for Lune.
--
-- Usage in a spec file:
--   local harness = require("./harness")
--   local test = harness.test
--   local expect = harness.expect
--   test("name", function() expect(1):toBe(1) end)

local Harness = {}

type TestCase = {
	name: string,
	callback: () -> (),
}

local tests: { TestCase } = {}

function Harness.test(name: string, callback: () -> ())
	assert(type(name) == "string" and #name > 0, "test name must be a non-empty string")
	assert(type(callback) == "function", "test callback must be a function")
	table.insert(tests, { name = name, callback = callback })
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function format(value: any): string
	local kind = type(value)
	if kind == "string" then
		return string.format("%q", value)
	elseif kind ~= "table" then
		return tostring(value)
	end
	local parts = {}
	for key, item in value do
		table.insert(parts, string.format("%s = %s", tostring(key), format(item)))
	end
	table.sort(parts)
	return "{ " .. table.concat(parts, ", ") .. " }"
end

local Expectation = {}
Expectation.__index = Expectation

local function describe(actual: any, expected: any): string
	return string.format("expected %s, got %s", format(expected), format(actual))
end

function Expectation:toBe(expected: any)
	if self.actual ~= expected then
		error(describe(self.actual, expected), 2)
	end
end

function Expectation:toEqual(expected: any)
	if not deepEqual(self.actual, expected) then
		error(describe(self.actual, expected), 2)
	end
end

function Expectation:toBeCloseTo(expected: number, digits: number?)
	local tolerance = 10 ^ -(digits or 6)
	if type(self.actual) ~= "number" or math.abs(self.actual - expected) > tolerance then
		error(describe(self.actual, expected), 2)
	end
end

function Expectation:toThrow()
	if type(self.actual) ~= "function" then
		error("toThrow expects a function", 2)
	end
	local ok = pcall(self.actual)
	if ok then
		error("expected the function to throw, but it returned normally", 2)
	end
end

function Harness.expect(actual: any)
	return setmetatable({ actual = actual }, Expectation)
end

-- Runs every registered test. Prints one line per test and returns true only
-- when all tests pass.
function Harness.run(): boolean
	local passed = 0
	local failures: { { name: string, message: string } } = {}

	for _, case in tests do
		local ok, err = pcall(case.callback)
		if ok then
			passed += 1
			print(string.format("  ok    %s", case.name))
		else
			table.insert(failures, { name = case.name, message = tostring(err) })
			print(string.format("  FAIL  %s", case.name))
		end
	end

	print(string.format("\n%d passed, %d failed, %d total", passed, #failures, passed + #failures))

	for _, failure in failures do
		print(string.format("\nFAIL %s\n  %s", failure.name, failure.message))
	end

	return #failures == 0
end

return Harness
