-- Marble — the dashboard, and the rest of snacks.
--
-- Set like the front page of a printed thing rather than a launcher: a
-- masthead banded top and bottom by rules, a running head carrying the
-- project, one measured column of entries hung off a margin, and a colophon.
-- No ASCII art, no boxes, no icons. The only colour on the page is the accent
-- on the six keys, which are the only things there you can actually press.
--
-- Two decisions do most of the work:
--
-- **A measure, not a centre line.** Everything is left-aligned inside a fixed
-- 58-column measure which is itself centred, so the page has a margin and a
-- flush left edge instead of six differently-sized things stacked on an axis.
-- The two-column lines (wordmark/project, colophon/branch) are padded by hand
-- to that measure, which is what lets them sit flush at both ends.
--
-- **Rules that band rather than divide.** A rule directly above and below the
-- wordmark makes a masthead; a single rule before the colophon closes the
-- page. They are the same hairline the sidebar and the split separators use.
--
-- The entries are laid out by hand rather than left to `preset.keys`, because
-- snacks' own key layout puts the icon left, the description centre and the
-- key hard RIGHT against the pane edge — a table of contents with the page
-- numbers on the wrong side. Setting `text` on an item overrides the layout
-- entirely while `key` and `action` still bind.

local MEASURE = 58
local INDENT = "   " -- the entries hang off the left margin
local GAP = "    "   -- between a key and its label

--- key, label, action. Lowercase labels, to match the statusline's mode.
local ENTRIES = {
	{ "f", "search files", ":Tv files" },
	{ "g", "search text",  ":Tv text" },
	{ "l", "lazy",         ":Lazy" },
	{ "m", "mason",        ":Mason" },
	{ "v", "lazygit",      ":LazyGit" },
	{ "q", "quit",         ":qa" },
}

local function width(s) return vim.api.nvim_strwidth(s) end

--- Pad `left` out so `right` lands flush against the end of the measure.
--- Returns the spacer alone, so the two halves can carry different highlights.
local function spacer(left, right)
	return (" "):rep(math.max(1, MEASURE - width(left) - width(right)))
end

local function line(texts, padding)
	return { text = texts, align = "left", padding = padding }
end

--- Two weights. The heavy rule is the top edge of the page and only ever
--- appears once; the hairlines below it divide. Giving the masthead a heavier
--- rule above than below is the oldest trick on a printed front page, and it
--- is the whole reason the block reads as a banner rather than a box.
local function rule(padding)
	return line({ { string.rep("─", MEASURE), hl = "SnacksDashboardRule" } }, padding)
end

local function heavy_rule(padding)
	return line({ { string.rep("━", MEASURE), hl = "SnacksDashboardRuleStrong" } }, padding)
end

--- The running head: the wordmark, and the directory this session opened in.
local function masthead()
	-- Tracked out. The masthead has no size to play with in a terminal, so
	-- letterspacing is the only way to give it presence, and it is the reason
	-- this reads as a wordmark rather than as the word "neovim".
	local mark = "N  E  O  V  I  M"
	local project = vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
	if project == "" then project = vim.fn.fnamemodify(vim.fn.getcwd(), ":~") end
	return line({
		{ mark,                 hl = "SnacksDashboardHeader" },
		{ spacer(mark, project) },
		{ project,              hl = "SnacksDashboardLabel" },
	})
end

--- The colophon: what it cost to open, and the branch it opened on. Resolved
--- at render time — neither number exists when this table is built.
local function colophon()
	local ok, stats = pcall(function() return require("lazy.stats").stats() end)
	local left = ok and ("%d plugins · %dms"):format(stats.loaded, math.floor(stats.startuptime + 0.5))
		or ""

	local branch = ""
	local head = vim.fn.systemlist({ "git", "-C", vim.fn.getcwd(), "branch", "--show-current" })
	if vim.v.shell_error == 0 and head[1] and head[1] ~= "" then branch = head[1] end

	return line({
		{ left,                hl = "SnacksDashboardFooter" },
		{ spacer(left, branch) },
		{ branch,              hl = "SnacksDashboardFooter" },
	})
