-- Abas de arquivos abertos (estilo VSCode) com bufferline.nvim
-- Cada buffer aberto aparece como uma aba no topo, com ícone do tipo do
-- arquivo e um "x" clicável para fechar. O <C-w> (bdelete) definido no
-- init.lua continua fechando apenas o arquivo atual.

vim.pack.add {
  { src = 'https://github.com/akinsho/bufferline.nvim', version = vim.version.range '*' },
  'https://github.com/nvim-tree/nvim-web-devicons',
}

local buffers = require 'custom.buffers'
buffers.setup()

-- Sem Nerd Font, usa uma "badge" de texto (TS, JS, LUA...) no lugar do
-- glifo do devicon, que apareceria como quadradinho.
local ft_badges = {
  typescript = 'TS',
  typescriptreact = 'TSX',
  javascript = 'JS',
  javascriptreact = 'JSX',
  lua = 'LUA',
  json = 'JSON',
  jsonc = 'JSON',
  html = 'HTML',
  css = 'CSS',
  scss = 'SCSS',
  less = 'LESS',
  vue = 'VUE',
  markdown = 'MD',
  edge = 'EDGE',
  bash = 'SH',
  sh = 'SH',
}

---@param element { filetype: string }
local function get_element_icon(element)
  local devicons = require 'nvim-web-devicons'
  local icon, hl = devicons.get_icon_by_filetype(element.filetype, { default = false })

  if element.directory then
    return vim.g.have_nerd_font and '󰉋' or 'DIR', hl
  end

  if vim.g.have_nerd_font then
    if icon then return icon, hl end
    return nil
  end

  local label = ft_badges[element.filetype]
  if not label and element.filetype and element.filetype ~= '' then
    label = element.filetype:sub(1, 2):upper()
  end
  return label or '·', hl
end

-- Garante que a barra de abas apareça sempre, inclusive com um só arquivo
vim.o.showtabline = 2

require('bufferline').setup {
  options = {
    mode = 'buffers',
    -- Mostra o número da aba (1, 2, 3...) para bater com <leader>1..9
    numbers = 'ordinal',
    -- Sempre visível, mesmo com um único arquivo aberto (como no VSCode)
    always_show_bufferline = true,
    auto_toggle_bufferline = false,
    -- Botão "x" em cada aba, sempre visível (sem esconder no hover)
    show_buffer_close_icons = true,
    show_close_icon = false,
    -- "x" que renderiza em qualquer fonte (o padrão do bufferline é um glifo
    -- de Nerd Font e apareceria como quadradinho sem a fonte)
    buffer_close_icon = vim.g.have_nerd_font and '' or '✕',
    hover = { enabled = false },
    -- Ícones dos arquivos (devicon com Nerd Font, badge de texto sem)
    show_buffer_icons = true,
    color_icons = true,
    get_element_icon = get_element_icon,
    -- Clicar em "x" (ou com o botão direito na aba) fecha o buffer atual.
    -- As funções preservam o layout e mantêm o neo-tree no lugar.
    close_command = function(bufnr) buffers.close(bufnr) end,
    right_mouse_command = function(bufnr) buffers.close(bufnr) end,
    left_mouse_command = function(bufnr) buffers.select(bufnr) end,
    separator_style = 'thin',
    max_name_length = 24,
    -- Não desenha as abas por cima do explorador de arquivos (neo-tree)
    offsets = {
      {
        filetype = 'neo-tree',
        text = 'Explorer',
        highlight = 'Directory',
        text_align = 'left',
        separator = true,
      },
    },
  },
}

-- ============================================================
-- Atalhos para navegar entre as abas
-- ============================================================

-- Próxima / anterior (Tab e Shift+Tab no modo normal)
vim.keymap.set('n', '<Tab>', function() buffers.cycle(1) end, { desc = 'Próxima aba (próximo arquivo)' })
vim.keymap.set('n', '<S-Tab>', function() buffers.cycle(-1) end, { desc = 'Aba anterior (arquivo anterior)' })

-- Alternativa com Alt+h / Alt+l
vim.keymap.set('n', '<A-h>', function() buffers.cycle(-1) end, { desc = 'Aba anterior' })
vim.keymap.set('n', '<A-l>', function() buffers.cycle(1) end, { desc = 'Próxima aba' })

-- Ir direto para uma aba específica pelo número ordinal mostrado nela:
-- <Espaço>1 ... <Espaço>9 e <Espaço>0 (última).
for i = 1, 9 do
  vim.keymap.set('n', '<leader>' .. i, function() buffers.go_to(i) end, { desc = 'Ir para a aba ' .. i })
end
vim.keymap.set('n', '<leader>0', function() buffers.go_to(-1) end, { desc = 'Ir para a última aba' })

-- Escolher qualquer aba por letra (útil quando há mais de 9 abas)
vim.keymap.set('n', '<leader>bp', function() buffers.pick() end, { desc = 'Escolher aba por letra' })

-- Fechar todas as abas abertas
vim.keymap.set('n', '<leader>bw', function() buffers.close_all() end, { desc = 'Fechar todas as abas' })

-- Grupo no which-key
require('which-key').add {
  { '<leader>b', group = 'Buffers / Abas' },
}
