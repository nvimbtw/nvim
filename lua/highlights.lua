-- Marble — the highlights Kanagawa does not own.
--
-- Everything here reads roles from require("marble"), so it is written once and
-- comes out right in both modes. It is also re-applied on ColorScheme, which
-- is what makes a live mode switch land: the switcher pokes MarbleReload(),
-- that re-issues :colorscheme, and this runs again against the new mode.
--
-- Syntax proper lives in lua/marble_syntax.lua; this file is the frame around
-- it — the editor's own furniture, and every plugin surface that floats over a
-- buffer.
--
-- ## The stack of grounds
--
-- The editor runs transparent, so `surface` is not painted by Neovim at all —
-- it is the terminal's ground showing through. That makes it useless as a
-- highlight: a CursorLine in `surface` is a CursorLine you cannot see. Every
-- tint below therefore steps *away* from the page, and each layer that can sit
-- on top of another gets its own step, so that a search match inside a visual
-- selection on the cursor line is still three legible things:
--
--   surface        the page          (terminal ground — never used as a tint)
--   surface_dim    (retired as the rail — see the picker block below; the
--                   terminal runs translucent now, so the rail is unpainted
--                   too and its edges do the parting)
--   surface_shade  folds, colorcolumn (one step off the page)
--   surface_sunk   selection, refs   (a second step, so it reads over the page)
--   surface_float  floats            (a lifted sheet: menus, popups, notifs)
--
-- The cursor line is deliberately absent from that stack. It is marked in the
-- number column instead ('cursorlineopt' = "number"), because a band running
-- the full width of the page is the loudest thing in an otherwise quiet
-- editor, and the number already says where the cursor is — in the accent for
-- the current mode, which is more than the band was carrying.
--
-- Anything that floats has to be opaque. A completion menu with live code
-- showing through it is the single worst thing transparency does to an editor.

local marble = require("marble")
local syntax = require("marble_syntax")

-- Cursor shapes are mode-independent; the highlight groups they name are not.
vim.opt.guicursor = {
	"n:block-CursorNormal",
	"i-ci:ver25-CursorInsert",
	"v-V:block-CursorVisual",
	"c:block-CursorCommand",
	"o:hor50",
	"t:block-blinkon0-TermCursor",
}

--- The line-number accent per editor mode — the same accents the lualine
--- badge and the eww bar use.
local function mode_colors(c)
	return {
		n = c.aqua,
		i = c.sand,
		v = c.violet,
		V = c.violet,
		c = c.green,
		no = c.sand,
	}
end

