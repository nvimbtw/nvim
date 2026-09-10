-- Marble — the syntax layer.
--
-- One idea, applied everywhere: **cool hues are structure, warm hues are data,
-- and everything else is ink.**
--
--   cool   keywords (violet), functions (blue), types (teal)
--          — the shape of the program: what is being declared and called.
--   warm   strings (green), literals (terracotta), escapes (rust/amber)
--          — the values flowing through that shape.
--   ink    variables, fields, operators, punctuation
--          — the connective tissue, in fg / fg_dim / muted.
--
-- Roughly two thirds of any screen is ink, which is the whole point: colour
-- means something because most of the page does not have any. Within each
-- family the *same* hue carries the whole concept and intensity does the rest
-- — a declared function is bold blue, a called one is plain blue, so `open`
-- and `open()` are the same colour and still tell you apart.
--
-- Decoration is rationed the same way:
--   bold           a name is being BORN here (declaration), or it is a
--                  constant — the two things you scan a file looking for
--   italic         prose, or a name that arrived from outside this scope:
--                  comments, parameters, `self`, macros, attributes
--   undercurl      reserved, always and only, for diagnostics. A squiggle in
--                  this colourscheme always means something is wrong.
--   strikethrough  deprecated
--
-- The italic budget is deliberately small, and it is the setting most worth
-- understanding. Neovim MERGES the attributes of overlapping highlights: a
-- token painted `@type.builtin` by treesitter and `@lsp.type.namespace` by the
-- language server takes its colour from the server and its italic from either
-- one. So italic compounds — mark modules, builtin types and library calls and
-- a Rust file comes out two thirds slanted, at which point the slant has
-- stopped distinguishing anything. Italic is spent on comments, parameters and
-- macros, and nothing else by default; `borrowed_italic` puts modules and
-- builtin types back if you want them.
--
-- The same merge is why bold has to be RATIONED AT THE SOURCE rather than
-- overridden: `bold = false` on a higher-priority group does not turn a
-- lower-priority group's bold off, because Neovim reads it as "unset", not as
-- "off". A decoration can only be prevented by not asking for it in the first
-- place — which is why `@constant` below is plain, and bold is left to the
-- groups a language server actually confirms.
--
-- Everything reads roles from require("marble"), so it is written once and
-- comes out right in both modes.
--
-- ## Tweaking it
--
-- The knobs in M.opts below are live:
--
--   :MarbleSyn                 list the knobs and their values
--   :MarbleSyn string_hue yellow
--   :MarbleSyn reset
--
-- Each one re-applies immediately, so a variation is one command and a look,
-- not an edit and a restart. Set them permanently by editing M.opts.

local marble = require("marble")

local M = {}

--- The knobs. Every one of these changes the look without changing the idea.
M.defaults = {
	--- Module paths (`std::`, `io::`) and, because rust-analyzer reports them
	--- as namespaces too, primitive types (`u32`, `usize`, `str`).
	---   "dim"  they recede to ink, and teal is left to mean "a type someone
	---          named" — which is what stops a Rust file reading as teal soup
	---   "type" one teal type-world, paths and primitives included
	---   "mute" they recede all the way to the comment tone
	module_tone = "dim",

	--- Modules, namespaces and builtin types lean. Off by default: in a
	--- language where most names come from a library — Rust especially —
	--- this alone slants a third of the screen, and italic stops meaning
	--- anything. See the note on the italic budget at the top of the file.
	borrowed_italic = false,

	--- Strings: "green" is the calm olive/sage, "yellow" the warmer sand/gold,
	--- "teal_dim" pulls strings out of the warm family entirely.
	string_hue = "green",

	--- Numbers, booleans, chars, named constants.
	literal_hue = "terracotta", -- terracotta | yellow | pink | clay

	--- Struct fields, object keys, properties. "warm" tints them on the
	--- argument that a field IS data — which also makes `r->head` read
	--- differently from a local `r` at a glance. "dim" is the quieter option
	--- but barely registers on the light ground, where fg and fg_dim are four
	--- percent apart; "ink" gives the distinction up entirely.
	field_tone = "warm", -- warm | dim | ink

	--- Operators. "dim" lets them recede, "muted" almost vanishes them,
	--- "keyword" treats them as the syntax they are.
	operator_tone = "dim", -- dim | muted | keyword

	--- Delimiters and brackets.
	punct_tone = "muted", -- muted | edge | dim

	keyword_italic = true, -- keywords lean
	fn_bold = true, -- declared functions are bold
	param_italic = true, -- parameters lean
	comment_italic = true,
	type_italic_builtin = false, -- i32, str, number, size_t lean
	deprecated_strike = true,
	unsafe_warn = true, -- rust `unsafe` bodies pick up the danger hue
}

