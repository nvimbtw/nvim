-- Run: nvim --headless -u NONE -i NONE -l tests/codex-lsp.lua
-- Uses the installed lua-language-server; no Codex model/API requests.
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("filetype on")
local bridge = require("codex_lsp")
local temporary = vim.fn.tempname()
vim.fn.mkdir(temporary, "p")
local path = temporary .. "/sample.lua"
vim.fn.writefile({ "local M = {}", "function M.greet(name)", "  return 'hello ' .. name", "end", "M.greet('world')", "return M" }, path)
vim.cmd.edit(vim.fn.fnameescape(path))
local buf = vim.api.nvim_get_current_buf()
local server = vim.fn.exepath("lua-language-server")
if server == "" then server = vim.fn.stdpath("data") .. "/mason/bin/lua-language-server" end
assert(vim.fn.executable(server) == 1, "Install lua-language-server to run this integration test")
local client_id = vim.lsp.start({
	name = "test-lua-ls", cmd = { server }, root_dir = temporary,
	capabilities = { general = { positionEncodings = { "utf-16" } } },
	settings = { Lua = { telemetry = { enable = false }, workspace = { checkThirdParty = false } } },
})
local client = assert(vim.lsp.get_client_by_id(client_id))
local job, job_exit
local messages, pending, stderr = {}, "", ""
local seq = 0
local function wait_for(condition, label)
	assert(vim.wait(15000, condition, 10), "Timed out: " .. label .. "\n" .. stderr)
end
local function request(method, params)
	seq = seq + 1
	vim.fn.chansend(job, vim.json.encode({ jsonrpc = "2.0", id = seq, method = method, params = params or vim.empty_dict() }) .. "\n")
	wait_for(function() return messages[seq] ~= nil end, method)
	local response = messages[seq]
	assert(not response.error, vim.inspect(response))
	return response.result
end
local function call(name, args, expected_error)
	local response = request("tools/call", { name = name, arguments = args or vim.empty_dict() })
	assert(response.isError == (expected_error or false), vim.inspect(response))
	if expected_error then return response.content[1].text end
	return vim.json.decode(response.content[1].text)
