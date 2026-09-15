-- markview.nvim: in-buffer rendered markdown preview
--
-- Decorates markdown directly in the Neovim buffer (headings, lists, code
-- blocks, tables, checkboxes, LaTeX) using treesitter -- no browser needed.

return {
  'OXY2DEV/markview.nvim',
  lazy = false, -- author recommends loading eagerly; markview gates itself by filetype
  dependencies = {
    'nvim-treesitter/nvim-treesitter',
    'nvim-tree/nvim-web-devicons', -- optional icon provider (already used by this config)
  },
  opts = {
    -- defaults are good; markview auto-enables in markdown buffers.
  },
  keys = {
    { '<leader>tm', '<cmd>Markview Toggle<cr>', desc = '[T]oggle [M]arkview preview' },
  },
}
