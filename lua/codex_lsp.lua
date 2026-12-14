-- The editor half of the MCP bridge. All LSP requests run in this Neovim.
local M = {}
local socket
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")

local methods = {
	hover = "textDocument/hover",
	definition = "textDocument/definition",
	type_definition = "textDocument/typeDefinition",
	implementation = "textDocument/implementation",
	references = "textDocument/references",
	document_symbols = "textDocument/documentSymbol",
	workspace_symbols = "workspace/symbol",
}

local function integer(value, name, default, maximum)
	value = value == nil and default or value
	assert(type(value) == "number" and value % 1 == 0 and value >= 1, name .. " must be a positive integer")
	assert(not maximum or value <= maximum, name .. " is too large")
	return value
end

local function buffer(path)
	assert(type(path) == "string" and path:sub(1, 1) == "/", "path must be an absolute filename")
	path = vim.fs.normalize(path)
	local buf = vim.fn.bufnr(path)
	if buf == -1 or not vim.api.nvim_buf_is_loaded(buf) then
		assert(vim.fn.filereadable(path) == 1, "File does not exist: " .. path)
		buf = vim.fn.bufadd(path)
		vim.fn.bufload(buf)
	end
	assert(vim.bo[buf].buftype == "", "Only file buffers are supported")
	-- Pick up Codex's disk edits, but never overwrite unsaved editor changes.
	if not vim.bo[buf].modified then
		local autoread = vim.bo[buf].autoread
		vim.bo[buf].autoread = true
		local ok, err = pcall(vim.cmd, "silent checktime " .. buf)
		vim.bo[buf].autoread = autoread
		assert(ok, err)
	end
	return buf
end

local function metadata(buf)
	return {
		path = vim.api.nvim_buf_get_name(buf),
		modified = vim.bo[buf].modified,
		changedtick = vim.api.nvim_buf_get_changedtick(buf),
	}
end

function M.tools()
	local path = { type = "string", description = "Absolute file path. Files are loaded without switching editor focus." }
	local position = {
		path = path,
		line = { type = "integer", minimum = 1, description = "1-based line in the live Neovim buffer." },
		column = { type = "integer", minimum = 1, description = "1-based UTF-8 byte column, not UTF-16 units." },
	}
	local result = {}
	local function add(name, description, properties, required)
		result[#result + 1] = {
			name = name,
			description = description,
			inputSchema = {
				type = "object", properties = properties, required = required, additionalProperties = false,
			},
			annotations = { readOnlyHint = true, destructiveHint = false, openWorldHint = false },
		}
	end
	add("status", "List this Neovim instance's loaded files, unsaved changes, and attached LSP servers and supported queries.", vim.empty_dict(), {})
	add("read_buffer", "Read live editor text, including unsaved changes. Use before positional queries when a buffer is modified.", {
		path = path,
		start_line = { type = "integer", minimum = 1 },
		end_line = { type = "integer", minimum = 1 },
	}, { "path" })
	add("diagnostics", "Read Neovim's cached diagnostics for a file, or all loaded files when path is omitted. Servers publish asynchronously; an empty list does not prove the code is error-free.", { path = path }, {})
	for _, name in ipairs({ "hover", "definition", "type_definition", "implementation", "references" }) do
		add(name, "Query " .. name:gsub("_", " ") .. " using Neovim's attached LSP servers. Results are raw LSP data, grouped by server with its position encoding. Result ranges are 0-based.", position, { "path", "line", "column" })
	end
	add("document_symbols", "List a file's symbols using attached LSP servers. Raw LSP ranges are 0-based in the returned position_encoding.", { path = path }, { "path" })
	add("workspace_symbols", "Search symbols using servers attached to path, which selects the workspace. Raw LSP ranges are 0-based in the returned position_encoding.", {
		path = path, query = { type = "string", description = "Symbol name to search for." },
	}, { "path", "query" })
	return result
end

