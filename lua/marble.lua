-- Marble in Neovim.
--
-- The palette itself is generated (~/.config/theme/out/marble.lua, built from
-- marble.json by ~/.config/theme/build.mjs) and carries BOTH modes, so a
-- running Neovim can switch without touching the disk again — only the one
-- line naming the live mode is re-read.
--
--   local marble = require("marble")
--   local c = marble.roles()            -- roles for the live mode
--   c.primary, c.surface, c.fg_dim      -- the same names eww and rofi use
--
-- The switcher calls MarbleReload() over each instance's RPC socket. Anything
-- that needs to recolour should listen for ColorScheme rather than reaching
-- for the mode itself — apply() sets the colorscheme, so ColorScheme fires
-- once per switch and covers both the switch and a manual :colorscheme.

local M = {}

local SRC = vim.fn.expand("~/.config/theme/out/marble.lua")
local generated
local warned = false

--- The generated table, loaded once. nil (with one warning) if the rice has
--- not been built — every consumer below degrades to stock Kanagawa rather
--- than to a broken colourscheme.
local function load()
  if generated ~= nil then return generated end
  local ok, t = pcall(dofile, SRC)
  if ok and type(t) == "table" then
    generated = t
    return t
  end
  if not warned then
    warned = true
    vim.schedule(function()
      vim.notify("marble: cannot load " .. SRC .. " — run `theme build`", vim.log.levels.WARN)
    end)
  end
  return nil
end

--- The mode the *system* is in, read from the state the switcher publishes.
--- This is the input to apply(); it is not what the editor is currently
--- showing, which is what everything else wants.
--- @return "light"|"dark"
function M.system_mode()
  local g = load()
  if g then return g.mode() end
  return vim.o.background == "light" and "light" or "dark"
end

--- The mode the editor is actually rendering. apply() sets 'background', so
--- this tracks it — which keeps `:Marble light` on a dark system coherent
--- instead of drawing Lotus with Dragon's accents.
--- @return "light"|"dark"
function M.mode()
  return vim.o.background == "light" and "light" or "dark"
end

--- The semantic layer for one mode — the same role names the rest of the rice
--- reads, so `roles().primary` here is the eww bar's `@base09`.
--- @return table|nil
function M.roles(mode)
  local g = load()
  return g and g.roles[mode or M.mode()] or nil
end

--- Marble's own palette names, for reaching past the roles.
--- @return table|nil
function M.palette(mode)
  local g = load()
  return g and g.palette[mode or M.mode()] or nil
end

--- The sixteen-colour terminal band.
--- @return table|nil
function M.ansi(mode)
  local g = load()
  return g and g.ansi[mode or M.mode()] or nil
end

--- Set 'background' and the colourscheme for a mode. Everything else in the
--- config hangs off the ColorScheme event this fires.
function M.apply(mode)
  mode = mode or M.system_mode()
  local changed = vim.o.background ~= mode
  vim.o.background = mode
  -- Re-issue the colourscheme even when the mode did not change: it is also
  -- how a rebuilt palette reaches a Neovim that was already running.
  local ok, err = pcall(vim.cmd.colorscheme, "kanagawa")
  if not ok then vim.notify("marble: " .. tostring(err), vim.log.levels.WARN) end
  return changed
end

--- Re-read the mode and apply it. Called by ~/.config/theme/theme over RPC:
--- --remote-expr evaluates this without disturbing the current mode or the
--- unnamed register the way --remote-send would.
vim.cmd([[
function! MarbleReload() abort
  lua require("marble").apply()
  return ''
endfunction
]])

vim.api.nvim_create_user_command("Marble", function(a)
  local arg = a.args ~= "" and a.args or nil
  if arg and arg ~= "light" and arg ~= "dark" then
    return vim.notify("Marble takes light, dark, or nothing", vim.log.levels.ERROR)
  end
  M.apply(arg)
  vim.notify("marble " .. M.mode())
end, {
  nargs = "?",
  complete = function() return { "light", "dark" } end,
  desc = "Apply a Marble mode (no argument: re-read the system mode)",
})

return M
