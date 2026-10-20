local M = {}

local function arc(args, cwd)
  local command = { "arc" }
  vim.list_extend(command, args)
  local ok, result = pcall(function()
    return vim.system(command, { cwd = cwd, text = true }):wait(5000)
  end)
  if not ok then
    return nil, "Could not run arc: " .. tostring(result)
  end
  if result.code ~= 0 then
    local detail = vim.trim(result.stderr or "")
    return nil, detail ~= "" and detail or "Arc command failed (exit " .. result.code .. ")."
  end
  local output = vim.trim(result.stdout or "")
  if output == "" then
    return nil, "Arc command returned no output."
  end
  return output
end

local function encode_path(path)
  return (path:gsub("[^A-Za-z0-9_~./%-]", function(char)
    return string.format("%%%02X", string.byte(char))
  end))
end

-- Return a trunk URL, or resolve opts.revision (e.g. HEAD) to a permalink.
-- Both getters return nil and an error message if the buffer is not in Arc.
function M.get_file_link(opts)
  opts = opts or {}
  local bufnr = opts.bufnr or 0
  local filepath = vim.api.nvim_buf_get_name(bufnr)
  if filepath == "" or vim.bo[bufnr].buftype ~= "" then
    return nil, "The buffer has no file path."
  end
  filepath = vim.uv.fs_realpath(filepath) or filepath

  -- Resolve from this buffer, since another buffer or :cd can use a different mount.
  local root, err = arc({ "root" }, vim.fs.dirname(filepath))
  if not root then
    return nil, err
  end
  local relative_path = vim.fs.relpath(root, filepath)
  if not relative_path or relative_path == "" then
    return nil, "The file is outside the Arc worktree."
  end

  local link = "https://a.yandex-team.ru/arcadia/" .. encode_path(relative_path)
  if opts.revision and opts.revision ~= "trunk" then
    local revision
    revision, err = arc({ "rev-parse", opts.revision }, root)
    if not revision then
      return nil, err
    end
    link = link .. "?rev=" .. revision
  end
  return link
end

-- Line links default to this worktree's HEAD. Pass revision = "trunk" to follow trunk.
function M.get_line_link(opts)
  opts = vim.tbl_extend("force", { revision = "HEAD" }, opts or {})
  local first = opts.line1 or vim.api.nvim_win_get_cursor(0)[1]
  local last = opts.line2 or first
  first, last = math.min(first, last), math.max(first, last)
  local link, err = M.get_file_link(opts)
  if not link then
    return nil, err
  end
  link = link .. "#L" .. first
  if last ~= first then
    link = link .. "-" .. last
  end
  return link
end

local function copy_link(link, err)
  if not link then
    vim.notify(err, vim.log.levels.WARN, { title = "Arcadia" })
    return
  end
  vim.fn.setreg('"', link)
  vim.fn.setreg("+", link)
  vim.notify(link, vim.log.levels.INFO, { title = "Arcadia" })
  return link
end

function M.copy_file_link(opts)
  return copy_link(M.get_file_link(opts))
end

function M.copy_line_link(opts)
  return copy_link(M.get_line_link(opts))
end

function M.setup()
  vim.api.nvim_create_user_command("ArcFileLink", function()
    M.copy_file_link()
  end, { desc = "Copy the Arcadia file URL on trunk" })
  vim.api.nvim_create_user_command("ArcLineLink", function(opts)
    M.copy_line_link({ line1 = opts.line1, line2 = opts.line2 })
  end, { range = true, desc = "Copy an Arcadia line permalink at the worktree's HEAD" })

  vim.keymap.set("n", "<F4>", "<cmd>ArcFileLink<CR>", { desc = "Copy Arcadia file link" })
  vim.keymap.set("n", "<leader>af", "<cmd>ArcFileLink<CR>", { desc = "Copy Arcadia file link" })
  vim.keymap.set("n", "<leader>al", "<cmd>ArcLineLink<CR>", { desc = "Copy Arcadia line link" })
  vim.keymap.set("x", "<leader>al", ":ArcLineLink<CR>", { desc = "Copy Arcadia selected lines link" })
end

return M
