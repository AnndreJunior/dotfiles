-- Edge.js template engine support (used by AdonisJS)

vim.pack.add {
  'https://github.com/markgarrigan/edge.nvim',
}

-- Filetype detection, indentation and HTML LSP integration for .edge files
require('edge').setup {
  register_null_ls = false,
}

-- The Edge language server is not available in Mason, so it is installed
-- locally with npm on first use (inside Neovim's data directory).
local edge_ls_dir = vim.fs.joinpath(vim.fn.stdpath 'data', 'edge-language-server')
local edge_ls_server = vim.fs.joinpath(edge_ls_dir, 'node_modules', 'edge-language-server', 'out', 'server.js')

vim.lsp.config('edge_ls', {
  cmd = function(dispatchers, _) return vim.lsp.rpc.start({ 'node', edge_ls_server, '--stdio' }, dispatchers) end,
  filetypes = { 'edge' },
  root_markers = { 'package.json', '.git' },
  settings = {
    edgeLanguageServer = {
      enableCompletions = true,
      enableHover = true,
      enableDefinitions = true,
      enableValidation = true,
      viewsDirectory = './resources/views',
      templatePaths = {},
    },
  },
})

local edge_ls_installing = false

---@param bufnr integer
local function attach_edge_ls(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then return end
  if vim.fn.executable 'node' == 0 then return end

  local config = vim.deepcopy(vim.lsp.config.edge_ls)
  config.root_dir = vim.fs.root(bufnr, config.root_markers) or vim.fn.getcwd()
  vim.lsp.start(config, { bufnr = bufnr })
end

---@param bufnr integer
local function ensure_edge_ls(bufnr)
  if vim.uv.fs_stat(edge_ls_server) then
    attach_edge_ls(bufnr)
    return
  end

  if edge_ls_installing then return end
  if vim.fn.executable 'npm' == 0 then
    vim.notify('edge-language-server requires npm to be installed', vim.log.levels.WARN)
    return
  end

  edge_ls_installing = true
  vim.notify('Installing edge-language-server with npm...', vim.log.levels.INFO)

  vim.system({ 'npm', 'install', '--prefix', edge_ls_dir, '--no-audit', '--no-fund', 'edge-language-server' }, { text = true }, function(result)
    vim.schedule(function()
      edge_ls_installing = false
      if result.code ~= 0 then
        local output = result.stderr ~= '' and result.stderr or result.stdout
        vim.notify('Failed to install edge-language-server:\n' .. output, vim.log.levels.ERROR)
        return
      end

      vim.notify('edge-language-server installed', vim.log.levels.INFO)
      for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(b) and vim.bo[b].filetype == 'edge' then attach_edge_ls(b) end
      end
    end)
  end)
end

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('edge-lsp-attach', { clear = true }),
  pattern = 'edge',
  callback = function(args) ensure_edge_ls(args.buf) end,
})
