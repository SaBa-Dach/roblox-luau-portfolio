--!strict
--- @module ClientBootstrap
--- Keeps input setup in a module so its bindings have one explicit cleanup owner.
-- Client entry point. Loads the combat input controller only.
local controller = require(script.CombatController)
script.Destroying:Connect(function()
	controller:Destroy()
end)
