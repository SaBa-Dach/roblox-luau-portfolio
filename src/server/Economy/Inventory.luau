--!strict
--- @module Inventory
--- Pure slot rules make mutations atomic and independent from DataStore yielding.
-- Pure Luau inventory. Every mutation is atomic: a failed Remove leaves the
-- slots untouched, and Add reports how much fit so callers can handle overflow
-- explicitly. No Roblox globals, covered by tests/InventorySpec.luau.

export type ItemDefinition = {
	StackLimit: number?,
}

export type ItemDefinitions = {
	[string]: ItemDefinition,
}

export type Slot = {
	ItemId: string,
	Count: number,
}

export type InventoryModel = {
	itemDefinitions: ItemDefinitions,
	maxSlots: number,
	slots: { Slot },
	CapacityFor: (self: InventoryModel, itemId: string) -> number,
	Add: (self: InventoryModel, itemId: string, amount: number) -> (number, number),
	Count: (self: InventoryModel, itemId: string) -> number,
	Remove: (self: InventoryModel, itemId: string, amount: number) -> boolean,
	UsedSlots: (self: InventoryModel) -> number,
	ToTable: (self: InventoryModel) -> { Slot },
}

local DEFAULT_STACK_LIMIT = 1

local function isFiniteInteger(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge and value == math.floor(value)
end

local Inventory = {}
Inventory.__index = Inventory

function Inventory.new(itemDefinitions: ItemDefinitions, maxSlots: number, saved: { Slot }?): InventoryModel
	assert(isFiniteInteger(maxSlots) and maxSlots >= 1, "maxSlots must be a positive integer")
	-- Validate persisted configuration at the boundary so later arithmetic can
	-- assume integral capacities instead of silently rounding corrupted state.
	for itemId, definition in itemDefinitions do
		assert(type(itemId) == "string" and itemId ~= "", "item ids must be non-empty strings")
		local stackLimit = definition.StackLimit
		assert(
			stackLimit == nil or (isFiniteInteger(stackLimit) and stackLimit >= 1),
			`StackLimit for {itemId} must be a positive integer`
		)
	end
	local self = setmetatable({
		itemDefinitions = itemDefinitions,
		maxSlots = maxSlots,
		slots = {} :: { Slot },
	}, Inventory)

	if saved ~= nil then
		for _, slot in saved do
			assert(type(slot) == "table", "saved inventory slots must be tables")
			assert(type(slot.ItemId) == "string" and slot.ItemId ~= "", "saved inventory item ids must be non-empty strings")
			assert(self.itemDefinitions[slot.ItemId] ~= nil, `saved inventory contains unknown item {slot.ItemId}`)
			assert(isFiniteInteger(slot.Count) and slot.Count >= 0, "saved inventory counts must be non-negative integers")
			if slot.Count > 0 then
				assert(slot.Count <= self:_stackLimit(slot.ItemId), `saved stack for {slot.ItemId} exceeds its limit`)
				local copy = { ItemId = slot.ItemId, Count = slot.Count }
				table.insert(self.slots, copy)
			end
		end
		assert(#self.slots <= maxSlots, "saved inventory exceeds maxSlots")
	end

	return self :: InventoryModel
end

function Inventory:_stackLimit(itemId: string): number
	local definition = self.itemDefinitions[itemId]
	if definition == nil then
		return 0
	end
	local limit = definition.StackLimit or DEFAULT_STACK_LIMIT
	if limit < 1 then
		return 1
	end
	return math.floor(limit)
end

-- Total units of `itemId` that could still be added right now.
function Inventory:CapacityFor(itemId: string): number
	local stackLimit = self:_stackLimit(itemId)
	if stackLimit <= 0 then
		return 0
	end

	local capacity = 0
	for _, slot in self.slots do
		if slot.ItemId == itemId and slot.Count < stackLimit then
			capacity += stackLimit - slot.Count
		end
	end
	capacity += (self.maxSlots - #self.slots) * stackLimit
	return capacity
end

-- Returns (added, remainder). Unknown items and zero requests change nothing.
function Inventory:Add(itemId: string, amount: number): (number, number)
	assert(type(itemId) == "string", "itemId must be a string")
	assert(isFiniteInteger(amount) and amount >= 0, "amount must be a finite non-negative integer")

	local stackLimit = self:_stackLimit(itemId)
	if stackLimit <= 0 or amount == 0 then
		return 0, amount
	end

	local remaining = amount
	for _, slot in self.slots do
		if remaining == 0 then
			break
		end
		if slot.ItemId == itemId and slot.Count < stackLimit then
			local moved = math.min(stackLimit - slot.Count, remaining)
			slot.Count += moved
			remaining -= moved
		end
	end

	while remaining > 0 and #self.slots < self.maxSlots do
		local moved = math.min(stackLimit, remaining)
		table.insert(self.slots, { ItemId = itemId, Count = moved })
		remaining -= moved
	end

	return amount - remaining, remaining
end

function Inventory:Count(itemId: string): number
	local total = 0
	for _, slot in self.slots do
		if slot.ItemId == itemId then
			total += slot.Count
		end
	end
	return total
end

-- Removes `amount` units completely or not at all. Returns success.
function Inventory:Remove(itemId: string, amount: number): boolean
	assert(type(itemId) == "string", "itemId must be a string")
	assert(isFiniteInteger(amount) and amount >= 0, "amount must be a finite non-negative integer")
	if amount == 0 then
		return true
	end
	if self:Count(itemId) < amount then
		return false
	end

	local remaining = amount
	for index = #self.slots, 1, -1 do
		if remaining == 0 then
			break
		end
		local slot = self.slots[index]
		if slot.ItemId == itemId then
			local taken = math.min(slot.Count, remaining)
			slot.Count -= taken
			remaining -= taken
			if slot.Count == 0 then
				table.remove(self.slots, index)
			end
		end
	end

	return true
end

function Inventory:UsedSlots(): number
	return #self.slots
end

-- Deep copy safe to hand to callers or store in a profile.
function Inventory:ToTable(): { Slot }
	local copy = table.create(#self.slots)
	for index, slot in self.slots do
		copy[index] = { ItemId = slot.ItemId, Count = slot.Count }
	end
	return copy
end

function Inventory.FromTable(
	itemDefinitions: ItemDefinitions,
	maxSlots: number,
	saved: { Slot }?
): InventoryModel
	return Inventory.new(itemDefinitions, maxSlots, saved)
end

return Inventory
