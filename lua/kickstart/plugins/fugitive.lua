-- Base branch this repo diffs against: prefer `main`, fall back to `master`.
local function base_branch()
  return vim.fn.systemlist('git rev-parse --verify --quiet main')[1] and 'main' or 'master'
end

local diff_ns = vim.api.nvim_create_namespace 'fugitive_diff_preview'

-- Highlight a diff buffer the way delta/GitHub do: the code text is coloured by
-- the source language (so the active colorscheme's token colours apply), with
-- added/removed line backgrounds layered underneath.
local function highlight_diff(bufnr, filename)
  local putils = require 'telescope.previewers.utils'

  -- Syntax-highlight the body as the file's own language
  local ft = putils.filetype_detect(filename)
  if ft and ft ~= '' then
    vim.bo[bufnr].filetype = ft
    pcall(vim.treesitter.start, bufnr, vim.treesitter.language.get_lang(ft) or ft)
  end

  -- line_hl_group sits below syntax highlights, so the text keeps its colours
  vim.api.nvim_buf_clear_namespace(bufnr, diff_ns, 0, -1)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  for i, line in ipairs(lines) do
    local hl
    if vim.startswith(line, '@@') then
      hl = 'DiffText'
    elseif vim.startswith(line, 'diff --git') or vim.startswith(line, 'index ') or vim.startswith(line, '--- ') or vim.startswith(line, '+++ ') then
      hl = 'Comment'
    elseif vim.startswith(line, '+') then
      hl = 'DiffAdd'
    elseif vim.startswith(line, '-') then
      hl = 'DiffDelete'
    end
    if hl then
      vim.api.nvim_buf_set_extmark(bufnr, diff_ns, i - 1, 0, { line_hl_group = hl, priority = 10 })
    end
  end
end

-- Telescope picker over a set of changed files.
--   opts.diff_args  extra args for `git diff` (revision range, --cached, ...)
--   opts.open_rev   revision passed to Gvdiffsplit on <CR> ('' = against the index)
--   opts.title      prompt title
local function changed_files_picker(opts)
  local pickers = require 'telescope.pickers'
  local finders = require 'telescope.finders'
  local conf = require('telescope.config').values
  local actions = require 'telescope.actions'
  local action_state = require 'telescope.actions.state'
  local previewers = require 'telescope.previewers'
  local putils = require 'telescope.previewers.utils'

  local root = vim.fn.systemlist('git rev-parse --show-toplevel')[1]
  if not root or root == '' then
    vim.notify('Not inside a git repository', vim.log.levels.WARN)
    return
  end

  -- no args => plain `git diff`, i.e. working tree vs index (unstaged changes)
  local diff_args = opts.diff_args or {}
  local files = vim.fn.systemlist(table.concat(vim.list_extend({ 'git', 'diff', '--name-only' }, diff_args), ' '))
  if vim.v.shell_error ~= 0 or #files == 0 then
    vim.notify('No changes: ' .. opts.title, vim.log.levels.INFO)
    return
  end

  pickers
    .new({}, {
      prompt_title = opts.title,
      finder = finders.new_table {
        results = files,
        entry_maker = function(file)
          return { value = file, display = file, ordinal = file, path = root .. '/' .. file }
        end,
      },
      sorter = conf.generic_sorter {},
      previewer = previewers.new_buffer_previewer {
        title = opts.title,
        get_buffer_by_name = function(_, entry)
          return entry.value
        end,
        define_preview = function(self, entry)
          local cmd = vim.list_extend({ 'git', '--no-pager', 'diff' }, vim.deepcopy(diff_args))
          vim.list_extend(cmd, { '--', entry.value })
          putils.job_maker(cmd, self.state.bufnr, {
            value = entry.value,
            bufname = self.state.bufname,
            cwd = root,
            callback = function(bufnr)
              if vim.api.nvim_buf_is_valid(bufnr) then
                highlight_diff(bufnr, entry.value)
              end
            end,
          })
        end,
      },
      attach_mappings = function(prompt_bufnr)
        actions.select_default:replace(function()
          local entry = action_state.get_selected_entry()
          actions.close(prompt_bufnr)
          if not entry then
            return
          end
          vim.cmd('edit ' .. vim.fn.fnameescape(entry.path))
          -- leftabove overrides 'splitright' so the older revision opens on the left.
          -- Empty open_rev => Gvdiffsplit against the index, matching `git diff`.
          local rev = opts.open_rev or ''
          vim.cmd('leftabove Gvdiffsplit' .. (rev ~= '' and (' ' .. rev) or ''))
        end)
        return true
      end,
    })
    :find()
end

return {
  'tpope/vim-fugitive',
  cmd = { 'Git', 'G' },
  keys = {
    { '<leader>gs', '<cmd>Git<cr>', desc = 'Git status (Fugitive)' },
    { '<leader>gd', '<cmd>Gdiffsplit<cr>', desc = 'Git diff split' },
    {
      '<leader>gm',
      function()
        -- `base...` = merge-base of base and HEAD, i.e. what this branch changed
        vim.cmd('leftabove Gvdiffsplit ' .. base_branch() .. '...')
      end,
      desc = 'Git diff split vs main',
    },
    {
      '<leader>gc',
      function()
        local base = base_branch()
        changed_files_picker { diff_args = { base .. '...' }, open_rev = base .. '...', title = 'Changed vs ' .. base }
      end,
      desc = '[G]it [C]hanged files vs main',
    },
    {
      '<leader>gu',
      function()
        changed_files_picker { title = 'Unstaged changes' }
      end,
      desc = '[G]it [U]nstaged changes',
    },
    {
      '<leader>ga',
      function()
        -- HEAD on the left: the split shows staged *and* unstaged edits, while the
        -- picker preview (`git diff --cached`) shows exactly what is staged
        changed_files_picker { diff_args = { '--cached' }, open_rev = 'HEAD', title = 'Staged changes' }
      end,
      desc = '[G]it staged ch[a]nges',
    },
    { '<leader>gb', '<cmd>Git blame<cr>', desc = 'Git blame' },
    { '<leader>gl', '<cmd>Git log<cr>', desc = 'Git log' },
  },
}
