-- Run: nvim --headless -u NONE -i NONE -l tests/codex-lsp-codex.lua
-- Ask the installed Codex app server to discover MCP tools. No model turn.
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.stdpath("data") .. "/lazy/codex.nvim")
local client = require("codex.app_server.client")
local command = require("codex_lsp").command({ "codex" })
vim.list_extend(command, { "app-server" })
local finished, failure
local ok, err = xpcall(function()
	assert(client.start({
		cmd = command, cwd = vim.fn.getcwd(),
		on_ready = function()
			client.request("mcpServerStatus/list", { detail = "toolsAndAuthOnly" }, function(result, request_error)
				if request_error then
					failure = vim.inspect(request_error)
				else
					local found
					for _, server in ipairs(result.data) do
						if server.name == "nvim_lsp" then found = server end
					end
					if not found or vim.tbl_count(found.tools) ~= 10 then
						failure = "Codex did not discover all LSP tools: " .. vim.inspect(found)
					end
				end
				finished = true
			end)
		end,
	}))
	assert(vim.wait(30000, function() return finished end, 20), "Timed out discovering MCP tools: " .. vim.inspect(client.status()))
	assert(not failure, failure)
end, debug.traceback)
client.stop()
if not ok then error(err) end
print("codex-lsp: installed Codex discovered all 10 MCP tools")
