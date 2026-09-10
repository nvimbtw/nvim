-- Marble runs on Kanagawa's engine — see lua/configs/theme.lua for why, and
-- for the role mapping that turns Dragon and Lotus into Marble Dark and Light.
return {
	"rebelot/kanagawa.nvim",
	name = "kanagawa",
	priority = 1000,
	config = function()
		require("configs.theme")
	end,
}
