-- Marble — one border, everywhere.
--
-- Box-drawing characters differ in *where inside the character cell* the line
-- is painted, and that is what makes a frame either hug its window or float
-- inside it:
--
--   ─ │ ┌ ┐    "centre": the stroke runs down the middle of the cell, so
--              there is half a cell of dead space between the line and the
--              content on every side. This is what `single` and `rounded`
--              are, and it is why Mason looked like a box drawn near a
--              window rather than around one.
--
--   ▔ ▁ ▏ ▕    "outer": one-eighth blocks, painted hard against the cell's
--              own edge, so the frame lands flush on the window rectangle.
--
-- Everything in the editor uses the outer set. Each side takes the eighth
-- block that sits on *its* edge — ▏ on the left, ▕ on the right, ▔ on top,
-- ▁ underneath — which is the whole trick: a border character is only flush
-- if it is the one that matches the side it is drawn on. Put ▏ on a right
-- edge and the rule floats a cell away from the content again.
--
-- ## The corners
--
-- A corner has to be a real L join — the horizontal running to the end and
-- turning down into the upright — and not two strokes that miss each other.
-- One cell holds one character, so no combination of ▔ ▁ ▏ ▕ can do it: give
-- the corner the upright and the top rule starts a cell in from it, give it
-- the horizontal and the upright starts a row below. Both leave a notch.
--
-- The join comes from a second block instead. Unicode's *Symbols for Legacy
-- Computing* carries one-eighth blocks with the corner already in them:
--
--   🭽  U+1FB7D  LEFT AND UPPER ONE EIGHTH BLOCK    top-left
--   🭾  U+1FB7E  RIGHT AND UPPER ONE EIGHTH BLOCK   top-right
--   🭿  U+1FB7F  RIGHT AND LOWER ONE EIGHTH BLOCK   bottom-right
--   🭼  U+1FB7C  LEFT AND LOWER ONE EIGHTH BLOCK    bottom-left
--
-- Each is exactly the two eighth-blocks of its corner, drawn in one cell, at
-- the same offsets — so ▔ meets 🭾 meets ▕ with nothing between them. They are
-- above the BMP, which is fine for a border character, and Ghostty draws the
-- whole 1FB00 block procedurally rather than from the font.
--
-- ## The one thing this set cannot fix
--
-- ▔ is an eighth of the cell's HEIGHT and ▏ an eighth of its WIDTH, and a
-- terminal cell is about twice as tall as it is wide — so the horizontals come
-- out around 1.5× the weight of the uprights (measured: ~5.7px against
-- ~3.8px). There is no thinner horizontal block in Unicode and no right-hand
-- quarter block to thicken the uprights with, so an even-weight flush frame is
-- not constructible. Box drawing (─ │) has even weight and perfect joins, and
-- pays for it by sitting in the middle of the cell. The mismatch is the price
-- of flush; the corners closing is what keeps it reading as a frame.

local M = {}

M.top = "▔"
M.bottom = "▁"
M.left = "▏"
M.right = "▕"

M.topleft = "🭽"
M.topright = "🭾"
M.botright = "🭿"
M.botleft = "🭼"

--- Neovim's `nvim_open_win` order: topleft, top, topright, right, botright,
--- bottom, botleft, left.
M.win = { M.topleft, M.top, M.topright, M.right, M.botright, M.bottom, M.botleft, M.left }

--- The same set as a `'winborder'` value, which takes eight comma-separated
--- characters. Setting it there is what gives a border to every float whose
--- plugin never thought to offer the option.
M.winborder = table.concat(M.win, ",")

--- Telescope orders its `borderchars` differently: top, right, bottom, left,
--- then the four corners clockwise from top-left.
M.telescope = { M.top, M.right, M.bottom, M.left, M.topleft, M.topright, M.botright, M.botleft }

--- A frame with only some sides. `M.sides({ right = true })` is the rule down
--- the edge of a sidebar; the absent sides are empty strings, which Neovim
--- reads as "draw nothing here" without collapsing the window's geometry.
---
--- A corner slot is filled ONLY when both of its sides are drawn, and this is
--- load-bearing rather than tidiness. snacks measures how many rows and
--- columns a border costs with overlapping ranges that include the corners:
---
---   right = size(3, 5)                    -- topright, right, botright
---   left  = max(size(7, 8), size(1, 1))   -- botleft, left, topleft
---
--- so carrying a side's own character into its corner slots tells snacks that
--- the two *perpendicular* sides have borders too. A rule down the right edge
--- then reserves a blank row above and below the panel, and a rule under a
--- search field insets it by a column on each side. Leaving the corners empty
--- is what keeps a single-sided rule costing one line in one direction.
--- @param want table<"top"|"bottom"|"left"|"right", boolean>
function M.sides(want)
	local t = want.top and M.top or ""
	local b = want.bottom and M.bottom or ""
	local l = want.left and M.left or ""
	local r = want.right and M.right or ""
	local tl = (want.top and want.left) and M.topleft or ""
	local tr = (want.top and want.right) and M.topright or ""
	local br = (want.bottom and want.right) and M.botright or ""
	local bl = (want.bottom and want.left) and M.botleft or ""
	return { tl, t, tr, r, br, b, bl, l }
end

return M
