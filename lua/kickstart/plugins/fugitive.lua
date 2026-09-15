return {
  'tpope/vim-fugitive',
  cmd = { 'Git', 'G' },
  keys = {
    { '<leader>gs', '<cmd>Git<cr>', desc = 'Git status (Fugitive)' },
    { '<leader>gd', '<cmd>Gdiffsplit<cr>', desc = 'Git diff split' },
    {
      '<leader>gm',
      function()
        -- prefer main, fall back to master
        local base = vim.fn.systemlist('git rev-parse --verify --quiet main')[1] and 'main' or 'master'
        -- `base...` = merge-base of base and HEAD, i.e. what this branch changed
        -- leftabove overrides 'splitright' so the main revision opens on the left
        vim.cmd('leftabove Gvdiffsplit ' .. base .. '...')
      end,
      desc = 'Git diff split vs main',
    },
    { '<leader>gb', '<cmd>Git blame<cr>', desc = 'Git blame' },
    { '<leader>gl', '<cmd>Git log<cr>', desc = 'Git log' },
  },
}
