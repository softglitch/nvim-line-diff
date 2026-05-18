local M = {}

M.config = {
  max_width = 80,
  border = "rounded",
  hl_group = "DiffDelete",
}

-- Track the current popup window so we can close it
M._win = nil
M._buf = nil

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

--- Close the popup if it's open
function M.close()
  if M._win and vim.api.nvim_win_is_valid(M._win) then
    vim.api.nvim_win_close(M._win, true)
  end
  if M._buf and vim.api.nvim_buf_is_valid(M._buf) then
    vim.api.nvim_buf_delete(M._buf, { force = true })
  end
  M._win = nil
  M._buf = nil
end

--- Parse git diff output and return a table mapping new-file line numbers
--- to the old (removed) lines that were replaced at that location.
--- Returns: { [new_line_start] = { old_lines = {...}, new_line_count = N } }
local function parse_diff(diff_output)
  local hunks = {}
  local current_hunk = nil

  for line in diff_output:gmatch("[^\n]+") do
    -- Match hunk headers like @@ -10,4 +12,6 @@
    local old_start, old_count, new_start, new_count =
      line:match("^@@ %-(%d+),?(%d*) %+(%d+),?(%d*) @@")

    if old_start then
      old_start = tonumber(old_start)
      old_count = tonumber(old_count) or 1
      new_start = tonumber(new_start)
      new_count = tonumber(new_count) or 1

      current_hunk = {
        old_start = old_start,
        old_count = old_count,
        new_start = new_start,
        new_count = new_count,
        removed = {},
        added = {},
      }
      table.insert(hunks, current_hunk)
    elseif current_hunk then
      if line:sub(1, 1) == "-" then
        table.insert(current_hunk.removed, line:sub(2))
      elseif line:sub(1, 1) == "+" then
        table.insert(current_hunk.added, line:sub(2))
      end
    end
  end

  return hunks
end

--- Find the hunk that covers the given line number (1-indexed)
local function find_hunk_for_line(hunks, lnum)
  for _, hunk in ipairs(hunks) do
    local hunk_end = hunk.new_start + hunk.new_count - 1
    -- For pure deletions (new_count=0), the line appears "between" lines
    if hunk.new_count == 0 then
      -- Deletion happened right before new_start
      if lnum == hunk.new_start or lnum == hunk.new_start - 1 then
        return hunk
      end
    else
      if lnum >= hunk.new_start and lnum <= hunk_end then
        return hunk
      end
    end
  end
  return nil
end

--- Show the diff popup for the current line
function M.show()
  M.close()

  local filepath = vim.fn.expand("%:p")
  if filepath == "" then
    vim.notify("No file open", vim.log.levels.WARN)
    return
  end

  local lnum = vim.api.nvim_win_get_cursor(0)[1]

  -- Get git diff for the current file (unstaged changes vs HEAD)
  local git_dir = vim.fn.systemlist("git -C " .. vim.fn.shellescape(vim.fn.fnamemodify(filepath, ":h")) .. " rev-parse --show-toplevel")
  if vim.v.shell_error ~= 0 or #git_dir == 0 then
    vim.notify("Not in a git repository", vim.log.levels.WARN)
    return
  end

  local toplevel = git_dir[1]
  local rel_path = filepath:sub(#toplevel + 2) -- relative path from repo root

  -- Try unstaged diff first, then staged diff
  local diff_output = vim.fn.system(
    "git -C " .. vim.fn.shellescape(toplevel) .. " diff -- " .. vim.fn.shellescape(rel_path)
  )

  if diff_output == "" then
    -- Try staged changes
    diff_output = vim.fn.system(
      "git -C " .. vim.fn.shellescape(toplevel) .. " diff --cached -- " .. vim.fn.shellescape(rel_path)
    )
  end

  if diff_output == "" then
    vim.notify("No changes on this file", vim.log.levels.INFO)
    return
  end

  local hunks = parse_diff(diff_output)
  local hunk = find_hunk_for_line(hunks, lnum)

  if not hunk then
    vim.notify("No diff found for line " .. lnum, vim.log.levels.INFO)
    return
  end

  if #hunk.removed == 0 then
    vim.notify("No previous content (line was added)", vim.log.levels.INFO)
    return
  end

  -- Build popup content
  local lines = {}
  table.insert(lines, "--- previously (line " .. hunk.old_start .. "):")
  for _, old_line in ipairs(hunk.removed) do
    table.insert(lines, "  " .. old_line)
  end

  -- Determine popup dimensions
  local width = 0
  for _, l in ipairs(lines) do
    width = math.max(width, #l)
  end
  width = math.min(width + 2, M.config.max_width)
  local height = #lines

  -- Create buffer for the popup
  M._buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(M._buf, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(M._buf, "modifiable", false)
  vim.api.nvim_buf_set_option(M._buf, "bufhidden", "wipe")
  vim.api.nvim_buf_set_option(M._buf, "filetype", vim.bo.filetype)

  -- Highlight the header line
  vim.api.nvim_buf_add_highlight(M._buf, -1, "Comment", 0, 0, -1)
  for i = 1, #hunk.removed do
    vim.api.nvim_buf_add_highlight(M._buf, -1, M.config.hl_group, i, 0, -1)
  end

  -- Position: below the current line
  local win_opts = {
    relative = "win",
    win = vim.api.nvim_get_current_win(),
    bufpos = { lnum - 1, 0 }, -- 0-indexed line, anchors below it
    width = width,
    height = height,
    style = "minimal",
    border = M.config.border,
    row = 1,
    col = 0,
  }

  M._win = vim.api.nvim_open_win(M._buf, false, win_opts)
  vim.api.nvim_win_set_option(M._win, "winblend", 10)

  -- Auto-close on cursor move
  local augroup = vim.api.nvim_create_augroup("NvimLineDiff", { clear = true })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufLeave", "InsertEnter" }, {
    group = augroup,
    callback = function()
      M.close()
      vim.api.nvim_del_augroup_by_name("NvimLineDiff")
    end,
    once = true,
  })
end

--- Toggle the popup
function M.toggle()
  if M._win and vim.api.nvim_win_is_valid(M._win) then
    M.close()
  else
    M.show()
  end
end

return M
