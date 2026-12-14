-- Dependency-free MCP stdio adapter; launched by Codex, not the user's init.lua.
vim.opt.rtp:prepend(vim.fn.fnamemodify(arg[0], ":p:h:h"))
local bridge = require("codex_lsp")
local channel = vim.fn.sockconnect("pipe", assert(arg[1], "Missing Neovim socket"), { rpc = true })
assert(channel > 0, "Could not connect to Neovim")

local function rpc_error(code, message)
	return { code = code, message = message }
end

local function handle(request)
	if type(request) ~= "table" or request.jsonrpc ~= "2.0" or type(request.method) ~= "string" then
		return { jsonrpc = "2.0", id = vim.NIL, error = rpc_error(-32600, "Invalid Request") }
	end
	if request.id == nil then return end -- Notifications, including initialized/cancelled.
	local result, err
	local params = request.params or {}
	if type(params) ~= "table" then
		err = rpc_error(-32602, "params must be an object")
	elseif request.method == "initialize" then
		result = {
			protocolVersion = "2025-06-18",
			capabilities = { tools = { listChanged = false } },
			serverInfo = { name = "nvim-lsp", version = "1.0.0" },
			instructions = "Use these tools for semantic code queries through the user's live Neovim LSP servers. Start with status. Unsaved buffers are authoritative; use read_buffer before positional queries. Inputs use absolute paths and 1-based lines / UTF-8 byte columns. Query results preserve raw LSP 0-based ranges and include each server's position encoding. Diagnostics are asynchronous cached editor results. Tools do not edit or save files.",
		}
	elseif request.method == "ping" then
		result = vim.empty_dict()
	elseif request.method == "tools/list" then
		result = { tools = bridge.tools() }
	elseif request.method == "tools/call" then
		local known = false
		for _, tool in ipairs(bridge.tools()) do if tool.name == params.name then known = true end end
		if not known then
			err = rpc_error(-32602, "Unknown tool: " .. tostring(params.name))
		else
			-- Pass arguments as data, never interpolate them into executable Lua.
			local ok, value = pcall(vim.rpcrequest, channel, "nvim_exec_lua",
				"return require('codex_lsp').call(...)", { params.name, params.arguments or vim.empty_dict() })
			local failed = not ok or (value.errors and #value.errors > 0 and #value.results == 0)
			result = { content = { { type = "text", text = ok and vim.json.encode(value) or tostring(value) } }, isError = failed or false }
		end
	else
		err = rpc_error(-32601, "Method not found: " .. request.method)
	end
	return { jsonrpc = "2.0", id = request.id, result = result, error = err }
end

-- Blocking reads are confined to this helper process. rpcrequest pumps its RPC
-- event loop; the editor remains responsive while waiting for LSP responses.
for line in io.lines() do
	local ok, request = pcall(vim.json.decode, line)
	local response
	if ok then
		local handled, value = pcall(handle, request)
		if handled then
			response = value
		else
			response = { jsonrpc = "2.0", id = type(request) == "table" and request.id or vim.NIL, error = rpc_error(-32603, tostring(value)) }
		end
	else
		response = { jsonrpc = "2.0", id = vim.NIL, error = rpc_error(-32700, "Parse error") }
	end
	if response then io.write(vim.json.encode(response), "\n"); io.flush() end
end
vim.fn.chanclose(channel)