M.opts = vim.deepcopy(M.defaults)

--- Resolve the knobs into concrete colours for the live mode.
--- Some roles genuinely want a different palette entry per mode — green on
--- paper needs the deeper olive to hold its contrast, green on the dark ground
--- needs the lighter sage — so this is the one place that branches on mode.
function M.tones(c, mode)
	local light = mode == "light"
	local o = M.opts

	local strings = {
		green = light and c.green_strong or c.green,
		yellow = c.yellow,
		teal_dim = light and c.teal or c.mint,
	}
	local literals = {
		terracotta = c.terracotta,
		yellow = c.yellow,
		pink = c.pink,
		clay = c.clay,
	}
	local fields = {
		warm = c.clay, -- brown on paper, tan on the dark ground
		dim = c.fg_dim,
		ink = c.fg,
	}
	local operators = {
		dim = c.fg_dim,
		muted = c.muted,
		keyword = c.violet_strong,
	}
	local modules = {
		dim = c.fg_dim,
		type = c.teal,
		mute = c.muted,
	}
	local puncts = {
		muted = c.muted,
		edge = c.edge,
		dim = c.fg_dim,
	}

	return {
		ink = c.fg,
		dim = c.fg_dim,
		mute = c.muted,
		faint = c.edge_dim,

		kw = c.violet_strong, -- keywords, control flow, self
		fn = c.primary, -- functions, methods, macros
		ty = c.teal, -- types, constructors, modules

		str = strings[o.string_hue] or strings.green,
		lit = literals[o.literal_hue] or literals.terracotta,
		esc = c.terracotta_strong, -- escapes, interpolation seams, regex
		danger = c.red,

		mod = modules[o.module_tone] or modules.dim,
		field = fields[o.field_tone] or fields.warm,
		op = operators[o.operator_tone] or operators.dim,
		punct = puncts[o.punct_tone] or puncts.muted,
	}
end

