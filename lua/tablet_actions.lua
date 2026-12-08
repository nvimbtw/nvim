local M = {}
local api = vim.api

local function item(label, action, search)
	return { label = label, action = action, search = search }
end

local function branch(label, children)
	return { label = label, children = children }
end

local function buffers()
	local items = { item("Last buffer", "last_buffer") }
	for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
		if info.name ~= "" and vim.bo[info.bufnr].buftype == "" then
			local name = vim.fn.fnamemodify(info.name, ":~:.")
			table.insert(items, {
				label = name .. (info.changed == 1 and "  •" or ""),
				action = "buffer:" .. info.bufnr,
				active = info.bufnr == api.nvim_get_current_buf(),
			})
		end
	end
	return items
end

local function harpoon()
	local items = { item("Mark current file", "harpoon_mark") }
	local ok, marks = pcall(require, "harpoon.mark")
	if ok then
		local paths = require("harpoon").get_mark_config().marks
		for i = 1, marks.get_length(paths) do
			local path = marks.get_marked_file_name(i, paths)
			if path and path ~= "" then
				table.insert(items, item(path, "harpoon:" .. i))
			end
		end
	end
	return items
end

local function problems(buf)
	local diagnostics = vim.diagnostic.get(buf)
	if not buf then
		diagnostics = vim.tbl_filter(function(line)
			return api.nvim_buf_is_valid(line.bufnr) and vim.bo[line.bufnr].buflisted
		end, diagnostics)
	end
	table.sort(diagnostics, function(a, b)
		local left = { a.severity, a.bufnr, a.lnum, a.col }
		local right = { b.severity, b.bufnr, b.lnum, b.col }
		for i, value in ipairs(left) do
			if value ~= right[i] then return value < right[i] end
		end
		return false
	end)
	local items = {}
	for i = 1, math.min(100, #diagnostics) do
		local line = diagnostics[i]
		local path = vim.fs.basename(api.nvim_buf_get_name(line.bufnr))
		local severity = ({ "Error", "Warning", "Info", "Hint" })[line.severity]
		table.insert(items, item(("%s  ·  %s:%d  %s"):format(
			severity, path, line.lnum + 1, (line.message:gsub("%s+", " "))
		), ("diagnostic:%d:%d:%d"):format(line.bufnr, line.lnum + 1, line.col)))
	end
	if #items == 0 then table.insert(items, { label = "No diagnostics" }) end
	return items
end

local function files_win()
	local workspace = require("workspace")
	local tab = workspace.tabs.files
	return tab and api.nvim_tabpage_is_valid(tab) and api.nvim_tabpage_get_win(tab) or api.nvim_get_current_win()
end

local function tab_context()
	local win = files_win()
	local buf = api.nvim_win_get_buf(win)
	-- Harpoon uses the current project directory, including window-local cwd.
	local marks = api.nvim_win_call(win, harpoon)
	local compile = {
		item("Run compile", "compile_run"),
		item("Open compile output", "compile_output"),
		item("Previous compiler error", "compile_previous"),
		item("Next compiler error", "compile_next"),
	}
	local status = require("workspace").build_status
	return {
		title = "Neovim",
		items = {
			item("Find files", "find_files", true),
			item("Search project", "search_project", true),
			branch("Buffers", buffers()),
			branch("Harpoon", marks),
			branch("Find", {
				item("Find files", "find_files", true),
				item("Search project", "search_project", true),
				item("Search current file", "search_buffer", true),
				item("Recent files", "recent_files", true),
			}),
			branch("Problems", {
				branch("Current file", problems(buf)),
				branch("All open buffers", problems(nil)),
			}),
			branch("Compile" .. (status ~= "idle" and " · " .. status or ""), compile),
			branch("Git", { item("Open Neogit", "neogit"), item("Commit graph", "git_graph") }),
		},
	}
end

local actions = {
	find_files = function() vim.cmd.Tv("files") end,
	search_project = function() vim.cmd.Tv("text") end,
	search_buffer = function()
		require("telescope.builtin").current_buffer_fuzzy_find(require("telescope.themes").get_dropdown({
			previewer = false,
		}))
	end,
	recent_files = function() require("telescope.builtin").oldfiles() end,
	last_buffer = function() vim.cmd.buffer("#") end,
	harpoon_mark = function() require("harpoon.mark").add_file() end,
	compile_run = function() require("configs.compile").run() end,
	compile_output = function() require("workspace").go("compile") end,
	compile_previous = function() require("compile").prev_error() end,
	compile_next = function() require("compile").next_error() end,
	neogit = function() vim.cmd.Neogit() end,
	git_graph = function()
		require("neogit").action("log", "log_current", { "--graph", "--decorate", "--color" })()
	end,
}

local function select(action)
	local callback = actions[action]
	if callback then
		require("workspace").go("files")
		callback()
		return true
	end

	local slot = tonumber(action:match("^harpoon:(%d+)$"))
	if slot then
		require("workspace").go("files")
		if not require("harpoon.mark").get_marked_file_name(slot) then return false end
		require("harpoon.ui").nav_file(slot)
		return true
	end

	local buf = tonumber(action:match("^buffer:(%d+)$"))
	local diagnostic, row, col = action:match("^diagnostic:(%d+):(%d+):(%d+)$")
	buf = buf or tonumber(diagnostic)
	if not buf or not api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then return false end
	require("workspace").go("files")
	api.nvim_win_set_buf(0, buf)
	if row then
		row = math.min(tonumber(row), api.nvim_buf_line_count(buf))
		local text = api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
		api.nvim_win_set_cursor(0, { row, math.min(tonumber(col), #text) })
	end
	return true
end

function M.request(action)
	if action == "list" then return vim.json.encode(tab_context()) end
	return select(action) and 1 or 0
end

return M
