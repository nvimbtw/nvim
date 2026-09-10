require("tv").setup({
	tv_binary = "tv",
	global_keybindings = {
		channels = "<leader>tv",
	},
	quickfix = {
		auto_open = true,
	},
	window = {
		width = 0.90,
		height = 0.90,
		-- tv draws its own panes inside this window; the window itself still
		-- wants the editor's border so it reads as a sheet over the buffer
		-- rather than a hole cut in it.
		border = require("marble_border").win,
		title = "   Television ",
		title_pos = "center",
	},
	channels = {
		files = {
			keybinding = "<leader>ff",
		},
		text = {
			keybinding = "<leader>fg",
		},
	},
})
