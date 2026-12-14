-- Global variables
vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.g.have_nerd_font = true

-- Tab and indentation settings
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.softtabstop = 4
vim.opt.expandtab = true

-- Other editor options
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.mouse = "a"
vim.opt.showmode = false
-- lualine carries position; the built-in ruler otherwise leaks into the
-- command line on any window that hides the statusline — the dashboard most
-- visibly, where "19,56  All" sat under an otherwise empty title page.
vim.opt.ruler = false
-- One border for every float in the editor, set once at the root so a plugin
-- that never asks for one still gets it — Lazy, among others, had none at all.
-- Plugins that insist on naming their own (mason, dap, tv, telescope,
-- lspconfig) are set to match in their own configs. See lua/marble_border.lua
-- for why these characters and not `rounded`.
local border = require("marble_border")
vim.opt.winborder = border.winborder

-- The rule between splits, in the same family: an eighth block flush against
-- the cell edge rather than `│` down the middle of it.
--
-- The junctions are the fiddly part, and they follow from where the strokes
-- sit. A separator's upright is on its cell's LEFT edge and a separator's
-- horizontal is on its cell's TOP edge, so two rules meet only when the cell
-- between them carries both — which is what `🭽` is: a full-height left bar
-- and a full-width top bar in one cell. That makes it the cross, and the two
-- T-junctions that need a stroke to continue past them:
--
--   verthoriz ┼   both rules run through            🭽
--   vertright ├   upright runs through, rule right  🭽
--   horizdown ┬   rule runs through, upright down   🭽
--
-- The other two junctions need nothing extra, because the neighbouring cell's
-- stroke already lands exactly on the shared edge: a horizontal arriving from
-- the left ends on the junction cell's left edge, which is where its upright
-- is drawn, and an upright arriving from above ends on the junction cell's
-- top edge, which is where its horizontal is drawn.
--
--   vertleft  ┤   rule arrives from the left        ▏
--   horizup   ┴   upright arrives from above        ▔
--
-- `fold` and `eob` are blanked in the same pass — a column of dots and a
-- column of tildes are the two loudest things in an otherwise empty margin.
vim.opt.fillchars:append({
	vert = border.left,
	horiz = border.top,
	verthoriz = border.topleft,
	vertright = border.topleft,
	horizdown = border.topleft,
	vertleft = border.left,
	horizup = border.top,
	fold = " ",
	eob = " ",
})
vim.schedule(function()
	vim.opt.clipboard = "unnamedplus"
end)
vim.opt.breakindent = true
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.signcolumn = "yes"
vim.opt.updatetime = 250
vim.opt.timeoutlen = 300
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.list = false
vim.opt.listchars = { tab = ">> ", trail = "·", nbsp = "␣" }
vim.opt.inccommand = "split"
vim.opt.cursorline = true
-- ...but only the number. A band across the full width of the page is the
-- loudest thing in an otherwise quiet editor, and the line number already
-- says where the cursor is — in the accent for the current mode, which is
-- more information than the band carried. See CursorLineNr in highlights.lua.
vim.opt.cursorlineopt = "number"
vim.opt.scrolloff = 10

-- Keymaps
vim.keymap.set("n", "<leader>w", "<cmd>w<cr>", { desc = "Save buffer" })
vim.keymap.set("n", "<leader>q", "<cmd>qa<cr>", { desc = "Quit all tabs and buffers" })
vim.keymap.set("n", "<leader>x", "<cmd>x<cr>", { desc = "Save & Quit" })
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })
vim.keymap.set("n", "<leader><tab>", "<C-^>", { desc = "Switch to last buffer" })
vim.keymap.set("n", "<leader>sh", "<C-w>s") -- split horizontal
vim.keymap.set("n", "<leader>sv", "<C-w>v") -- split vertical
vim.keymap.set("n", "<leader>stv", "<cmd>vsplit<bar>TvFiles<CR>")
vim.keymap.set("n", "<leader>so", "<C-w>o") -- only split
vim.keymap.set("n", "<leader>gh", "<C-w>h") -- go to left split
vim.keymap.set("n", "<leader>gj", "<C-w>j") -- go to bottom split
vim.keymap.set("n", "<leader>gk", "<C-w>k") -- go to top split
vim.keymap.set("n", "<leader>gl", "<C-w>l") -- go to right split
-- vim.keymap.set("n", "<leader>t", function()
-- 	vim.cmd("botright vsplit")
-- 	vim.cmd("terminal")
-- 	vim.cmd("startinsert")
-- end, { desc = "Open terminal in horizontal bottom split" })
-- Escape belongs to the terminal application (Codex uses it to cancel).
-- A dedicated left-hand chord avoids delaying or consuming that input.
vim.keymap.set("t", "<C-f>", "<C-\\><C-n>", { desc = "Terminal: return to Normal mode" })

vim.keymap.set("n", "<leader>tg", function()
	vim.cmd("botright vsplit")
	vim.cmd("terminal")
	local chan = vim.b.terminal_job_id
	vim.api.nvim_chan_send(chan, "gemini\n")
	vim.cmd("startinsert")
end, { desc = "Open terminal in horizontal bottom split and run a command" })

vim.api.nvim_create_autocmd("TermOpen", {
	pattern = "term://*", -- Matches all terminal buffers
	callback = function()
		vim.opt_local.number = true -- Show absolute number on current line
		vim.opt_local.relativenumber = true -- Show relative numbers on other lines
		vim.opt_local.signcolumn = "no" -- Optional: Hide signcolumn in terminal (cleaner look)
	end,
	desc = "Enable relative line numbers in terminals",
})

vim.api.nvim_create_autocmd("FileType", {
	pattern = "television",
	callback = function()
		vim.opt_local.number = false
		vim.opt_local.relativenumber = false
	end,
})

-- Toggle diagnostics
local diagnostics_active = true
vim.keymap.set("n", "<leader>td", function()
	diagnostics_active = not diagnostics_active
	if diagnostics_active then
		vim.diagnostic.enable()
	else
		vim.diagnostic.enable(false)
	end
	vim.notify("Diagnostics " .. (diagnostics_active and "enabled" or "disabled"))
end, { desc = "Toggle diagnostics" })
