-- Marble — the editor half of the system palette.
--
-- Marble began as Kanagawa's Lotus and Dragon, so Kanagawa is still the engine
-- here: it already carries the several thousand highlight links a modern
-- Neovim needs, and re-deriving those from scratch would buy nothing. What
-- changes is the colours it hands out.
--
-- The seam used is `colors.theme`, not `colors.palette`. Overriding the
-- palette would mean remapping fifty hexes and hoping Kanagawa's own
-- semantics still land where they used to; overriding the theme maps Marble's
-- ROLES onto Kanagawa's roles, one to one, which is the same discipline the
-- rest of the rice follows — components speak roles, never palette entries.
-- `dragon` and `lotus` are disjoint key sets, so both modes are declared here
-- and Kanagawa picks by 'background'.
--
-- The `syn` block below is the SUBSTRATE, not the design. The design lives in
-- lua/marble_syntax.lua — cool structure, warm data, ink for everything else —
-- and is painted over the top on every ColorScheme. This block exists so that
-- the several hundred groups marble_syntax does not name explicitly (vim
-- script, older filetypes, plugin-defined links) still land in the same
-- families instead of keeping Kanagawa's original assignments. The two are
-- fed from the same `tones()` call, so they cannot drift.
--
-- Diff grounds are deliberately left to Kanagawa: Marble has no diff surfaces
-- of its own, and Kanagawa's are already mode-appropriate on both sides.

local marble = require("marble")
local syntax = require("marble_syntax")

--- Marble's roles and palette for one mode, in the shape Kanagawa's
--- `colors.theme` expects.
local function theme_for(mode)
	local r = marble.roles(mode)
	local p = marble.palette(mode)
	local a = marble.ansi(mode)
	if not (r and p and a) then return nil end

	local t = syntax.tones(r, mode)

	return {
		ui = {
			fg = r.fg,
			fg_dim = r.fg_dim,
			fg_reverse = p.slate,

			bg_dim = p.bg_dim,
			bg_gutter = "none", -- no gutter tint; the sign column sits on the page
			bg_m3 = p.shadow,
			bg_m2 = p.bg_dim,
			bg_m1 = p.bg_dim,
			bg = p.bg,
			bg_p1 = p.bg_raised,
			bg_p2 = p.bg_shade,

			special = t.esc,
			nontext = r.edge_dim,
			whitespace = r.edge_dim,
			bg_visual = p.slate,
			bg_search = p.slate,

			pmenu = {
				fg = r.fg,
				bg = p.bg_float,
				bg_sel = p.bg_sunk,
				bg_sbar = p.bg_float,
				bg_thumb = r.edge,
			},
			float = {
				fg = r.fg,
				bg = p.bg_float,
				fg_border = r.edge,
				bg_border = p.bg_float,
			},
		},

		-- Cool = structure, warm = data, ink = everything else. See
		-- lua/marble_syntax.lua for the reasoning behind each line.
		syn = {
			-- structure
			keyword = t.kw,
			statement = t.kw,
			preproc = t.kw,
			fun = t.fn,
			type = t.ty,
			special1 = t.kw, -- Kanagawa's "structural special": module paths
			-- data
			string = t.str,
			number = t.lit,
			constant = t.lit,
			regex = t.esc,
			special2 = t.esc, -- escapes and interpolation seams
			special3 = t.lit,
			-- ink
			identifier = t.ink, -- was the loudest thing on screen; it is now ink
			variable = "none",
			parameter = t.ink,
			operator = t.op,
			punct = t.punct,
			comment = t.mute,
			deprecated = t.mute,
		},

		diag = {
			error = r.red,
			warning = r.amber,
			info = r.primary,
			hint = r.teal,
			ok = r.green,
		},

		vcs = {
			added = r.green,
			removed = r.red,
			changed = r.amber,
		},

		-- The terminal band Neovim hands to :terminal — the same sixteen colours
		-- Ghostty is showing outside it, so a shell in a split matches a shell in
		-- a window.
		term = {
			a.black, a.red, a.green, a.yellow,
			a.blue, a.magenta, a.cyan, a.white,
			a.bright_black, a.bright_red, a.bright_green, a.bright_yellow,
			a.bright_blue, a.bright_magenta, a.bright_cyan, a.bright_white,
			r.terracotta_dim, r.terracotta_strong,
		},
	}
end

local M = {}

--- Hand Kanagawa a freshly resolved theme and re-issue the colourscheme.
--- Called at startup, and again by `:MarbleSyn` — the knobs feed the substrate
--- above as well as marble_syntax's own map, so a knob change has to rebuild
--- both halves rather than just repaint.
function M.rebuild()
	local themes = {}
	for _, m in ipairs({ "light", "dark" }) do
		local t = theme_for(m)
		if t then themes[m == "light" and "lotus" or "dragon"] = t end
	end

	require("kanagawa").setup({
		compile = false, -- a rebuilt palette must land without a :KanagawaCompile
		undercurl = true,
		-- Decoration is rationed: italic marks prose and borrowed names, bold
		-- marks a declaration. Both are set per-group in marble_syntax; these
		-- are the defaults for everything it does not name.
		commentStyle = { italic = syntax.opts.comment_italic },
		functionStyle = { bold = syntax.opts.fn_bold },
		keywordStyle = { italic = syntax.opts.keyword_italic },
		statementStyle = { bold = false },
		typeStyle = {},
		transparent = true, -- the terminal's ground shows through, and it switches too
		dimInactive = false,
		terminalColors = true,
		background = { dark = "dragon", light = "lotus" },
		colors = { theme = themes },
	})

	marble.apply()
end

M.rebuild()

return M