end
local function first_result(result)
	assert(#result.errors == 0 and #result.results > 0, vim.inspect(result))
	return result.results[1].result
end

local ok, err = xpcall(function()
	wait_for(function() return client.initialized end, "LSP initialized")
	local command = bridge.command({ "codex" })
	local args = vim.json.decode(command[5]:match("=(.*)"))
	if vim.fn.executable("codex") == 1 then
		local inspect = vim.deepcopy(command)
		vim.list_extend(inspect, { "mcp", "get", "nvim_lsp", "--json" })
		local checked = vim.system(inspect, { text = true }):wait()
		assert(checked.code == 0, checked.stderr)
		local config = vim.json.decode(checked.stdout)
		assert(config.enabled and config.transport.command == vim.v.progpath, checked.stdout)
		assert(vim.deep_equal(config.transport.args, args), checked.stdout)
	end
	local proxy = { vim.v.progpath }
	vim.list_extend(proxy, args)
	job = vim.fn.jobstart(proxy, {
		on_stdout = function(_, data)
			pending = pending .. table.concat(data, "\n")
			while pending:find("\n", 1, true) do
				local stop = pending:find("\n", 1, true)
				local line = pending:sub(1, stop - 1)
				pending = pending:sub(stop + 1)
				if line ~= "" then
					local response = vim.json.decode(line)
					messages[response.id == vim.NIL and "null" or response.id] = response
				end
			end
		end,
		on_stderr = function(_, data) stderr = stderr .. table.concat(data, "\n") end,
		on_exit = function(_, code) job_exit = code end,
	})
	assert(job > 0)
	local initialized = request("initialize", { protocolVersion = "2025-06-18", capabilities = vim.empty_dict(), clientInfo = { name = "test", version = "1" } })
	assert(initialized.capabilities.tools)
	vim.fn.chansend(job, '{"jsonrpc":"2.0","method":"notifications/initialized"}\n')
	assert(#request("tools/list").tools == 10)
	request("ping")
	assert(messages["null"] == nil, "Notifications must not receive responses")
	local status = call("status")
	assert(status.buffers[1].path == path and status.buffers[1].clients[1].name == client.name)
	local hover = first_result(call("hover", { path = path, line = 5, column = 4 }))
	assert(hover.contents, vim.inspect(hover))
	local definition = first_result(call("definition", { path = path, line = 5, column = 4 }))
	assert(#definition > 0, vim.inspect(definition))
	assert(#first_result(call("references", { path = path, line = 2, column = 13 })) > 0)
	assert(#first_result(call("document_symbols", { path = path })) > 0)
	assert(#first_result(call("workspace_symbols", { path = path, query = "greet" })) > 0)

	-- A multibyte character before the query distinguishes bytes from UTF-16.
	local unicode = "local text = '😀'; M.greet('unsaved')"
	vim.api.nvim_buf_set_lines(buf, 4, 5, false, { unicode })
	local live = call("read_buffer", { path = path, start_line = 5, end_line = 5 })
	assert(live.modified and live.lines[1] == unicode)
	assert(vim.fn.readfile(path)[5] == "M.greet('world')", "Bridge must not save")
	local result = call("definition", { path = path, line = 5, column = assert(unicode:find("greet", 1, true)) })
	assert(result.results[1].position_encoding == "utf-16")
	assert(#first_result(result) > 0, "Unicode position resolves")
	assert(call("definition", { path = path, line = 5, column = 16 }, true):find("UTF%-8 character boundary"))
	call("hover", { path = path, line = 999, column = 1 }, true)
	call("hover", { path = "relative.lua", line = 1, column = 1 }, true)
	call("read_buffer", { path = path, command = "bad" }, true)
	call("diagnostics", { path = false }, true)

	vim.api.nvim_buf_set_lines(buf, 4, 5, false, { "M.greet(undefined_codex_test_variable)" })
	wait_for(function()
		for _, diagnostic in ipairs(vim.diagnostic.get(buf)) do
			if diagnostic.message:find("undefined_codex_test_variable", 1, true) then return true end
		end
	end, "live LSP diagnostics")
	local diagnostics = call("diagnostics", { path = path })
	assert(diagnostics.cached and #diagnostics.diagnostics > 0)
	assert(diagnostics.diagnostics[1].modified)
	assert(#call("diagnostics").diagnostics > 0)
	assert(vim.api.nvim_get_current_buf() == buf, "Queries preserve editor focus")

	-- A normal file load attaches the configured LSP without changing windows.
	vim.lsp.config("codex_test", { cmd = { server }, filetypes = { "lua" }, root_dir = temporary })
	vim.lsp.enable("codex_test")
	local other = temporary .. "/other.lua"
	vim.fn.writefile({ "local other = 1", "return other" }, other)
	assert(call("read_buffer", { path = other }).lines[1] == "local other = 1")
	assert(vim.api.nvim_get_current_buf() == buf)
	assert(#first_result(call("document_symbols", { path = other })) > 0)
	-- Clean buffers reload disk edits, preserving the user's autoread setting.
	local other_buf = vim.fn.bufnr(other)
	vim.bo[other_buf].autoread = false
	vim.fn.writefile({ "local other = 'changed on disk'", "return other" }, other)
	assert(call("read_buffer", { path = other }).lines[1] == "local other = 'changed on disk'")
	assert(not vim.bo[other_buf].autoread)

	vim.fn.chansend(job, "not-json\n")
	wait_for(function() return messages["null"] ~= nil end, "parse error")
	assert(messages["null"].error.code == -32700)
	request("ping") -- A bad request must not kill the adapter.
	vim.fn.chanclose(job, "stdin")
	wait_for(function() return job_exit ~= nil end, "clean EOF shutdown")
	assert(job_exit == 0, stderr)
end, debug.traceback)

if job and job_exit == nil then vim.fn.jobstop(job) end
for _, active in ipairs(vim.lsp.get_clients()) do active:stop(true) end
vim.fn.delete(temporary, "rf")
if not ok then error(err) end
print("codex-lsp: real LSP + MCP integration passed")
