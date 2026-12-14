local M = {}
local installed = false

function M.setup()
	require("neogit").setup({})
	if installed then return end
	installed = true

	-- Status Enter closes Neogit's tab before scheduling an edit. The tab
	-- selected by :tabclose can be compile, so choose the file workspace at
	-- the actual open step. This also covers working-tree jumps from commits.
	local jump = require("neogit.lib.jump")
	local open = jump.open
	jump.open = function(command, path, cursor, prefix)
		if command == "edit" then require("workspace").go("files") end
		return open(command, path, cursor, prefix)
	end
end

return M
