return {
	'pohlrabi404/compile.nvim',
	-- This event makes sure the plugin loads lazily. You can
	-- use any event you like, such as `ft` for file types or `autocmds`.
	event = "VeryLazy",
	config = function()
		require('configs.compile')
	end,
}
