local M = { tabs = {}, build_status = "idle" }
local roles = { "files", "compile" }
local placeholders = {}
local arranging = false
local last_files

local function valid(tab)
	return tab and vim.api.nvim_tabpage_is_valid(tab)
end

function M.placeholder(role)
	local buf = placeholders[role]
	if not buf or not vim.api.nvim_buf_is_valid(buf) then
		buf = vim.api.nvim_create_buf(false, true)
		placeholders[role] = buf
		vim.bo[buf].bufhidden = "hide"
		vim.bo[buf].filetype = "workspace"
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
			"", "  " .. role,
			"", "  Compile from files with <leader>cc. Output appears here.",
		})
		vim.bo[buf].modifiable = false
	end
	return buf
end

-- Keep handles, not tab numbers: closing a tab must not redirect its shortcut.
function M.ensure()
	if arranging then return end
	arranging = true
	local original = vim.api.nvim_get_current_win()
	if not next(M.tabs) then M.tabs.files = vim.api.nvim_get_current_tabpage() end
	for index, role in ipairs(roles) do
		if not valid(M.tabs[role]) then
			vim.cmd("tabnew")
			M.tabs[role] = vim.api.nvim_get_current_tabpage()
			if role ~= "files" then vim.api.nvim_win_set_buf(0, M.placeholder(role)) end
		end
		vim.api.nvim_tabpage_set_var(M.tabs[role], "workspace_role", role)
		if vim.api.nvim_tabpage_get_number(M.tabs[role]) ~= index then
			vim.api.nvim_set_current_tabpage(M.tabs[role])
			vim.cmd("tabmove " .. (index - 1))
		end
	end
	if vim.api.nvim_win_is_valid(original) then vim.api.nvim_set_current_win(original) end
	arranging = false
end

function M.win(role)
	M.ensure()
	local tab = role == "files" and valid(last_files) and last_files or M.tabs[role]
	local current = vim.api.nvim_tabpage_get_win(tab)
	if vim.api.nvim_win_get_config(current).relative == "" then return current end
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
		if vim.api.nvim_win_get_config(win).relative == "" then return win end
	end
	return current
end

function M.go(role)
	vim.cmd("stopinsert")

	vim.api.nvim_set_current_win(M.win(role))
	if role == "compile" then
		local term = package.loaded["compile.term"]
		if term and vim.api.nvim_buf_is_valid(term.state.buf) then
			term.state.win = M.win("compile")
			vim.api.nvim_win_set_buf(term.state.win, term.state.buf)
		end
	end
end

function M.in_files(callback)
	M.go("files")
	return callback()
end

function M.label(name, context)
	local tab = vim.api.nvim_list_tabpages()[context.tabnr]
	local role = tab and vim.t[tab].workspace_role
	if role == "compile" and M.build_status ~= "idle" then
		return "compile · " .. M.build_status
	end
	return (tab and vim.t[tab].review_root and vim.fs.basename(vim.t[tab].review_root)) or role or name
end

function M.set_build_status(status)
	M.build_status = status
	vim.cmd("redrawtabline")
	local ok, lualine = pcall(require, "lualine")
	if ok then lualine.refresh({ place = { "tabline" } }) end
end

function M.start()
	M.ensure()
	M.go("files")
end

function M.setup()
	vim.opt.hidden = true
	vim.opt.showtabline = 2
	local group = vim.api.nvim_create_augroup("MarbleWorkspace", { clear = true })
	vim.keymap.set("n", "<leader>wp", function() require("review").back() end, { desc = "Previous checkout" })
	vim.api.nvim_create_autocmd({ "TabEnter", "DirChanged" }, {
		group = group,
		callback = function()
			local tab = vim.api.nvim_get_current_tabpage()
			if tab == M.tabs.files or vim.t[tab].review_root then last_files = tab end
		end,
	})
	vim.api.nvim_create_autocmd("FileType", {
		group = group, pattern = "workspace",
		callback = function()
			vim.opt_local.number = false
			vim.opt_local.relativenumber = false
			vim.opt_local.signcolumn = "no"
		end,
	})
	vim.api.nvim_create_autocmd("User", {
		group = group, pattern = "VeryLazy", once = true,
		callback = function()
			vim.schedule(function()
				if #vim.api.nvim_list_uis() > 0 then M.start() end
			end)
		end,
	})
	for index, role in ipairs(roles) do
		local command = ("<Cmd>lua require('workspace').go('%s')<CR>"):format(role)
		vim.keymap.set("n", "<leader>" .. index, command, { desc = "Workspace: " .. role })
	end
end

return M
