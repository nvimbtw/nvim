local telescope = require("telescope")
local builtin = require("telescope.builtin")
-- Preserve Telescope's API; route this config's pickers into the file tab.
builtin = setmetatable({}, {
	__index = function(_, name)
		local picker = require("telescope.builtin")[name]
		return function(...)
			require("workspace").go("files")
			return picker(...)
		end
	end,
})
-- builtin.find_files({ hidden = true })

-- Setup telescope
telescope.setup({
	defaults = {
		border = true,
		-- Telescope orders its chars differently from nvim_open_win, so the
		-- set is taken from marble_border in telescope's own order rather
		-- than written out again here.
		borderchars = {
			prompt = require("marble_border").telescope,
			results = require("marble_border").telescope,
			preview = require("marble_border").telescope,
		},
	},
	pickers = {
		find_files = {
			hidden = true,
		},
	},
	extensions = {
		["ui-select"] = {
			require("telescope.themes").get_dropdown(),
		},
	},
})

-- Load extensions
pcall(telescope.load_extension, "fzf")
pcall(telescope.load_extension, "ui-select")

-- Keymaps
vim.keymap.set("n", "<leader>sk", builtin.keymaps, { desc = "[S]earch [K]eymaps" })
vim.keymap.set("n", "<leader>ss", builtin.builtin, { desc = "[S]earch [S]elect Telescope" })
vim.keymap.set("n", "<leader>sw", builtin.grep_string, { desc = "[S]earch current [W]ord" })
vim.keymap.set("n", "<leader>sg", builtin.live_grep, { desc = "[S]earch by [G]rep" })
vim.keymap.set("n", "<leader>sr", builtin.resume, { desc = "[S]earch [R]esume" })
vim.keymap.set("n", "<leader>s.", builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
vim.keymap.set("n", "<leader><leader>", builtin.buffers, { desc = "[ ] Find existing buffers" })

-- Special search functions
vim.keymap.set("n", "<leader>/", function()
	builtin.current_buffer_fuzzy_find(require("telescope.themes").get_dropdown({
		winblend = 10,
		previewer = false,
	}))
end, { desc = "[/] Fuzzily search in current buffer" })

vim.keymap.set("n", "<leader>s/", function()
	builtin.live_grep({
		grep_open_files = true,
		prompt_title = "Live Grep in Open Files",
	})
end, { desc = "[S]earch [/] in Open Files" })

vim.keymap.set("n", "<leader>sn", function()
	builtin.find_files({ cwd = vim.fn.stdpath("config") })
end, { desc = "[S]earch [N]eovim files" })

-- Marble: borders in sand, everything the eye tracks in aqua. Re-applied on
-- ColorScheme so a system mode switch carries the picker with it.
local function marble_highlights()
	local c = require("marble").roles()
	if not c then return end
	local hl = function(g, spec) vim.api.nvim_set_hl(0, g, spec) end

	for _, border in ipairs({ "", "Prompt", "Results", "Preview" }) do
		hl("Telescope" .. border .. "Border", { fg = c.sand, bg = "NONE" })
	end

	hl("TelescopePromptNormal", { fg = c.aqua, bg = "NONE", italic = true })
	hl("TelescopePromptPrefix", { fg = c.aqua, bg = "NONE" })
	hl("TelescopeMatching", { fg = c.aqua, bg = "NONE" })
	hl("TelescopePreviewLine", { fg = c.aqua, bg = "NONE" })

	for _, title in ipairs({ "Prompt", "Results", "Preview" }) do
		hl("Telescope" .. title .. "Title", { fg = c.aqua, bg = "NONE", bold = true })
	end
end

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("MarbleTelescope", { clear = true }),
	pattern = "*",
	callback = marble_highlights,
})

marble_highlights()
