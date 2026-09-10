-- Treesitter.
--
-- nvim-treesitter's `main` branch is a parser installer and nothing else: it
-- has no `highlight`, no `auto_install` and no `custom_captures`, and it
-- silently ignores an options table shaped like the old branch's. Highlighting
-- on that branch is Neovim's own `vim.treesitter.start()`, started per buffer
-- — which is what the FileType autocommand below does.
--
-- This matters to the colourscheme specifically: with the highlighter off,
-- nothing paints `@function.call` or `@variable.member`, Vim's regex syntax
-- takes the buffer instead, and every capture Marble maps in
-- lua/marble_syntax.lua is dead weight. The palette only reaches code through
-- this file.

local ts = require("nvim-treesitter")

ts.setup({})

--- Parsers kept on disk regardless of what has been opened. Everything else
--- arrives on demand from the autocommand below, so this is only the set worth
--- paying for up front.
local ENSURE = {
	"bash", "c", "c_sharp", "cpp", "css", "diff", "html", "javascript", "jsdoc",
	"json", "lua", "luadoc", "markdown", "markdown_inline", "odin",
	"python", "query", "regex", "rust", "toml", "tsx", "typescript", "vim",
	"vimdoc", "wgsl", "yaml", "zig",
}

local cfg = require("nvim-treesitter.config")

--- Every language the plugin can actually fetch. Asking for one outside this
--- set — `jsonc`, or a filetype a plugin invented like `snacks_notif` — is not
--- an error, just a warning on startup, which is noise.
local AVAILABLE = {}
for _, lang in ipairs(cfg.get_available()) do AVAILABLE[lang] = true end

local installed = cfg.get_installed("parsers")
local missing = vim.tbl_filter(function(lang)
	return AVAILABLE[lang] and not vim.tbl_contains(installed, lang)
end, ENSURE)
if #missing > 0 then ts.install(missing) end

--- Filetypes to leave to Vim's regex syntax. Treesitter's own `markdown`
--- highlighter is fine, but a big generated file parses slowly enough to be
--- felt on every keystroke, so very large buffers opt out too.
local MAX_FILESIZE = 512 * 1024

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("MarbleTreesitter", { clear = true }),
	callback = function(ev)
		local lang = vim.treesitter.language.get_lang(ev.match)
		if not lang or not AVAILABLE[lang] then return end

		local size = vim.fn.getfsize(vim.api.nvim_buf_get_name(ev.buf))
		if size > MAX_FILESIZE then return end

		-- Install on demand, then start once the parser is actually there.
		-- `install` is a no-op for a parser already on disk, so this is also
		-- the ordinary path.
		if not vim.tbl_contains(cfg.get_installed("parsers"), lang) then
			ts.install({ lang }):await(function()
				if vim.api.nvim_buf_is_valid(ev.buf) then
					pcall(vim.treesitter.start, ev.buf, lang)
				end
			end)
			return
		end

		if not pcall(vim.treesitter.start, ev.buf, lang) then return end

		-- Hand the buffer over completely. Left on, Vim's regex syntax shows
		-- through wherever treesitter has no capture — which is how half a
		-- Rust file was still coming out in `rustFoldBraces` and friends,
		-- underneath a colourscheme that never mentions those groups.
		vim.bo[ev.buf].syntax = "off"

		vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
	end,
})
