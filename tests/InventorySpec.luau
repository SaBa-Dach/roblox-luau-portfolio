local harness = require("./harness")
local Inventory = require("../src/server/Economy/Inventory")

local test = harness.test
local expect = harness.expect

local DEFINITIONS = {
	wood = { StackLimit = 50 },
	potion = { StackLimit = 5 },
	sword = {},
}

local function newInventory(maxSlots, saved)
	return Inventory.new(DEFINITIONS, maxSlots, saved)
end

-- Add returns (added, remainder). Wrapping the call in a table keeps both
-- values so they can be compared with toEqual.
local function add(inventory, itemId, amount)
	return { inventory:Add(itemId, amount) }
end

test("Inventory stacks into existing partial slots before opening new ones", function()
	local inventory = newInventory(3)

	expect(add(inventory, "wood", 30)):toEqual({ 30, 0 })
	expect(add(inventory, "wood", 40)):toEqual({ 40, 0 })
	expect(inventory:Count("wood")):toBe(70)
	expect(inventory:UsedSlots()):toBe(2)
	expect(inventory:ToTable()):toEqual({
		{ ItemId = "wood", Count = 50 },
		{ ItemId = "wood", Count = 20 },
	})
end)

test("Inventory reports overflow when every slot is full", function()
	local inventory = newInventory(2)

	expect(add(inventory, "wood", 120)):toEqual({ 100, 20 })
	expect(inventory:Count("wood")):toBe(100)
	expect(inventory:CapacityFor("wood")):toBe(0)

	expect(inventory:Remove("wood", 10)):toBe(true)
	expect(inventory:CapacityFor("wood")):toBe(10)
	expect(add(inventory, "wood", 15)):toEqual({ 10, 5 })
	expect(inventory:Count("wood")):toBe(100)
end)

test("Inventory ignores unknown items and zero quantity requests", function()
	local inventory = newInventory(3)

	expect(add(inventory, "gold", 10)):toEqual({ 0, 10 })
	expect(inventory:Count("gold")):toBe(0)
	expect(inventory:CapacityFor("gold")):toBe(0)
	expect(inventory:UsedSlots()):toBe(0)

	expect(add(inventory, "wood", 0)):toEqual({ 0, 0 })
	expect(inventory:Remove("wood", 0)):toBe(true)
	expect(inventory:UsedSlots()):toBe(0)
end)

test("Inventory items without a StackLimit do not stack", function()
	local inventory = newInventory(3)

	expect(add(inventory, "sword", 2)):toEqual({ 2, 0 })
	expect(inventory:UsedSlots()):toBe(2)
	expect(add(inventory, "sword", 1)):toEqual({ 1, 0 })
	expect(add(inventory, "sword", 1)):toEqual({ 0, 1 })
	expect(inventory:UsedSlots()):toBe(3)

	expect(inventory:Remove("sword", 1)):toBe(true)
	expect(inventory:UsedSlots()):toBe(2)
	expect(inventory:Count("sword")):toBe(2)
end)

test("Inventory Remove is all or nothing and frees empty slots", function()
	local inventory = newInventory(2)
	add(inventory, "wood", 60)

	expect(inventory:Remove("wood", 61)):toBe(false)
	expect(inventory:Count("wood")):toBe(60)
	expect(inventory:UsedSlots()):toBe(2)

	-- 60 fills slot one (50) and leaves 10 in slot two. Removing 10 empties
	-- the last slot, which is then released.
	expect(inventory:Remove("wood", 10)):toBe(true)
	expect(inventory:ToTable()):toEqual({
		{ ItemId = "wood", Count = 50 },
	})
	expect(inventory:UsedSlots()):toBe(1)

	expect(inventory:Remove("wood", 51)):toBe(false)
	expect(inventory:Count("wood")):toBe(50)
	expect(inventory:Remove("wood", 50)):toBe(true)
	expect(inventory:Count("wood")):toBe(0)
	expect(inventory:UsedSlots()):toBe(0)
end)