function M.call(name, args)
	assert(type(args) == "table", "arguments must be an object")
	local schema
	for _, tool in ipairs(M.tools()) do
		if tool.name == name then schema = tool.inputSchema end
	end
	assert(schema, "Unknown tool: " .. tostring(name))
	for key, value in pairs(args) do
		local property = schema.properties[key]
		assert(property, "Unknown argument: " .. tostring(key))
		if property.type == "integer" then
			integer(value, key)
		else
			assert(type(value) == property.type, key .. " must be a " .. property.type)
		end
	end
	for _, key in ipairs(schema.required) do assert(args[key] ~= nil, "Missing argument: " .. key) end
	if name == "status" then
		local buffers = {}
		for _, buf in ipairs(vim.api.nvim_list_bufs()) do
			if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
				local item = metadata(buf)
				item.clients = {}
				for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
					local supported = {}
					for tool, method in pairs(methods) do
						if client:supports_method(method, buf) then supported[#supported + 1] = tool end
					end
					table.sort(supported)
					item.clients[#item.clients + 1] = { name = client.name, id = client.id, root_dir = client.root_dir, queries = supported }
				end
				buffers[#buffers + 1] = item
			end
		end
		return { buffers = buffers, cwd = vim.fn.getcwd() }
	end
	local buf = args.path and buffer(args.path) or nil
	if name == "diagnostics" then
		local diagnostics = {}
		for _, diagnostic in ipairs(vim.diagnostic.get(buf)) do
			local item = metadata(diagnostic.bufnr)
			item.line, item.column = diagnostic.lnum + 1, diagnostic.col + 1
			item.end_line, item.end_column = (diagnostic.end_lnum or diagnostic.lnum) + 1, (diagnostic.end_col or diagnostic.col) + 1
			item.severity = vim.diagnostic.severity[diagnostic.severity]
			item.message, item.source, item.code = diagnostic.message, diagnostic.source, diagnostic.code
			diagnostics[#diagnostics + 1] = item
		end
		return { diagnostics = diagnostics, cached = true, position_encoding = "utf-8", line_base = 1, column_base = 1 }
	end
	local info = metadata(buf)
	if name == "read_buffer" then
		local count = vim.api.nvim_buf_line_count(buf)
		local first = integer(args.start_line, "start_line", 1, count)
		local last = integer(args.end_line, "end_line", math.min(count, first + 499), count)
		assert(last >= first and last - first < 2000, "Read between 1 and 2000 lines at a time")
		info.start_line, info.end_line, info.total_lines = first, last, count
		info.lines = vim.api.nvim_buf_get_lines(buf, first - 1, last, false)
		return info
	end
	local method = methods[name]
	local function ready_clients()
		return vim.tbl_filter(function(client) return client.initialized and not client:is_stopped() end, vim.lsp.get_clients({ bufnr = buf }))
	end
	local clients = ready_clients()
	if #clients == 0 then
		vim.wait(2000, function() clients = ready_clients(); return #clients > 0 end, 20)
	end
	assert(#clients > 0, "No ready LSP server attached to " .. args.path .. ". Open the file and check :LspInfo, then retry.")
	local line, column, text
	if args.line ~= nil then
		line = integer(args.line, "line", nil, vim.api.nvim_buf_line_count(buf)) - 1
		text = vim.api.nvim_buf_get_lines(buf, line, line + 1, false)[1]
		column = integer(args.column, "column", nil, #text + 1) - 1
		local byte = text:byte(column + 1)
		assert(not byte or byte < 128 or byte >= 192, "column must point to a UTF-8 character boundary")
	end
	if name == "workspace_symbols" then assert(type(args.query) == "string", "query must be a string") end
	info.results, info.errors = {}, {}
	local deadline = vim.uv.hrtime() + 8e9
	local supported = false
	for _, client in ipairs(clients) do
		if client:supports_method(method, buf) then
			supported = true
			local params = { textDocument = { uri = vim.uri_from_bufnr(buf) } }
			if line then
				params.position = { line = line, character = vim.str_utfindex(text, client.offset_encoding, column, false) }
			end
			if name == "references" then params.context = { includeDeclaration = true } end
			if name == "workspace_symbols" then params = { query = args.query } end
			local remaining = math.max(1, math.floor((deadline - vim.uv.hrtime()) / 1e6))
			local response, err = client:request_sync(method, params, remaining, buf)
			if not response or response.err then
				info.errors[#info.errors + 1] = { server = client.name, message = response and response.err or err or "Request failed" }
			else
				info.results[#info.results + 1] = { server = client.name, position_encoding = client.offset_encoding, result = response.result or vim.NIL }
			end
		end
	end
	assert(supported, "Attached servers do not support " .. method)
	info.buffer_changed_during_request = info.changedtick ~= vim.api.nvim_buf_get_changedtick(buf)
	return info
end

function M.command(base)
	if not socket then
		-- A separate local socket in Neovim's private temporary directory. Each
		-- editor gets its own address, passed explicitly to its Codex process.
		socket = vim.fn.serverstart(vim.fn.tempname() .. "-codex-lsp")
	end
	local command = vim.deepcopy(base)
	local args = { "--headless", "-u", "NONE", "-i", "NONE", "-n", "-l", root .. "/scripts/codex-lsp-mcp.lua", socket }
	-- JSON string/array encoding is also valid TOML for these values.
	vim.list_extend(command, {
		"-c", "mcp_servers.nvim_lsp.command=" .. vim.json.encode(vim.v.progpath),
		"-c", "mcp_servers.nvim_lsp.args=" .. vim.json.encode(args),
		"-c", "mcp_servers.nvim_lsp.enabled=true",
		"-c", "mcp_servers.nvim_lsp.tool_timeout_sec=15",
	})
	return command
end

return M
