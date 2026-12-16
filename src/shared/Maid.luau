--!strict
--- @module Maid
--- Groups disposable work by owner so shutdown and hot reload release resources.
-- Small owner-scoped cleanup utility. Keeping connections beside the system
-- that created them makes hot reloads and explicit shutdowns predictable.

export type CleanupTask = RBXScriptConnection | thread | Instance | (() -> ())

export type Maid = {
	_tasks: { CleanupTask },
	_destroyed: boolean?,
	GiveTask: (self: Maid, taskToClean: CleanupTask) -> CleanupTask,
	DoCleaning: (self: Maid) -> (),
	Destroy: (self: Maid) -> (),
}

local Maid = {}
Maid.__index = Maid

function Maid.new(): Maid
	return setmetatable({ _tasks = {} :: { CleanupTask }, _destroyed = false }, Maid)
end

function Maid:GiveTask(taskToClean: CleanupTask): CleanupTask
	assert(not self._destroyed, "cannot add a task to a destroyed Maid")
	table.insert(self._tasks, taskToClean)
	return taskToClean
end

local function clean(taskToClean: CleanupTask)
	if typeof(taskToClean) == "RBXScriptConnection" then
		taskToClean:Disconnect()
	elseif typeof(taskToClean) == "Instance" then
		taskToClean:Destroy()
	elseif type(taskToClean) == "thread" then
		if coroutine.status(taskToClean) ~= "dead" then
			task.cancel(taskToClean)
		end
	else
		taskToClean()
	end
end

function Maid:DoCleaning()
	local tasks = table.clone(self._tasks)
	table.clear(self._tasks)
	for index = #tasks, 1, -1 do
		local ok, err = pcall(clean, tasks[index])
		if not ok then
			warn("[Maid] cleanup failed:", err)
		end
	end
end

function Maid:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	self:DoCleaning()
end

return Maid
