-- Marble — the editing chrome that has no business in a UI window.
--
-- Neovim's editing options are global, so any plugin that opens a scratch
-- buffer inherits the whole editing frame with it: line numbers, the sign
-- column, the cursor line, fold columns. tv.nvim is the clearest case — a
-- fuzzy finder drawing its own complete interface inside a terminal buffer,
-- with Neovim's relative line numbers counting down the left edge of it and a
-- sign column indenting the whole thing by two.
--
-- The awkward part is timing. tv.nvim sets the filetype on its buffer BEFORE
-- it opens the window, so a plain `FileType` autocommand runs while the
-- current window is still the one being replaced — setting `vim.wo` there
-- strips the chrome off the wrong window. The options have to be set against
-- whichever window the buffer actually lands in, which is what the scheduled
-- `win_findbuf` below is for.

--- Filetypes that draw their own interface and want the frame gone.
--- Buffers that are still text you read line by line — quickfix, git diffs —
--- are deliberately absent: a line number is doing real work there.
local CHROMELESS = {
	tv = true,
	snacks_dashboard = true,
	snacks_notif = true,
	snacks_notif_history = true,
	snacks_terminal = true,
	lazy = true,
	mason = true,
	checkhealth = true,
	help = true,
	man = true,
	["neo-tree"] = true,
	NvimTree = true,
	TelescopePrompt = true,
	TelescopeResults = true,
}

--- Strip the frame from every window currently showing `buf`.
local function strip(buf)
	if not vim.api.nvim_buf_is_valid(buf) then return end
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		if vim.api.nvim_win_is_valid(win) then
			local wo = vim.wo[win]
			wo.number = false
			wo.relativenumber = false
			wo.signcolumn = "no"
			wo.foldcolumn = "0"
			wo.statuscolumn = ""
			wo.cursorline = false
			wo.cursorcolumn = false
			wo.list = false
			wo.spell = false
			wo.wrap = false
		end
	end
end

--- A window showing one of these is a surface in its own right, not a hole cut
--- in the page, so it gets the float's ground rather than the terminal's — the
--- editor runs transparent, and a finder floating over live code with the code
--- showing through it is the thing that reads as broken.
local function opaque(buf)
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative ~= "" then
			vim.wo[win].winhighlight = "Normal:NormalFloat,NormalNC:NormalFloat,FloatBorder:FloatBorder"
		end
	end
end

local group = vim.api.nvim_create_augroup("MarbleChrome", { clear = true })

vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter" }, {
	group = group,
	callback = function(ev)
		if not CHROMELESS[vim.bo[ev.buf].filetype] then return end
		strip(ev.buf)
		-- ...and again once the window this buffer is headed for exists.
		vim.schedule(function()
			strip(ev.buf)
			opaque(ev.buf)
		end)
	end,
})

-- A `:terminal` is never a page of text either, whoever opened it.
vim.api.nvim_create_autocmd("TermOpen", {
	group = group,
	callback = function(ev) strip(ev.buf) end,
})
