-- @author bin --

local group = vim.api.nvim_create_augroup("UserHighlights", { clear = true })

local function clear_highlight_background(name)
  local highlights = vim.api.nvim_get_hl(0, { name = name, link = false })
  highlights.bg = "NONE"
  highlights.ctermbg = "NONE"
  vim.api.nvim_set_hl(0, name, highlights)
end

local function set_highlights()
  clear_highlight_background("Normal")
  clear_highlight_background("NormalFloat")
  vim.api.nvim_set_hl(0, "CursorLine", { bg = "#4F5258", ctermbg = 240 })
  vim.api.nvim_set_hl(0, "CursorColumn", { bg = "#4F5258", ctermbg = 240 })
  vim.api.nvim_set_hl(0, "CursorLineNr", { bold = true, fg = "#ffffff", ctermfg = 15 })
end

set_highlights()

vim.api.nvim_create_autocmd("ColorScheme", {
  group = group,
  callback = set_highlights,
  desc = "Reapply user highlights after a colorscheme change",
})

local visual_group = vim.api.nvim_create_augroup("UserVisualCursor", { clear = true })

local function is_visual_mode(mode)
  return mode == "v" or mode == "V" or mode == "\22"
end

local cursorcolumn_by_window = {}

local function hide_visual_cursorcolumn()
  local win = vim.api.nvim_get_current_win()
  if cursorcolumn_by_window[win] == nil then
    cursorcolumn_by_window[win] = vim.wo[win].cursorcolumn
  end
  vim.wo[win].cursorcolumn = false
end

local function restore_visual_cursorcolumn()
  for win, previous in pairs(cursorcolumn_by_window) do
    if vim.api.nvim_win_is_valid(win) then
      vim.wo[win].cursorcolumn = previous
    end
    cursorcolumn_by_window[win] = nil
  end
end

vim.api.nvim_create_autocmd("ModeChanged", {
  group = visual_group,
  pattern = { "[vV\22]*:*", "*:[vV\22]*" },
  callback = function()
    local was_visual = is_visual_mode(vim.v.event.old_mode)
    local now_visual = is_visual_mode(vim.v.event.new_mode)

    if now_visual and not was_visual then
      hide_visual_cursorcolumn()
    elseif was_visual and not now_visual then
      restore_visual_cursorcolumn()
    end
  end,
  desc = "Hide CursorColumn in Visual mode and restore it on exit",
})

vim.api.nvim_create_autocmd({ "WinEnter", "WinLeave" }, {
  group = visual_group,
  callback = function()
    if is_visual_mode(vim.fn.mode()) then
      hide_visual_cursorcolumn()
    else
      restore_visual_cursorcolumn()
    end
  end,
  desc = "Synchronize CursorColumn when Visual mode spans windows",
})
