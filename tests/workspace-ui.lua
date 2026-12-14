-- Full-config TUI smoke check: nvim -i NONE -S tests/workspace-ui.lua [file]
local source = vim.fn.argc() > 0 and vim.fn.fnamemodify(vim.fn.argv(0), ":p") or nil
vim.defer_fn(function()
	local ok, err = pcall(function()
		local workspace = require("workspace")
		assert(#vim.api.nvim_list_tabpages() == 2, "expected two tabs")
		assert(vim.api.nvim_get_current_tabpage() == workspace.tabs.files, "expected Files focused")
		assert(not require("codex").status().running, "Codex started automatically")
		assert(vim.o.showtabline == 2 and vim.o.laststatus == 3, "chrome dimensions changed")
		for _, group in ipairs({ "TabLine", "TabLineSel", "TabLineFill", "lualine_a_tabs_active", "lualine_a_tabs_inactive" }) do
			assert(vim.api.nvim_get_hl(0, { name = group, link = false }).bg == nil, group .. " is opaque")
		end
		if source then
			assert(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(workspace.win("files"))) == source)
		end
		workspace.go("compile")
		assert(vim.api.nvim_get_current_tabpage() == workspace.tabs.compile, "expected Compile focused")
		workspace.go("files")
		for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
			assert(#vim.api.nvim_tabpage_list_wins(tab) == 1, "unexpected split")
		end
		assert(vim.v.errmsg == "", vim.v.errmsg)
	end)
	if not ok then
		io.stderr:write("WORKSPACE UI CHECK FAILED: " .. tostring(err) .. "\n")
		vim.cmd("cquit 1")
	else
		print("WORKSPACE UI CHECK PASSED")
		vim.cmd("qa!")
	end
end, 700)
