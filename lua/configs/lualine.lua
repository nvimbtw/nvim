-- Marble — editorial minimal statusline.
-- No separators, no powerline chrome. Muted ink, the mode is the only accent
-- (and it shifts colour per editor mode, matching the cursor colours).
--
-- The theme is rebuilt on ColorScheme rather than baked once, so a system mode
-- switch carries the statusline with it: lualine.setup() merges into the live
-- config, so re-running it swaps the palette without rebuilding the sections.

local marble = require("marble")

local function clients_lsp()
	local clients = vim.lsp.get_clients({ bufnr = vim.api.nvim_get_current_buf() })
	if next(clients) == nil then
		return ""
	end

	local c = {}
	for _, client in pairs(clients) do
		table.insert(c, client.name)
	end
	return "󰒋 " .. table.concat(c, " ")
end

-- Neovim's native tabline is top-only and can't be relocated. Hide it and render
-- tab pages in the bottom (global) statusline instead — see lualine_z below.
vim.o.showtabline = 0

--- Every editor mode keeps the same quiet body; only the mode badge (a) takes
--- the accent.
---
--- bg is NONE throughout, not `surface`. The editor runs transparent and the
--- terminal now runs translucent, so painting `surface` here would draw the one
--- opaque band across the bottom of an otherwise see-through window — the exact
--- seam a statusline is least able to hide, since it spans the full width.
local function scheme(c, accent)
	return {
		a = { fg = accent, bg = "NONE", gui = "bold" },
		b = { fg = c.fg, bg = "NONE" },
		c = { fg = c.muted, bg = "NONE" },
		x = { fg = c.muted, bg = "NONE" },
		y = { fg = c.muted, bg = "NONE" },
		z = { fg = c.fg, bg = "NONE" },
	}
end

local function palette(c)
	local flat = {
		a = { fg = c.muted, bg = "NONE" },
		b = { fg = c.muted, bg = "NONE" },
		c = { fg = c.muted, bg = "NONE" },
		x = { fg = c.muted, bg = "NONE" },
		y = { fg = c.muted, bg = "NONE" },
		z = { fg = c.muted, bg = "NONE" },
	}
	return {
		normal = scheme(c, c.aqua),
		insert = scheme(c, c.sand),
		visual = scheme(c, c.violet),
		command = scheme(c, c.green),
		replace = scheme(c, c.red),
		inactive = flat,
	}
end

local function configure()
	local c = marble.roles()
	-- Fall back to lualine's own detection if the rice has not been built.
	local theme = c and palette(c) or "auto"
	local tabs_color = c
			and {
				active = { fg = c.sand, bg = "NONE", gui = "bold" },
				inactive = { fg = c.muted, bg = "NONE" },
			}
		or nil

	require("lualine").setup({
		options = {
			theme = theme,
			component_separators = "",
			section_separators = "",
			globalstatus = true,
		},
		sections = {
			lualine_a = {
				{
					"mode",
					fmt = function(s)
						return s:lower()
					end,
				},
			},
			lualine_b = { "branch" },
			lualine_c = { "diagnostics" },
			lualine_x = { "diff" },
			lualine_y = { clients_lsp },
			lualine_z = {
				"filetype",
				{
					"tabs",
					mode = 2, -- name + index; set to 1 for numbers only
					cond = function()
						return #vim.api.nvim_list_tabpages() > 1
					end,
					tabs_color = tabs_color,
				},
			},
		},
		inactive_sections = {
			lualine_a = {},
			lualine_b = {},
			lualine_c = { "filename" },
			lualine_x = { "location" },
			lualine_y = {},
			lualine_z = {},
		},
		tabline = {},
		extensions = {},
	})
end

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("MarbleLualine", { clear = true }),
	pattern = "*",
	callback = configure,
})

configure()
