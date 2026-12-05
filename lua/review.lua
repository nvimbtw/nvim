-- One review tab per checkout. All paths passed by the shell are data.
local M = {}
local api = vim.api
local previous

local function git(root, args)
	local cmd = { "git", "-C", root }
	vim.list_extend(cmd, args)
	local result = vim.system(cmd, { text = false }):wait()
	return result.code == 0 and result.stdout or nil
end

local function changes(root)
	local names, seen = {}, {}
	local function collect(output)
		for _, path in ipairs(vim.split(output or "", "\0", { plain = true, trimempty = true })) do
			if not seen[path] then
				seen[path] = true
				table.insert(names, path)
			end
		end
	end
	local base
	for _, ref in ipairs({ "refs/remotes/origin/HEAD", "refs/heads/main", "refs/heads/master" }) do
		base = git(root, { "merge-base", "HEAD", ref })
		if base then break end
	end
	if base then collect(git(root, { "diff", "--name-only", "-z", vim.trim(base), "HEAD", "--" })) end
	collect(git(root, { "diff", "--name-only", "-z", "HEAD", "--" }))
	collect(git(root, { "ls-files", "-z", "--others", "--exclude-standard" }))
	return names, base
end

function M.open(path)
	local root = assert(vim.uv.fs_realpath(path), "Checkout no longer exists")
	local ws = require("workspace")
	ws.ensure()
	local origin = api.nvim_get_current_tabpage()
	for _, tab in ipairs(api.nvim_list_tabpages()) do
		if vim.t[tab].review_root == root then
			if origin ~= tab then previous = origin end
			api.nvim_set_current_tabpage(tab)
			return 1
		end
	end
	local primary = ws.tabs.files
	local number = api.nvim_tabpage_get_number(primary)
	if vim.uv.fs_realpath(vim.fn.getcwd(-1, number)) == root then
		if origin ~= primary then previous = origin end
		api.nvim_set_current_tabpage(primary)
		vim.t.review_root = root
		local buf = api.nvim_get_current_buf()
		-- An existing editor is a resume target. Replace only a pristine landing page.
		if vim.bo[buf].modified or vim.bo[buf].buftype == "terminal" or
			(api.nvim_buf_get_name(buf) ~= "" and vim.bo[buf].filetype ~= "snacks_dashboard") then
			return 1
		end
		if vim.bo[buf].buftype == "" and (api.nvim_buf_line_count(buf) > 1 or
			api.nvim_buf_get_lines(buf, 0, 1, false)[1] ~= "") then return 1 end
		vim.cmd("enew")
	else
		previous = origin
		vim.cmd("tabnew")
	end
	vim.t.review_root = root
	vim.cmd.tcd({ args = { root }, magic = { file = false } })
	local buf = api.nvim_get_current_buf()
	vim.bo[buf].buftype = "nofile"
	vim.bo[buf].bufhidden = "hide"
	vim.bo[buf].swapfile = false
	local names = {}
	local function refresh()
		local base
		names, base = changes(root)
		local lines = { vim.fs.basename(root), base and "Changes since " .. base:sub(1, 10) .. " + working tree" or "Working tree", "" }
		for _, name in ipairs(names) do table.insert(lines, vim.fn.strtrans(name)) end
		if #names == 0 then table.insert(lines, "No changed files") end
		vim.bo[buf].modifiable = true
		api.nvim_buf_set_lines(buf, 0, -1, false, lines)
		vim.bo[buf].modifiable = false
		vim.bo[buf].modified = false
	end
	refresh()
	api.nvim_win_set_cursor(0, { 4, 0 })
	vim.keymap.set("n", "r", refresh, { buffer = buf, desc = "Refresh changed files" })
	vim.keymap.set("n", "<CR>", function()
		local name = names[api.nvim_win_get_cursor(0)[1] - 3]
		if not name then return end
		local file = vim.fs.joinpath(root, name)
		if vim.fn.filereadable(file) == 1 then vim.cmd.edit({ args = { file }, magic = { file = false } })
		else vim.notify("File removed from checkout: " .. name) end
	end, { buffer = buf, desc = "Review file" })
	return 1
end

function M.back()
	if previous and api.nvim_tabpage_is_valid(previous) then
		local target = previous
		previous = api.nvim_get_current_tabpage()
		api.nvim_set_current_tabpage(target)
	end
end

return M
