-- Entry point: lune run tests/run.luau

local process = require("@lune/process")

local harness = require("./harness")

require("./SignalSpec")
require("./StateMachineSpec")
require("./ComboTrackerSpec")
require("./MapVoteServiceSpec")
require("./InventorySpec")

if not harness.run() then
	process.exit(1)
end
