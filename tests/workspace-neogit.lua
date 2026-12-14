-- Run: nvim --headless -u NONE -i NONE -l tests/workspace-neogit.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
for _, plugin in ipairs({ "neogit", "plenary.nvim" }) do
	vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/" .. plugin)
end
vim.g.mapleader = " "
local workspace = require("workspace")
workspace.setup()
workspace.ensure()
require("configs.neogit").setup()
local actions = require("neogit.buffers.status.actions")
local compile_buf = vim.api.nvim_win_get_buf(workspace.win("compile"))
local path = vim.fn.getcwd() .. "/WORKFLOW.md"

-- Exercise the real status action, including its asynchronous open after
-- closing the extra tab. Only the rendered status item is supplied by a fixture.
local function jump_from_status(origin, expanded)
	vim.api.nvim_set_current_win(workspace.win(origin))
	vim.cmd("$tabnew")
	local neogit_tab = vim.api.nvim_get_current_tabpage()
	local item = { absolute_path = path }
	if expanded then
		item.diff = { hunks = { { first = 40, last = 44, disk_from = 3,
			lines = { " context", "+added", " context" } } } }
	end
	local status = {
		buffer = {
			ui = { get_item_under_cursor = function() return item end },
			cursor_line = function() return 42 end,
		},
		has_submodule = function() return false end,
		close = function() vim.cmd("tabclose") end,
	}
	actions.n_goto_file(status)()
	assert(vim.wait(1000, function()
		return vim.api.nvim_get_current_tabpage() == workspace.tabs.files
			and vim.api.nvim_buf_get_name(0) == path
	end, 10), "Neogit did not open the file in tab 1")
	assert(not vim.api.nvim_tabpage_is_valid(neogit_tab), "Neogit status tab should close")
	assert(vim.api.nvim_win_get_cursor(0)[1] == (expanded and 4 or 1), "lost hunk position")
	assert(vim.api.nvim_win_get_buf(workspace.win("compile")) == compile_buf, "compile buffer replaced")
	assert(#vim.api.nvim_list_tabpages() == 2, "unexpected extra file tab")
end

for _, origin in ipairs({ "files", "compile" }) do
	jump_from_status(origin, false)
	jump_from_status(origin, true)
end

-- Repeat with actual terminal output, and preserve unsaved text in the file tab.
local buf = vim.api.nvim_create_buf(false, true)
vim.api.nvim_win_set_buf(workspace.win("compile"), buf)
vim.api.nvim_buf_call(buf, function() vim.fn.jobstart({ "sh", "-c", "printf build-output" }, { term = true }) end)
compile_buf = buf
vim.api.nvim_set_current_win(workspace.win("files"))
vim.api.nvim_buf_set_lines(0, 0, 1, false, { "unsaved review edit" })
jump_from_status("compile", true)
assert(vim.api.nvim_buf_get_lines(0, 0, 1, false)[1] == "unsaved review edit", "unsaved text lost")

-- Reapplying the live configuration must not stack wrappers.
local open = require("neogit.lib.jump").open
require("configs.neogit").setup()
assert(require("neogit.lib.jump").open == open, "adapter installed twice")
print("Neogit workspace checks passed")
vim.cmd("qa!")
