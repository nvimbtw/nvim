return {
	"nwiizo/codex.nvim",
	event = "VeryLazy",
	opts = {
		backend = "terminal",
		cwd = "root",
		focus_after_send = false,
		terminal = {
			layout = "split",
			split_side = "right",
			split_width_percentage = 0.35,
			auto_insert = true,
			window_navigation = false,
		},
	},
	keys = {
		{ "<leader>ao", "<cmd>CodexFocus<cr>", desc = "Codex: open or focus" },
		{ "<leader>ap", "<cmd>CodexPrompt<cr>", desc = "Codex: prompt" },
		{ "<leader>ai", "<cmd>CodexAdd<cr>", desc = "Codex: include current file" },
		{
			"<leader>ay",
			":<C-U>CodexSendVisual<CR>",
			mode = "v",
			desc = "Codex: send selection",
		},
	},
}