test("Inventory respects mixed items and per item capacity", function()
	local inventory = newInventory(2)
	add(inventory, "potion", 3)

	-- Potion: 2 free in the existing stack plus 5 in the one free slot.
	expect(inventory:CapacityFor("potion")):toBe(2 + 5)
	expect(inventory:CapacityFor("wood")):toBe(50)
	expect(add(inventory, "potion", 2)):toEqual({ 2, 0 })
	expect(inventory:UsedSlots()):toBe(1)
	expect(add(inventory, "wood", 60)):toEqual({ 50, 10 })
	expect(inventory:Count("potion")):toBe(5)
	expect(inventory:Count("wood")):toBe(50)
end)

test("Inventory ToTable returns a deep copy", function()
	local inventory = newInventory(3)
	add(inventory, "wood", 12)

	local snapshot = inventory:ToTable()
	snapshot[1].Count = 999
	snapshot[1].ItemId = "potion"

	expect(inventory:Count("wood")):toBe(12)
	expect(inventory:Count("potion")):toBe(0)
end)

test("Inventory loads saved slots, skips empty ones and keeps stacking on top", function()
	local inventory = newInventory(3, {
		{ ItemId = "wood", Count = 12 },
		{ ItemId = "wood", Count = 0 },
		{ ItemId = "wood", Count = 3 },
	})
	expect(inventory:UsedSlots()):toBe(2)
	expect(inventory:Count("wood")):toBe(15)

	expect(add(inventory, "wood", 40)):toEqual({ 40, 0 })
	expect(inventory:ToTable()):toEqual({
		{ ItemId = "wood", Count = 50 },
		{ ItemId = "wood", Count = 5 },
	})
end)

test("Inventory FromTable constructs the same inventory", function()
	local inventory = Inventory.FromTable(DEFINITIONS, 2, { { ItemId = "potion", Count = 4 } })
	expect(inventory:UsedSlots()):toBe(1)
	expect(add(inventory, "potion", 3)):toEqual({ 3, 0 })
	expect(inventory:ToTable()):toEqual({
		{ ItemId = "potion", Count = 5 },
		{ ItemId = "potion", Count = 2 },
	})
end)

test("Inventory rejects invalid limits, amounts and oversized saved data", function()
	expect(function()
		Inventory.new(DEFINITIONS, 0)
	end):toThrow()
	expect(function()
		newInventory(3, {
			{ ItemId = "wood", Count = 1 },
			{ ItemId = "wood", Count = 1 },
			{ ItemId = "wood", Count = 1 },
			{ ItemId = "wood", Count = 1 },
		})
	end):toThrow()

	local inventory = newInventory(2)
	expect(function()
		inventory:Add("wood", -1)
	end):toThrow()
	expect(function()
		inventory:Add("wood", 1.5)
	end):toThrow()
	expect(function()
		inventory:Remove("wood", 0.5)
	end):toThrow()
	expect(function()
		inventory:Add(123, 1)
	end):toThrow()
	expect(function()
		inventory:Add("wood", math.huge)
	end):toThrow()
	expect(function()
		inventory:Remove("wood", math.huge)
	end):toThrow()
end)

test("Inventory rejects fractional slot counts and invalid stack definitions", function()
	expect(function()
		Inventory.new(DEFINITIONS, 1.5)
	end):toThrow()
	expect(function()
		Inventory.new({ wood = { StackLimit = 0 } }, 2)
	end):toThrow()
	expect(function()
		Inventory.new({ wood = { StackLimit = 1.5 } }, 2)
	end):toThrow()
end)

test("Inventory rejects saved slots that violate the item schema", function()
	for _, invalidSlot in {
		{ ItemId = "unknown", Count = 1 },
		{ ItemId = "wood", Count = 51 },
		{ ItemId = "wood", Count = 1.5 },
		{ ItemId = "wood", Count = -1 },
		{ ItemId = "wood", Count = math.huge },
	} do
		expect(function()
			newInventory(2, { invalidSlot })
		end):toThrow()
	end
end)
