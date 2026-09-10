local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
	if vim.v.shell_error ~= 0 then
		error("Error cloning lazy.nvim:\n" .. out)
	end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup("plugins", {
	git = {
		url_format = "https://github.com/%s.git", -- Forces HTTPS for all GitHub clones
	},
	ui = {
		-- lazy defaults this to "none" rather than deferring to `winborder`,
		-- so it is the one float in the editor that has to be told twice.
		border = require("marble_border").win,
	},
})
