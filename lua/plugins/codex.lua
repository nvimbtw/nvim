return {
	"nwiizo/codex.nvim",
	event = "VeryLazy",
	opts = {
		backend = "terminal",
		-- Full access for Codex launched by Neovim, as requested.
		cmd = { "codex", "--dangerously-bypass-approvals-and-sandbox" },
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
	config = function(_, opts)
		opts.cmd = require("codex_lsp").command(opts.cmd)
		require("codex").setup(opts)
	end,
	keys = {
		{ "<leader>ao", function() require("codex").open() end, desc = "Codex: open" },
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
