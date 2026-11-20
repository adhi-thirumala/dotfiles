vim.g.mapleader = " "
vim.keymap.set({ 'n', 'v' }, '<Space>', '<Nop>', { silent = true })
vim.keymap.set('n', '<leader>vs', '<cmd>vsplit<CR>', { desc = 'Vertical Split' })
vim.keymap.set('n', '<leader>hs', '<cmd>split<CR>', { desc = 'Vertical Split' })
vim.keymap.set('n', '<leader><tab>', '<cmd>Telescope buffers<CR>', { desc = 'Vertical Split' })