local function apply()
	local c = marble.roles()
	if not c then return end -- rice not built; leave Kanagawa's own highlights alone

	local hl = function(group, spec) vim.api.nvim_set_hl(0, group, spec) end

	-- The syntax design proper — cool structure, warm data, ink for the rest.
	-- It runs first so the UI groups below can still override anything it set.
	syntax.apply()

	-- ── the page itself ──────────────────────────────────────────────────
	hl("LineNr", { fg = c.edge_dim })
	hl("SignColumn", { bg = "NONE" })
	hl("FoldColumn", { fg = c.edge_dim, bg = "NONE" })
	hl("Folded", { fg = c.muted, bg = c.surface_shade })
	hl("ColorColumn", { bg = c.surface_shade })
	hl("Title", { fg = c.fg, bold = true })
	hl("Directory", { fg = c.primary })
	hl("EndOfBuffer", { fg = c.surface })

	-- The rule between splits. A hairline, the same weight the sidebar uses:
	-- a split is a fold in the page, not a border around a box.
	hl("WinSeparator", { fg = c.edge_dim, bg = "NONE" })
	hl("VertSplit", { fg = c.edge_dim, bg = "NONE" })

	-- ── the tints that stack ─────────────────────────────────────────────
	-- The cursor line carries no ground of its own: 'cursorlineopt' is set to
	-- "number", so the current line is marked in the number column and the
	-- text sits on the same page as every other line. This is also why the
	-- selection can afford `surface_sunk` — there is no longer a tint
	-- underneath it to be told apart from.
	hl("CursorLine", { bg = "NONE" })
	hl("CursorColumn", { bg = c.surface_shade })
	hl("Visual", { bg = c.surface_sunk })
	hl("VisualNOS", { bg = c.surface_sunk })

	-- Search is the one place a loud block is right: the current match takes
	-- the accent as a ground so it can be found from across the screen, and
	-- every other match stays a quiet tint so a busy file does not light up.
	hl("CurSearch", { fg = c.surface, bg = c.accent, bold = true })
	hl("IncSearch", { fg = c.surface, bg = c.accent, bold = true })
	hl("Search", { fg = c.accent, bg = c.surface_sunk, bold = true })
	hl("Substitute", { fg = c.surface, bg = c.red, bold = true })

	-- Cursor / mode accents
	hl("CursorYank", { bg = c.sand })
	hl("CursorNormal", { bg = c.aqua })
	hl("CursorInsert", { bg = c.sand })
	hl("CursorVisual", { bg = c.violet })
	hl("CursorCommand", { bg = c.green })
	hl("TermCursor", { bg = c.primary })

	-- ── messages ─────────────────────────────────────────────────────────
	hl("ErrorMsg", { fg = c.red })
	hl("WarningMsg", { fg = c.amber })
	hl("MoreMsg", { fg = c.primary })
	hl("Question", { fg = c.primary })
	hl("ModeMsg", { fg = c.muted })
	hl("MsgArea", { fg = c.fg })
	hl("MsgSeparator", { fg = c.edge_dim, bg = "NONE" })

	-- Agentic
	hl("AgenticStatusCompleted", { bg = c.surface_shade, fg = c.aqua })
	hl("AgenticStatusPending", { bg = c.surface_shade, fg = c.violet })
	hl("AgenticTitle", { bg = c.surface_shade, fg = c.sand, bold = true })

	-- ── the dashboard ────────────────────────────────────────────────────
	-- Set like a title page. The masthead is ink, not an accent: the only
	-- colour on the page belongs to the keys, which are the only things there
	-- that do anything.
	hl("SnacksDashboardHeader", { fg = c.fg, bold = true })
	hl("SnacksDashboardDesc", { fg = c.fg })
	hl("SnacksDashboardKey", { fg = c.primary, bold = true })
	hl("SnacksDashboardIcon", { fg = c.primary })
	hl("SnacksDashboardLabel", { fg = c.muted })
	hl("SnacksDashboardRule", { fg = c.edge_dim })
	hl("SnacksDashboardRuleStrong", { fg = c.edge_strong })
	-- Was `surface_shade` — a ground used as ink, which on paper meant a
	-- footer and a divider drawn in very nearly the page colour.
	hl("SnacksDashboardFooter", { fg = c.fg_dim })
	hl("SnacksDashboardTitle", { fg = c.fg, bold = true })
	hl("SnacksDashboardSpecial", { fg = c.primary })
	hl("SnacksDashboardDir", { fg = c.muted })
	hl("SnacksDashboardFile", { fg = c.fg })
	hl("SnacksDashboardGitBranch", { fg = c.fg_dim })
	hl("SnacksDashboardNormal", { fg = c.fg, bg = "NONE" })

	-- ── diagnostics ──────────────────────────────────────────────────────
	--
	-- These are the only groups in the whole scheme allowed to draw a squiggle,
	-- which is what makes a squiggle mean something. Severity runs red → amber
	-- → blue → teal, matching the diag block in configs/theme.lua and the
	-- signs in init.lua; a hint being teal is the one overlap with the type
	-- hue, and it never occurs in the same column as one.
	hl("DiagnosticError", { fg = c.red })
	hl("DiagnosticWarn", { fg = c.amber })
	hl("DiagnosticInfo", { fg = c.primary })
	hl("DiagnosticHint", { fg = c.teal })
	hl("DiagnosticOk", { fg = c.green })

	hl("DiagnosticVirtualTextError", { fg = c.red, bg = "none" })
	hl("DiagnosticVirtualTextWarn", { fg = c.amber, bg = "none" })
	hl("DiagnosticVirtualTextInfo", { fg = c.primary, bg = "none" })
	hl("DiagnosticVirtualTextHint", { fg = c.teal, bg = "none" })

	hl("DiagnosticUnderlineError", { undercurl = true, sp = c.red })
	hl("DiagnosticUnderlineWarn", { undercurl = true, sp = c.amber })
	hl("DiagnosticUnderlineInfo", { undercurl = true, sp = c.primary })
	hl("DiagnosticUnderlineHint", { undercurl = true, sp = c.teal })

	-- Unused code: dimmed rather than squiggled — it is not an error, it is
	-- just not doing anything.
	hl("DiagnosticUnnecessary", { fg = c.edge_dim })

	-- The symbol under the cursor, everywhere else it appears. A tint, never
	-- an underline: underlines are spoken for. `surface_sunk` rather than
	-- `surface_shade` so it still reads when the cursor line is under it.
	hl("LspReferenceText", { bg = c.surface_sunk })
	hl("LspReferenceRead", { bg = c.surface_sunk })
	hl("LspReferenceWrite", { bg = c.surface_sunk, bold = true })
	hl("LspInlayHint", { fg = c.edge_dim, bg = "NONE", italic = true })
	hl("LspSignatureActiveParameter", { fg = c.accent, bold = true })

	-- ── floats ───────────────────────────────────────────────────────────
	-- One ground and one border weight for every lifted surface. The border
	-- is `edge_strong` — the same rule Hyprland draws around the focused
	-- window, so a float inside the editor and a window on the desktop are
	-- outlined at the same weight.
	local float = { fg = c.fg, bg = c.surface_float }
	local border = { fg = c.edge_strong, bg = c.surface_float }

	hl("NormalFloat", float)
	hl("FloatBorder", border)
	hl("FloatTitle", { fg = c.fg, bg = c.surface_float, bold = true })
	hl("FloatFooter", { fg = c.muted, bg = c.surface_float })
	hl("DiagnosticNormal", float)
	hl("DiagnosticBorder", border)
	hl("WinBar", { fg = c.fg, bg = "NONE" })
	hl("WinBarNC", { fg = c.muted, bg = "NONE" })

	-- The statusline ROW, underneath lualine. lualine paints its own sections
	-- from lua/configs/lualine.lua, but it does not own the row: the base
	-- statusline highlight is what fills the gaps between sections and, under
	-- 'laststatus'=3, the whole global bar. Kanagawa sets it to `shadow`, which
	-- survived every section going transparent and read as one dark band across
	-- the bottom of a see-through window. Unpainted here, so the terminal's
	-- ground carries the statusline like it carries everything else.
	hl("StatusLine", { fg = c.fg, bg = "NONE" })
	hl("StatusLineNC", { fg = c.muted, bg = "NONE" })
	-- Lualine's transparent tab labels still inherit this row's background.
	hl("TabLine", { fg = c.muted, bg = "NONE" })
	hl("TabLineSel", { fg = c.sand, bg = "NONE", bold = true })
	hl("TabLineFill", { bg = "NONE" })
	hl("Pmenu", float)
	hl("PmenuSel", { bg = c.surface_sunk, bold = true })
	hl("PmenuSbar", { bg = c.surface_float })
	hl("PmenuThumb", { bg = c.edge })
	hl("QuickFixLine", { bg = c.surface_sunk, bold = true })

	-- ── notifications ────────────────────────────────────────────────────
	-- snacks links these to `Normal`, which under a transparent colourscheme
	-- means a toast with the buffer showing through it. They get the float
	-- ground like every other lifted surface, and the severity colour is left
	-- on the icon, title and border where it belongs.
	for level, accent in pairs({
		Info = c.primary,
		Warn = c.amber,
		Error = c.red,
		Debug = c.muted,
		Trace = c.muted,
	}) do
		hl("SnacksNotifier" .. level, float)
		hl("SnacksNotifierBorder" .. level, { fg = accent, bg = c.surface_float })
		hl("SnacksNotifierTitle" .. level, { fg = accent, bg = c.surface_float, bold = true })
		hl("SnacksNotifierFooter" .. level, { fg = c.muted, bg = c.surface_float })
		hl("SnacksNotifierIcon" .. level, { fg = accent, bg = c.surface_float })
	end
	hl("SnacksNotifierMinimal", float)
	hl("SnacksNotifierHistory", float)
	hl("SnacksNotifierHistoryTitle", { fg = c.fg, bg = c.surface_float, bold = true })
	hl("SnacksNotifierHistoryDateTime", { fg = c.muted, bg = c.surface_float })

	-- ── indent guides ────────────────────────────────────────────────────
	-- The faintest mark the palette has, and the scope guide one step up from
	-- it. They run behind every line of code in the file; anything louder is
	-- a grid drawn over the text.
	hl("SnacksIndent", { fg = c.hairline })
	hl("SnacksIndentScope", { fg = c.edge_strong })
	hl("SnacksIndentChunk", { fg = c.edge_strong })
	hl("SnacksIndentUnderline", { fg = c.edge_dim })

	-- ── blink.cmp ────────────────────────────────────────────────────────
	-- Was drawn on `surface_shade`, a different ground from every other float
	-- in the editor; it is now the same lifted sheet as the rest.
	hl("BlinkCmpMenu", float)
	hl("BlinkCmpMenuBorder", border)
	hl("BlinkCmpItem", float)
	hl("BlinkCmpItemAbbr", { fg = c.fg, bg = c.surface_float })
	hl("BlinkCmpItemAbbrMatch", { fg = c.accent, bg = c.surface_float, bold = true })
	hl("BlinkCmpItemAbbrMatchFuzzy", { fg = c.accent, bg = c.surface_float })
	hl("BlinkCmpItemKind", { fg = c.primary, bg = c.surface_float })
	hl("BlinkCmpDoc", float)
	hl("BlinkCmpDocBorder", border)
	hl("BlinkCmpDocSeparator", { fg = c.edge_dim, bg = c.surface_float })
	hl("BlinkCmpScrollBarThumb", { bg = c.edge })
	hl("BlinkCmpScrollBarGutter", { bg = c.surface_float })
	hl("BlinkCmpLabel", { fg = c.fg, bg = c.surface_float })
	hl("BlinkCmpLabelMatch", { fg = c.accent, bg = c.surface_float, bold = true })
	hl("BlinkCmpLabelDeprecated", { fg = c.muted, bg = c.surface_float, strikethrough = true })
	hl("BlinkCmpKind", { fg = c.primary, bg = c.surface_float })
	hl("BlinkCmpMenuSelection", { bg = c.surface_sunk, bold = true })

	-- ── lazy.nvim ────────────────────────────────────────────────────────
	-- lazy links its "reason" groups to Constant, Character, @field and
	-- friends, which under a scheme where warm means DATA turns the plugin
	-- list into a wall of orange: every `VeryLazy`, every `start`, every
	-- bullet. Those words are metadata about the list, not values in it, so
	-- they are flattened to one quiet tone and the accent is kept for the
	-- two things that are actually interactive — the active tab and links.
	hl("LazyNormal", float)
	hl("LazyH1", { fg = c.surface, bg = c.primary, bold = true })
	hl("LazyH2", { fg = c.fg, bold = true })
	hl("LazyButton", { fg = c.fg, bg = c.surface_sunk })
	hl("LazyButtonActive", { fg = c.surface, bg = c.primary, bold = true })
	hl("LazySpecial", { fg = c.primary })
	hl("LazyDir", { fg = c.primary })
	hl("LazyUrl", { fg = c.primary })
	hl("LazyLocal", { fg = c.teal })
	hl("LazyValue", { fg = c.fg_dim })
	hl("LazyProp", { fg = c.muted })
	hl("LazyDimmed", { fg = c.muted })
	hl("LazyComment", { fg = c.muted, italic = true })
	hl("LazyCommit", { fg = c.fg_dim })
	hl("LazyCommitIssue", { fg = c.fg_dim })
	hl("LazyCommitType", { fg = c.fg, bold = true })
	hl("LazyCommitScope", { fg = c.muted, italic = true })
	hl("LazyProgressDone", { fg = c.primary })
	hl("LazyProgressTodo", { fg = c.edge_dim })
	hl("LazyNoCond", { fg = c.amber })
	hl("LazyTaskError", { fg = c.red })
	hl("LazyTaskOutput", { fg = c.fg })
	for _, reason in ipairs({
		"Cmd", "Event", "Ft", "Import", "Keys", "Plugin", "Runtime", "Source", "Start",
	}) do
		hl("LazyReason" .. reason, { fg = c.muted })
	end

	-- ── mason.nvim ───────────────────────────────────────────────────────
	-- Mason ships its own accent and paints headings and tabs as filled
	-- blocks in it. The blocks are kept — they are how the tab bar reads —
	-- but in the rice's accents rather than Mason's.
	hl("MasonNormal", float)
	hl("MasonHeader", { fg = c.surface, bg = c.primary, bold = true })
	hl("MasonHeaderSecondary", { fg = c.surface, bg = c.accent, bold = true })
	hl("MasonHeading", { fg = c.fg, bold = true })
	hl("MasonHighlight", { fg = c.primary })
	hl("MasonHighlightBlock", { fg = c.surface, bg = c.primary })
	hl("MasonHighlightBlockBold", { fg = c.surface, bg = c.primary, bold = true })
	hl("MasonHighlightSecondary", { fg = c.accent })
	hl("MasonHighlightBlockSecondary", { fg = c.surface, bg = c.accent })
	hl("MasonHighlightBlockBoldSecondary", { fg = c.surface, bg = c.accent, bold = true })
	hl("MasonMuted", { fg = c.muted })
	hl("MasonMutedBlock", { fg = c.muted, bg = c.surface_sunk })
	hl("MasonMutedBlockBold", { fg = c.muted, bg = c.surface_sunk, bold = true })
	hl("MasonLink", { fg = c.primary, underline = true })
	hl("MasonError", { fg = c.red })
	hl("MasonWarning", { fg = c.amber })

	-- snacks explorer / picker — the sidebar.
	--
	-- This used to be a painted rail: `surface_dim` for the panel against
	-- `surface` for the content, the way Slate draws it. That was right when the
	-- terminal was opaque and the only thing behind the editor was more editor.
	-- It is wrong now — the rail is the tallest, widest surface Neovim draws, so
	-- painting it punched a solid column through an otherwise translucent
	-- window and read as a bug rather than as a panel.
	--
	-- So the rail is unpainted too, and the separation it used to get from a
	-- tint it now gets from its edges: the border rule below and the
	-- WinSeparator are the only things dividing rail from content, which is why
	-- they keep `edge_dim` rather than fading further. The cursor line is the
	-- other survivor — `surface_sunk` is opaque on purpose, because the
	-- selected row has to read against whatever the wallpaper is doing.
	hl("SnacksPicker", { fg = c.fg, bg = "NONE" })
	hl("SnacksPickerList", { fg = c.fg, bg = "NONE" })
	hl("SnacksPickerInput", { fg = c.fg, bg = "NONE" })
	hl("SnacksPickerInputSearch", { fg = c.primary, bg = "NONE" })
	hl("SnacksPickerTitle", { fg = c.primary, bg = "NONE" })
	hl("SnacksPickerPreview", { fg = c.fg, bg = "NONE" })
	-- The container the rail's parts sit in. snacks points the box's `Normal`
	-- and `NormalFloat` at these, and unset they fall through to the float
	-- ground — an opaque sheet behind a panel that is meant to be see-through.
	hl("SnacksPickerBox", { fg = c.fg, bg = "NONE" })
	hl("SnacksPickerBoxCursorLine", { bg = c.surface_sunk })
	hl("SnacksPickerListCursorLine", { bg = c.surface_sunk })
	hl("SnacksPickerInputCursorLine", { bg = "NONE" })
	hl("SnacksNormal", { fg = c.fg, bg = "NONE" })
	hl("SnacksNormalNC", { fg = c.fg, bg = "NONE" })
	hl("SnacksWinSeparator", { fg = c.edge_dim, bg = "NONE" })

	for _, part in ipairs({ "", "List", "Input", "Preview", "Box" }) do
		hl("SnacksPicker" .. part .. "Border", { fg = c.edge_dim, bg = "NONE" })
	end

	-- The rail's own typography: names read in fg, the path that carries them
	-- recedes to muted — Slate's "CONVERSATIONS" label and its timestamps.
	hl("SnacksPickerDir", { fg = c.muted, bg = "NONE" })
	hl("SnacksPickerPathHidden", { fg = c.muted, bg = "NONE" })
	hl("SnacksPickerFile", { fg = c.fg, bg = "NONE" })
	hl("SnacksPickerDirectory", { fg = c.primary, bg = "NONE" })
	hl("SnacksPickerPathIgnored", { fg = c.edge_dim, bg = "NONE" })
	hl("SnacksPickerMatch", { fg = c.accent, bold = true })
	hl("SnacksPickerCursorLine", { bg = c.surface_sunk })
	hl("SnacksPickerTree", { fg = c.edge_dim, bg = "NONE" })

	-- Git status colours follow Marble in both modes, including on filenames.
	hl("SnacksPickerGitStatus", { fg = c.primary, bg = "NONE" })
	hl("SnacksPickerGitStatusAdded", { fg = c.green, bg = "NONE" })
	hl("SnacksPickerGitStatusModified", { fg = c.amber, bg = "NONE" })
	hl("SnacksPickerGitStatusDeleted", { fg = c.red, bg = "NONE" })
	hl("SnacksPickerGitStatusRenamed", { fg = c.violet, bg = "NONE" })
	hl("SnacksPickerGitStatusCopied", { fg = c.aqua, bg = "NONE" })
	hl("SnacksPickerGitStatusUntracked", { fg = c.teal, bg = "NONE" })
	hl("SnacksPickerGitStatusIgnored", { fg = c.muted, bg = "NONE" })
	hl("SnacksPickerGitStatusUnmerged", { fg = c.red, bg = "NONE", bold = true })
	hl("SnacksPickerGitStatusStaged", { fg = c.green, bg = "NONE", bold = true })

	-- The cursor-line number tracks the editor mode; re-seed it for whatever
	-- mode we happen to be in when the palette changed under us.
	local accents = mode_colors(c)
	vim.api.nvim_set_hl(0, "CursorLineNr", { fg = accents[vim.fn.mode()] or c.fg })
end

vim.api.nvim_create_autocmd("ModeChanged", {
	group = vim.api.nvim_create_augroup("MarbleCursorLineNr", { clear = true }),
	pattern = "*",
	callback = function()
		local c = marble.roles()
		if not c then return end
		local accent = mode_colors(c)[vim.fn.mode()] or c.fg
		vim.api.nvim_set_hl(0, "CursorLineNr", { fg = accent })
	end,
})

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("MarbleHighlights", { clear = true }),
	pattern = "*",
	callback = apply,
})

apply()
