-- Run: nvim --headless -u NONE -i NONE -l tests/workspace.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
for _, plugin in ipairs({ "codex.nvim", "compile.nvim", "lualine.nvim", "harpoon", "plenary.nvim" }) do
	vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/" .. plugin)
end
vim.g.mapleader, vim.g.maplocalleader = " ", " "
vim.o.shell = "/usr/bin/nu"
vim.o.shellcmdflag = "-c"
local notices = {}
vim.notify = function(message, level) notices[#notices + 1] = { message, level } end
local function eq(actual, expected, label)
	assert(vim.deep_equal(actual, expected), label .. ": " .. vim.inspect(actual) .. " != " .. vim.inspect(expected))
end
local function wait_for(predicate, label)
	assert(vim.wait(4000, predicate, 10), "Timed out: " .. label .. ": " .. vim.inspect(notices))
end
local workspace = require("workspace")
workspace.setup()
local file = vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_name(file, "/tmp/workspace-source.lua")
vim.api.nvim_buf_set_lines(file, 0, -1, false, { "first line", "second line", "third line" })
local codex_plugin = require("plugins.codex")
codex_plugin.config(nil, vim.deepcopy(codex_plugin.opts))
local codex_argv = require("codex.terminal")._build_argv()
eq({ codex_argv[1], codex_argv[2] }, {
	"codex", "--dangerously-bypass-approvals-and-sandbox",
}, "configured Codex launch has full access")
assert(table.concat(codex_argv, " "):find("mcp_servers.nvim_lsp.command", 1, true), "Codex receives the LSP bridge")
require("codex").setup({ cmd = { "sh", "-c", "cat" }, terminal = { auto_insert = false } })
workspace.start()
eq(#vim.api.nvim_list_tabpages(), 2, "two tabs")
for index, role in ipairs({ "files", "compile" }) do
	eq(vim.api.nvim_tabpage_get_number(workspace.tabs[role]), index, role .. " order")
	eq(#vim.api.nvim_tabpage_list_wins(workspace.tabs[role]), 1, role .. " has no splits")
end
eq(vim.api.nvim_get_current_tabpage(), workspace.tabs.files, "startup focuses files")
eq(vim.api.nvim_win_get_buf(workspace.win("files")), file, "startup file preserved")
eq(require("codex").status().running, false, "startup does not launch Codex")
assert(vim.fn.maparg(" 1", "n"):find("files", 1, true), "Space 1 opens files")
assert(vim.fn.maparg(" 2", "n"):find("compile", 1, true), "Space 2 opens compile")
workspace.go("compile")
require("plugins.harpoon").config()
require("harpoon").get_global_settings().save_on_change = false
require("harpoon").get_mark_config().marks = {
	{ filename = "/tmp/workspace-source.lua", row = 1, col = 0 },
}
require("harpoon.ui").nav_file(1)
eq(vim.api.nvim_get_current_tabpage(), workspace.tabs.files, "Harpoon jumps to files")
eq(vim.api.nvim_get_current_buf(), file, "Harpoon uses marked buffer")
local builds = require("configs.compile")
builds.run("print compile-ok")
eq(vim.api.nvim_get_current_tabpage(), workspace.tabs.files, "compile leaves files focused")
wait_for(function() return workspace.build_status == "success" end, "successful compile")
eq(vim.api.nvim_get_current_tabpage(), workspace.tabs.files, "success does not steal focus")
eq(notices[#notices - 1][1], "Compile sent: print compile-ok", "sent notification")
eq(notices[#notices][1], "Compile succeeded", "success notification")

builds.run("print '/tmp/workspace-source.lua:2:3'; exit 7")
wait_for(function() return workspace.build_status == "failed" end, "failed compile")
wait_for(function() return require("compile").highlight.has_warnings() end, "error parser")
eq(notices[#notices][1], "Compile failed (exit 7)", "failure exit status")
workspace.go("compile")
require("compile").first_error()
eq(vim.api.nvim_get_current_tabpage(), workspace.tabs.files, "error jump focuses files")
eq(vim.api.nvim_get_current_buf(), file, "error reuses unsaved source")
eq(vim.api.nvim_win_get_cursor(0), { 2, 2 }, "error row/column")

builds.run("sleep 200ms; print done")
local job = require("compile.term").state.channel
builds.run("exit 1")
eq(require("compile.term").state.channel, job, "duplicate compile preserves running job")
workspace.go("compile")
wait_for(function() return workspace.build_status == "success" end, "background completion")
eq(vim.api.nvim_get_current_tabpage(), workspace.tabs.compile, "completion respects later navigation")
builds.run("sleep 2sec")
builds.clear()
vim.wait(100)
eq(workspace.build_status, "idle", "cancel ignores stale exit callbacks")
builds.run("print rerun")
wait_for(function() return workspace.build_status == "success" end, "compile after cancellation")
assert(vim.fn.maparg(" cr", "n") ~= "", "clear shortcut survives repeated builds")
assert(vim.fn.maparg(" cq", "n") ~= "", "destroy shortcut survives repeated builds")

workspace.go("compile")
vim.cmd("tabclose")
workspace.go("compile")
eq(vim.api.nvim_tabpage_get_number(workspace.tabs.compile), 2, "closed output tab recreated")
eq(vim.api.nvim_get_current_buf(), require("compile.term").state.buf, "output survives closing tab")
eq(vim.api.nvim_win_get_buf(workspace.win("files")), file, "files still preserved")
eq(workspace.label("", { tabnr = 2 }), "compile · success", "tab label includes build result")
for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
	eq(#vim.api.nvim_tabpage_list_wins(tab), 1, "no leftover splits")
end
require("codex.terminal")._reset()
builds.clear()
print("workspace integration checks passed")
vim.cmd("qa!")