--- The whole capture map, as data.
--- @return table<string, table>
local function spec(c, t)
	local o = M.opts
	local kw_i = o.keyword_italic or nil
	local fn_b = o.fn_bold or nil
	local par_i = o.param_italic or nil
	local brw = o.borrowed_italic or nil

	local g = {
		-- ── structure: keywords ──────────────────────────────────────────
		-- One hue for every word the language reserves, leaning, so control
		-- flow reads as a single texture rather than five different accents.
		["@keyword"] = { fg = t.kw, italic = kw_i },
		["@keyword.function"] = { fg = t.kw, italic = kw_i },
		["@keyword.operator"] = { fg = t.kw, italic = kw_i },
		["@keyword.return"] = { fg = t.kw, italic = kw_i },
		["@keyword.conditional"] = { fg = t.kw, italic = kw_i },
		["@keyword.conditional.ternary"] = { fg = t.op },
		["@keyword.repeat"] = { fg = t.kw, italic = kw_i },
		["@keyword.exception"] = { fg = t.kw, italic = kw_i },
		["@keyword.coroutine"] = { fg = t.kw, italic = kw_i },
		["@keyword.modifier"] = { fg = t.kw, italic = kw_i },
		["@keyword.type"] = { fg = t.kw, italic = kw_i },
		["@keyword.debug"] = { fg = t.kw, italic = kw_i },
		["@keyword.import"] = { fg = t.kw, italic = kw_i },
		["@keyword.directive"] = { fg = t.kw, italic = kw_i },
		["@keyword.directive.define"] = { fg = t.kw, italic = kw_i },
		["@conditional"] = { fg = t.kw, italic = kw_i },
		["@repeat"] = { fg = t.kw, italic = kw_i },
		["@exception"] = { fg = t.kw, italic = kw_i },
		["@include"] = { fg = t.kw, italic = kw_i },
		["@label"] = { fg = t.kw, italic = kw_i },
		["Keyword"] = { fg = t.kw, italic = kw_i },
		["Statement"] = { fg = t.kw, italic = kw_i },
		["Conditional"] = { fg = t.kw, italic = kw_i },
		["Repeat"] = { fg = t.kw, italic = kw_i },
		["Exception"] = { fg = t.kw, italic = kw_i },
		["PreProc"] = { fg = t.kw, italic = kw_i },
		["Include"] = { fg = t.kw, italic = kw_i },
		["Define"] = { fg = t.kw, italic = kw_i },
		["Macro"] = { fg = t.fn, italic = true },
		["StorageClass"] = { fg = t.kw, italic = kw_i },
		["Structure"] = { fg = t.kw, italic = kw_i },

		-- ── structure: functions ─────────────────────────────────────────
		-- Blue for anything callable. Bold means the name is declared here.
		["@function"] = { fg = t.fn, bold = fn_b },
		["@function.method"] = { fg = t.fn, bold = fn_b },
		["@function.call"] = { fg = t.fn },
		["@function.method.call"] = { fg = t.fn },
		["@function.builtin"] = { fg = t.fn, italic = true },
		["@function.macro"] = { fg = t.fn, italic = true },
		["@constructor"] = { fg = t.ty },
		["Function"] = { fg = t.fn, bold = fn_b },
		["Identifier"] = { fg = t.ink },

		-- ── structure: types ─────────────────────────────────────────────
		-- Teal is the type world, and modules are part of it: `std::io` and
		-- `io::Error` come out one family, leaning where they are a path.
		["@type"] = { fg = t.ty },
		["@type.builtin"] = { fg = t.mod, italic = o.type_italic_builtin or nil },
		["@type.definition"] = { fg = t.ty, bold = true },
		["@type.qualifier"] = { fg = t.kw, italic = kw_i },
		["@module"] = { fg = t.mod, italic = brw },
		["@module.builtin"] = { fg = t.mod, italic = brw },
		["@namespace"] = { fg = t.mod, italic = brw },
		["Type"] = { fg = t.ty },
		["Typedef"] = { fg = t.ty, bold = true },

		-- Attributes and decorators are metadata about code, not code, so
		-- they recede to the comment tone rather than taking an accent.
		["@attribute"] = { fg = t.mute, italic = true },
		["@attribute.builtin"] = { fg = t.mute, italic = true },

		-- ── data: strings ────────────────────────────────────────────────
		["@string"] = { fg = t.str },
		["@string.documentation"] = { fg = t.str, italic = true },
		["@string.escape"] = { fg = t.esc },
		["@string.special"] = { fg = t.esc },
		["@string.special.path"] = { fg = t.str, italic = true },
		["@string.special.url"] = { fg = t.str, italic = true },
		["@string.special.symbol"] = { fg = t.lit },
		["@string.regexp"] = { fg = t.esc },
		["@character"] = { fg = t.str },
		["@character.special"] = { fg = t.esc },
		["String"] = { fg = t.str },
		["Character"] = { fg = t.str },
		["SpecialChar"] = { fg = t.esc },

		-- ── data: literals ───────────────────────────────────────────────
		-- One hue for every value written down in the source. Bold marks the
		-- ones that were given a name; italic the ones the language reserved.
		["@number"] = { fg = t.lit },
		["@number.float"] = { fg = t.lit },
		["@boolean"] = { fg = t.lit },
		-- Not bold, deliberately. Several treesitter queries guess a constant
		-- from spelling alone — Lua calls any single capital `@constant`, so
		-- a module table named `M` would go bold on every line, and
		-- TypeScript does the same to `FC`. Bold here is reserved for the
		-- ones a language server actually confirms, below; the warm hue is
		-- already carrying "this is a value".
		["@constant"] = { fg = t.lit },
		["@constant.builtin"] = { fg = t.lit },
		["@constant.macro"] = { fg = t.lit },
		["Number"] = { fg = t.lit },
		["Float"] = { fg = t.lit },
		["Boolean"] = { fg = t.lit },
		["Constant"] = { fg = t.lit },

		-- ── ink: names ───────────────────────────────────────────────────
		-- The bulk of any file. Plain ink; the only signal here is weight.
		["@variable"] = { fg = t.ink },
		["@variable.parameter"] = { fg = t.ink, italic = par_i },
		["@variable.parameter.builtin"] = { fg = t.ink, italic = par_i },
		["@variable.member"] = { fg = t.field },
		["@property"] = { fg = t.field },
		["@field"] = { fg = t.field },
		-- `self`, `this` are parameters the language declared for you.
		["@variable.builtin"] = { fg = t.ink, italic = true },

		-- ── ink: the connective tissue ───────────────────────────────────
		["@operator"] = { fg = t.op },
		["Operator"] = { fg = t.op },
		["Delimiter"] = { fg = t.punct },
		["@punctuation.delimiter"] = { fg = t.punct },
		["@punctuation.bracket"] = { fg = t.punct },
		-- The one loud punctuation: `${...}` and `{}` are a seam back INTO
		-- code from inside a string, and want to be findable there.
		["@punctuation.special"] = { fg = t.esc },

		-- ── comments ─────────────────────────────────────────────────────
		["@comment"] = { fg = t.mute, italic = o.comment_italic or nil },
		["@comment.documentation"] = { fg = t.mute, italic = o.comment_italic or nil },
		["Comment"] = { fg = t.mute, italic = o.comment_italic or nil },
		["SpecialComment"] = { fg = t.mute, italic = o.comment_italic or nil },

		-- ── tags (JSX, HTML, Vue) ────────────────────────────────────────
		-- A tag is structure and an attribute is a parameter, so they take
		-- the same treatment their code equivalents do.
		["@tag"] = { fg = t.kw },
		["@tag.builtin"] = { fg = t.kw, italic = true },
		["@tag.attribute"] = { fg = t.ink, italic = par_i },
		["@tag.delimiter"] = { fg = t.punct },

		-- ── markup (markdown, help, docstrings) ──────────────────────────
		-- Headings step down through the three structural hues, so nesting
		-- is legible without six shades of the same colour.
		["@markup.heading"] = { fg = t.fn, bold = true },
		["@markup.heading.1"] = { fg = t.fn, bold = true },
		["@markup.heading.2"] = { fg = t.ty, bold = true },
		["@markup.heading.3"] = { fg = t.kw, bold = true },
		["@markup.heading.4"] = { fg = t.ink, bold = true },
		["@markup.heading.5"] = { fg = t.dim, bold = true },
		["@markup.heading.6"] = { fg = t.dim },
		["@markup.strong"] = { fg = t.ink, bold = true },
		["@markup.italic"] = { fg = t.ink, italic = true },
		["@markup.strikethrough"] = { fg = t.mute, strikethrough = true },
		["@markup.underline"] = { underline = true },
		["@markup.raw"] = { fg = t.str },
		["@markup.raw.block"] = { fg = t.str },
		["@markup.quote"] = { fg = t.mute, italic = true },
		["@markup.math"] = { fg = t.esc },
		["@markup.list"] = { fg = t.kw },
		["@markup.list.checked"] = { fg = t.str },
		["@markup.list.unchecked"] = { fg = t.mute },
		["@markup.link"] = { fg = t.fn },
		["@markup.link.label"] = { fg = t.fn },
		["@markup.link.url"] = { fg = t.mute, italic = true },

		-- ── diff ─────────────────────────────────────────────────────────
		["@diff.plus"] = { fg = c.green },
		["@diff.minus"] = { fg = c.red },
		["@diff.delta"] = { fg = c.amber },

		-- ── misc vim groups the above does not reach ─────────────────────
		["Special"] = { fg = t.esc },
		["Todo"] = { fg = t.lit, bold = true },
		["Error"] = { fg = c.red },
		["MatchParen"] = { fg = t.lit, bold = true },
		["NonText"] = { fg = t.faint },
		["Whitespace"] = { fg = t.faint },
	}

	-- ── LSP semantic tokens ──────────────────────────────────────────────
	-- These land ON TOP of treesitter, so anything left unmapped quietly
	-- undoes the map above the moment a language server attaches. They are
	-- pointed back at the same three families rather than given a look of
	-- their own.
	local lsp = {
		["@lsp.type.keyword"] = { fg = t.kw, italic = kw_i },
		["@lsp.type.lifetime"] = { fg = t.kw, italic = true },
		["@lsp.type.label"] = { fg = t.kw, italic = true },
		-- `self` is a parameter that the language declared for you, so it gets
		-- the parameter treatment rather than a keyword accent. `Self` is a
		-- type and goes with the types.
		["@lsp.type.selfKeyword"] = { fg = t.ink, italic = par_i },
		["@lsp.type.selfTypeKeyword"] = { fg = t.ty },

		["@lsp.type.function"] = { fg = t.fn },
		["@lsp.type.method"] = { fg = t.fn },
		["@lsp.type.macro"] = { fg = t.fn, italic = true },
		["@lsp.typemod.function.declaration"] = { fg = t.fn, bold = fn_b },
		["@lsp.typemod.method.declaration"] = { fg = t.fn, bold = fn_b },
		-- NOT italic, whatever `borrowed_italic` says: in Rust essentially
		-- every call is a defaultLibrary call, so this one modifier slants
		-- more of the screen than everything else combined.
		["@lsp.typemod.function.defaultLibrary"] = { fg = t.fn },
		["@lsp.typemod.method.defaultLibrary"] = { fg = t.fn },

		["@lsp.type.type"] = { fg = t.ty },
		["@lsp.type.class"] = { fg = t.ty },
		["@lsp.type.struct"] = { fg = t.ty },
		["@lsp.type.enum"] = { fg = t.ty },
		["@lsp.type.interface"] = { fg = t.ty },
		["@lsp.type.union"] = { fg = t.ty },
		["@lsp.type.typeAlias"] = { fg = t.ty, bold = true },
		["@lsp.type.typeParameter"] = { fg = t.ty, italic = brw },
		["@lsp.type.builtinType"] = { fg = t.mod, italic = o.type_italic_builtin or nil },
		["@lsp.type.namespace"] = { fg = t.mod, italic = brw },

		["@lsp.type.variable"] = { fg = t.ink },
		["@lsp.type.property"] = { fg = t.field },

		-- Parameters lean where they are DECLARED and nowhere else. Rust
		-- gets this for free (a parameter's uses come back as `const`), but
		-- TypeScript and Lua report every use as a parameter, and a
		-- destructured React props object then slants half the component.
		["@lsp.type.parameter"] = { fg = t.ink },
		["@lsp.typemod.parameter.declaration"] = { fg = t.ink, italic = par_i },

		-- A global is not a constant. `vim` in a Neovim config is on nearly
		-- every line; painting it like MAX_RETRIES buries the real ones.
		["@lsp.typemod.variable.global"] = { fg = t.ink },
		-- `console`, `window`, `process`: globals the runtime provides, not
		-- fields of anything. TypeScript reports them as variables with the
		-- defaultLibrary modifier, which would otherwise inherit the field
		-- tint from the property rules above.
		["@lsp.typemod.variable.defaultLibrary"] = { fg = t.ink },
		["@lsp.mod.global"] = {},
		["@lsp.mod.declaration"] = {},

		["@lsp.type.enumMember"] = { fg = t.lit, bold = true },
		["@lsp.typemod.variable.constant"] = { fg = t.lit, bold = true },
		["@lsp.typemod.variable.static"] = { fg = t.lit, bold = true },

		["@lsp.type.string"] = { fg = t.str },
		["@lsp.type.number"] = { fg = t.lit },
		["@lsp.type.operator"] = { fg = t.op },
		["@lsp.type.formatSpecifier"] = { fg = t.esc },
		["@lsp.type.escapeSequence"] = { fg = t.esc },
		["@lsp.type.decorator"] = { fg = t.mute, italic = true },
		["@lsp.type.deriveHelper"] = { fg = t.mute, italic = true },
		["@lsp.type.attributeBracket"] = { fg = t.mute },

		-- Cleared on purpose. Each of these is a server painting something
		-- treesitter already paints better:
		--   comment       rust-analyzer flattens TODO/NOTE back to plain
		--   readonly      TypeScript marks every `const` readonly, which
		--                 would turn half a file into constant-orange
		--   variable.*    over-broad; the plain @variable above is the point
		-- rust-analyzer's own token types, which are not in the LSP spec and
		-- so have no default link. Left unmapped they fall through to
		-- whatever the base colourscheme happens to link them to — which is
		-- how `const` alone turned every immutable binding into a constant.
		-- `const` is two different things to rust-analyzer. Bare, it is an
		-- immutable BINDING — `let x = ...` and every later use of it, which
		-- is most identifiers in a Rust file and must stay ink. With the
		-- `declaration` modifier it is an actual `const` item, and belongs
		-- with the other values. See the LspTokenUpdate rule at the bottom
		-- of this file for the matching half of the problem.
		["@lsp.type.const"] = { fg = t.ink },
		["@lsp.typemod.const.declaration"] = { fg = t.lit, bold = true },
		["@lsp.type.static"] = { fg = t.lit, bold = true },
		["@lsp.type.constParameter"] = { fg = t.lit, bold = true },
		["@lsp.type.typeAlias"] = { fg = t.ty, bold = true },
		["@lsp.type.union"] = { fg = t.ty },
		["@lsp.type.generic"] = { fg = t.ty, italic = brw },
		["@lsp.type.character"] = { fg = t.str },
		["@lsp.type.boolean"] = { fg = t.lit },
		["@lsp.type.macroBang"] = { fg = t.fn, italic = true },
		["@lsp.type.builtinAttribute"] = { fg = t.mute, italic = true },
		["@lsp.type.toolModule"] = { fg = t.mute, italic = true },
		["@lsp.type.invalidEscapeSequence"] = { fg = t.danger },
		-- Every flavour of punctuation and operator rust-analyzer names
		-- separately, folded back into the two ink tones.
		["@lsp.type.arithmetic"] = { fg = t.op },
		["@lsp.type.bitwise"] = { fg = t.op },
		["@lsp.type.comparison"] = { fg = t.op },
		["@lsp.type.logical"] = { fg = t.op },
		["@lsp.type.brace"] = { fg = t.punct },
		["@lsp.type.bracket"] = { fg = t.punct },
		["@lsp.type.parenthesis"] = { fg = t.punct },
		["@lsp.type.angle"] = { fg = t.punct },
		["@lsp.type.comma"] = { fg = t.punct },
		["@lsp.type.colon"] = { fg = t.punct },
		["@lsp.type.semicolon"] = { fg = t.punct },
		["@lsp.type.dot"] = { fg = t.punct },

		["@lsp.type.comment"] = {},
		["@lsp.mod.readonly"] = {},
		["@lsp.typemod.variable.readonly"] = {},
		["@lsp.typemod.property.readonly"] = {},
		["@lsp.typemod.parameter.readonly"] = {},
		["@lsp.type.punctuation"] = {},
	}
	for k, v in pairs(lsp) do g[k] = v end

	if o.deprecated_strike then
		for _, s in ipairs({ "@lsp.mod.deprecated", "@lsp.typemod.function.deprecated",
			"@lsp.typemod.method.deprecated", "@lsp.typemod.variable.deprecated",
			"@markup.deprecated", "DiagnosticDeprecated" }) do
			g[s] = { fg = t.mute, strikethrough = true }
		end
	end

	if o.unsafe_warn then
		-- Rust only, and the one place a warm-red is allowed outside a
		-- diagnostic: `unsafe` is the language telling you to look twice.
		g["@lsp.mod.unsafe"] = { fg = t.danger }
		g["@lsp.typemod.function.unsafe"] = { fg = t.danger, bold = fn_b }
		g["@lsp.typemod.operator.unsafe"] = { fg = t.danger }
		g["@lsp.typemod.keyword.unsafe"] = { fg = t.danger, italic = kw_i }
	end

	return g
end

--- Paint. Idempotent; called from highlights.lua on every ColorScheme.
function M.apply()
	local c = marble.roles()
	if not c then return end
	local t = M.tones(c, marble.mode())
	for group, opts in pairs(spec(c, t)) do
		vim.api.nvim_set_hl(0, group, opts)
	end
end

-- Constants, where the language server will not say so.
--
-- Two servers lose the information in different ways. rust-analyzer reports
-- the USES of a `const` item as `struct`, so `MAX_RETRIES` comes back as a
-- type at every call site while its declaration comes back as a const — one
-- name, two colours, in the same file. TypeScript marks constants `readonly`,
-- but it marks EVERY `const` readonly, including `const visible = ...`, so
-- that modifier cannot be coloured either (it is cleared above) and a real
-- `MAX_ITEMS` arrives as an ordinary variable.
--
-- Neither has anything left in the token to go on, so this falls back to the
-- one signal that remains: the naming convention all three languages share.
-- It is a spelling heuristic, and it is fenced in tightly — only tokens the
-- server already called a variable, property or (in Rust) struct, so a type
-- named `FC` is never touched; and only names that are unambiguously
-- SCREAMING_SNAKE, which is why Lua's module-table `M` and a two-letter type
-- alias both fall through. Nothing else in the scheme guesses from spelling.
local REPAINT_AS_CONSTANT = { variable = true, property = true }

--- All caps, and either carrying an underscore or long enough that all-caps
--- is unlikely to be an initialism standing in for a type name.
local function is_screaming(name)
	if #name < 2 or not name:match("^%u[%u%d_]*$") then return false end
	return name:find("_", 1, true) ~= nil or #name >= 4
end

vim.api.nvim_create_autocmd("LspTokenUpdate", {
	group = vim.api.nvim_create_augroup("MarbleSemanticFixups", { clear = true }),
	callback = function(args)
		local token = args.data.token
		local claimable = REPAINT_AS_CONSTANT[token.type]
			or (token.type == "struct" and vim.bo[args.buf].filetype == "rust")
		if not claimable then return end

		local ok, text = pcall(vim.api.nvim_buf_get_text, args.buf,
			token.line, token.start_col, token.line, token.end_col, {})
		if not ok or not text[1] or not is_screaming(text[1]) then return end

		vim.lsp.semantic_tokens.highlight_token(
			token, args.buf, args.data.client_id, "@constant",
			{ priority = vim.hl.priorities.semantic_tokens + 1 }
		)
	end,
})

vim.api.nvim_create_user_command("MarbleSyn", function(a)
	local key, value = a.fargs[1], a.fargs[2]

	if not key then
		local lines = {}
		for k, v in vim.spairs(M.opts) do
			table.insert(lines, ("  %-20s %s"):format(k, tostring(v)))
		end
		return vim.notify("marble syntax\n" .. table.concat(lines, "\n"))
	end

	if key == "reset" then
		M.opts = vim.deepcopy(M.defaults)
	elseif M.opts[key] == nil then
		return vim.notify("MarbleSyn: no such knob: " .. key, vim.log.levels.ERROR)
	elseif type(M.defaults[key]) == "boolean" then
		M.opts[key] = value == nil and not M.opts[key]
			or (value == "true" or value == "on" or value == "1")
	else
		if not value then return vim.notify("MarbleSyn: " .. key .. " needs a value", vim.log.levels.ERROR) end
		M.opts[key] = value
	end

	-- Re-issue the colourscheme rather than just repainting: the knobs feed
	-- Kanagawa's own substrate too, and that is rebuilt on :colorscheme.
	require("configs.theme").rebuild()
	vim.notify("marble syntax " .. (key == "reset" and "reset" or (key .. " = " .. tostring(M.opts[key]))))
end, {
	nargs = "*",
	complete = function(lead, line)
		local parts = vim.split(vim.trim(line), "%s+")
		if #parts > 2 or (#parts == 2 and line:sub(-1) ~= " ") then
			local key = parts[2]
			local choices = ({
				string_hue = { "green", "yellow", "teal_dim" },
				literal_hue = { "terracotta", "yellow", "pink", "clay" },
				field_tone = { "warm", "dim", "ink" },
				module_tone = { "dim", "type", "mute" },
				operator_tone = { "dim", "muted", "keyword" },
				punct_tone = { "muted", "edge", "dim" },
			})[key] or { "true", "false" }
			return vim.tbl_filter(function(v) return v:find(parts[3] or "", 1, true) == 1 end, choices)
		end
		local keys = { "reset" }
		for k in pairs(M.defaults) do table.insert(keys, k) end
		table.sort(keys)
		return vim.tbl_filter(function(v) return v:find(parts[2] or "", 1, true) == 1 end, keys)
	end,
	desc = "Show or set a Marble syntax knob (no argument: list them)",
})

return M