end

local LABEL_W = 0
for _, e in ipairs(ENTRIES) do LABEL_W = math.max(LABEL_W, width(e[2])) end

--- One entry, hung off the margin with the key in front of its label.
local function entry(e)
	local key, label, action = e[1], e[2], e[3]
	return {
		key = key,
		action = action,
		align = "left",
		text = {
			{ INDENT },
			{ key,                                        hl = "SnacksDashboardKey" },
			{ GAP },
			{ label .. (" "):rep(LABEL_W - width(label)), hl = "SnacksDashboardDesc" },
		},
	}
end

local sections = {
	heavy_rule(),
	masthead,
	rule({ 1, 0 }),
}
for _, e in ipairs(ENTRIES) do
	sections[#sections + 1] = entry(e)
end
sections[#sections].padding = { 1, 0 }
-- The colophon sits directly under its rule, mirroring the masthead's band at
-- the foot of the page.
sections[#sections + 1] = rule()
sections[#sections + 1] = colophon
-- Trailing air. snacks centres the block on the window, so blank lines at the
-- foot lift the whole page above the centre line — where a title sits.
sections[#sections + 1] = { padding = 6 }

return {
	"folke/snacks.nvim",
	priority = 1000,
	lazy = false,
	config = function(_, opts)
		require("snacks").setup(opts)
	end,
	init = function() end,
	---@type snacks.Config
	opts = {
		dashboard = {
			enabled = true,
			width = MEASURE,
			row = nil,
			col = nil,
			pane_gap = 4,
			-- No autokeys: the six entries are the whole page, and a stray
			-- letter jumping to something unlabelled is not minimal.
			autokeys = "",
			sections = sections,
		},

		picker = {
			enabled = true,
			sources = {
				explorer = {
					git_status = true,
					git_status_open = true,
					git_untracked = true,
					watch = true,
					diagnostics = true,
					diagnostics_open = true,
					formatters = {
						file = { git_status_hl = true },
						-- Git badges use the right edge; keep diagnostics beside the name.
						severity = { pos = "left", icons = true, level = false },
					},
					-- Status letters retain the change type; Marble colours mark staging.
					icons = { git = { enabled = false } },
					-- match herdr's sidebar_width = 26 (snacks default is 40)
					--
					-- The whole box is restated rather than patched, because
					-- snacks merges a partial `layout` by index and drops the
					-- preset's root `box` when it does — which fails outright
					-- with "no root box found" rather than falling back.
					layout = {
						preset = "sidebar",
						layout = {
							backdrop = false,
							position = "left",
							height = 0,
							width = 26,
							min_width = 26,
							box = "vertical",
							-- The rail is a panel, not a float, so it takes one
							-- rule down its own right edge rather than a frame —
							-- and ▕ rather than ▏, because the edge belongs to
							-- the sidebar and has to sit flush against it.
							border = require("marble_border").sides({ right = true }),
							-- The search field is part of the rail, not a box
							-- sitting inside it. The preset frames it on all
							-- four sides, which put a second rectangle inside
							-- the panel's own — three nested frames in a
							-- 26-column strip, which is what made this the
							-- messiest surface in the editor. One rule
							-- underneath is all the separation it needs.
							{
								win = "input",
								height = 1,
								border = require("marble_border").sides({ bottom = true }),
							},
							{ win = "list",    border = "none" },
							{ win = "preview", title = "{preview}", height = 0.4, border = "top" },
						},
					},
				},
			},
		},
		notifier = { enabled = true },
		indent = { enabled = true },
		explorer = {
			enabled = true,
		},
		bigfile = { enabled = false },
		input = { enabled = false },
		quickfile = { enabled = false },
		scope = { enabled = false },
		scroll = { enabled = false },
		statuscolumn = { enabled = false },
		words = { enabled = false },
	},
	keys = {
		{
			"<leader>e",
			function()
				require("workspace").go("files")
				Snacks.explorer.open()
			end,
			desc = "Browse project files",
		},
	},
}
