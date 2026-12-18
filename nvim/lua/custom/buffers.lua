-- Operações de buffer que preservam o layout de janelas.
-- Usado pelo <C-w> (fechar arquivo atual) e pelas abas do bufferline para que
-- o neo-tree nunca roube o foco nem ocupe a tela toda.

local M = {}

local function is_neo_tree(buf)
  local ft = vim.bo[buf].filetype
  return ft == 'neo-tree' or ft == 'neo-tree-popup'
end

local function is_editor_window(win)
  if vim.api.nvim_win_get_config(win).relative ~= '' then return false end

  local buf = vim.api.nvim_win_get_buf(win)
  local buftype = vim.bo[buf].buftype
  if is_neo_tree(buf) then return false end

  return buftype ~= 'terminal' and buftype ~= 'quickfix' and buftype ~= 'help' and buftype ~= 'prompt'
end

--- Janela onde arquivos devem ser abertos (nunca o neo-tree).
---@return integer
function M.editor_window()
  local current = vim.api.nvim_get_current_win()

  if is_editor_window(current) and vim.bo[vim.api.nvim_win_get_buf(current)].buflisted then return current end

  local first_editor
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if is_editor_window(win) then
      if vim.bo[vim.api.nvim_win_get_buf(win)].buflisted then return win end
      first_editor = first_editor or win
    end
  end

  if is_editor_window(current) then return current end
  return first_editor or current
end

--- Ordem das abas segundo o bufferline (a mesma dos números mostrados nelas).
---@return integer[]
local function bufferline_ids()
  local ok, elements = pcall(function() return require('bufferline').get_elements().elements end)
  if not ok then return {} end

  local ids = {}
  for _, element in ipairs(elements) do
    if vim.api.nvim_buf_is_valid(element.id) and vim.bo[element.id].buflisted then ids[#ids + 1] = element.id end
  end
  return ids
end

---@return integer[]
local function listed_ids()
  local ids = {}
  for _, info in ipairs(vim.fn.getbufinfo { buflisted = 1 }) do
    ids[#ids + 1] = info.bufnr
  end
  return ids
end

---@param list integer[]
---@param value integer
---@return integer?
local function index_of(list, value)
  for index, item in ipairs(list) do
    if item == value then return index end
  end
end

---@param a integer[]
---@param b integer[]
---@return boolean
local function same_ids(a, b)
  if #a ~= #b then return false end

  local set = {}
  for _, id in ipairs(a) do
    set[id] = true
  end
  for _, id in ipairs(b) do
    if not set[id] then return false end
  end
  return true
end

---@return integer[]
local function tab_ids()
  local ids = bufferline_ids()
  local listed = listed_ids()
  -- Se o bufferline ainda não renderizou ou está desatualizado, usa a lista
  -- atual de buffers listados (a ordem padrão do bufferline é por buffer id).
  if same_ids(ids, listed) then return ids end
  return listed
end

--- Troca o buffer mostrado na janela de edição (nunca no neo-tree).
---@param bufnr integer
function M.select(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then return end

  local win = M.editor_window()
  vim.api.nvim_set_current_win(win)
  vim.api.nvim_win_set_buf(win, bufnr)
end

--- Vai para a aba na posição `index` (1..9); `-1` significa a última.
---@param index integer
function M.go_to(index)
  local ids = tab_ids()
  local target = index == -1 and ids[#ids] or ids[index]
  if target then M.select(target) end
end

--- Próxima aba (`direction = 1`) ou anterior (`direction = -1`), com wrap.
---@param direction integer
function M.cycle(direction)
  local ids = tab_ids()
  if #ids == 0 then return end

  local win = M.editor_window()
  local current = vim.api.nvim_win_get_buf(win)
  local index = index_of(ids, current)

  local target
  if index then
    target = ids[index + direction]
    if not target then target = direction > 0 and ids[1] or ids[#ids] end
  else
    target = direction > 0 and ids[1] or ids[#ids]
  end

  if target then
    vim.api.nvim_set_current_win(win)
    vim.api.nvim_win_set_buf(win, target)
  end
end

--- Escolhe uma aba pela letra mostrada pelo bufferline.
function M.pick()
  vim.api.nvim_set_current_win(M.editor_window())
  require('bufferline').pick()
end

--- Fecha todas as abas abertas, preservando o layout (neo-tree incluso).
function M.close_all()
  for _, id in ipairs(tab_ids()) do
    if vim.api.nvim_buf_is_valid(id) and vim.bo[id].buflisted then
      M.close(id)
      -- Se o usuário cancelou (ou o save falhou), para de fechar as demais
      if vim.api.nvim_buf_is_valid(id) and vim.bo[id].buflisted then return end
    end
  end

  local win = M.editor_window()
  if vim.api.nvim_win_is_valid(win) then vim.api.nvim_set_current_win(win) end
end

--- Remove o buffer inicial [No Name] quando o primeiro arquivo é aberto.
--- Só age enquanto o arquivo atual é o único arquivo aberto, para não apagar
--- buffers vazios criados de propósito depois.
function M.remove_initial_empty()
  local current = vim.api.nvim_get_current_buf()
  if vim.api.nvim_buf_get_name(current) == '' or vim.bo[current].buftype ~= '' then return end

  local named = 0
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buflisted and vim.api.nvim_buf_get_name(buf) ~= '' then named = named + 1 end
  end
  if named > 1 then return end

  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      buf ~= current
      and vim.api.nvim_buf_is_valid(buf)
      and vim.bo[buf].buflisted
      and vim.api.nvim_buf_get_name(buf) == ''
      and vim.bo[buf].buftype == ''
      and not vim.bo[buf].modified
      and #vim.fn.win_findbuf(buf) == 0
      and vim.api.nvim_buf_line_count(buf) == 1
      and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ''
    then
      vim.api.nvim_buf_delete(buf, { force = true })
    end
  end
end

--- Ativa os autocommands deste módulo.
function M.setup()
  vim.api.nvim_create_autocmd('BufEnter', {
    group = vim.api.nvim_create_augroup('custom-buffers', { clear = true }),
    callback = function() M.remove_initial_empty() end,
    desc = 'Substitui o buffer inicial [No Name] pelo primeiro arquivo aberto',
  })
end

---@param bufnr integer
---@return boolean
local function confirm_close(bufnr)
  if not vim.bo[bufnr].modified then return true end

  local name = vim.api.nvim_buf_get_name(bufnr)
  local label = name ~= '' and vim.fn.fnamemodify(name, ':t') or '[Sem nome]'
  local choice = vim.fn.confirm(('Salvar alterações em "%s"?'):format(label), '&Salvar\n&Descartar\n&Cancelar', 1)

  if choice == 1 then
    local ok = pcall(vim.api.nvim_buf_call, bufnr, function() vim.cmd 'write' end)
    return ok
  end
  return choice == 2
end

--- Fecha o buffer atual (ou `bufnr`) sem fechar janelas nem mudar o layout.
--- Se o buffer fechado for o que está em foco, foca o próximo (ou o anterior,
--- se for o último). Ao fechar o último arquivo, deixa um buffer vazio no lugar.
---@param bufnr integer?
function M.close(bufnr)
  bufnr = (bufnr == nil or bufnr == 0) and vim.api.nvim_get_current_buf() or bufnr
  if not vim.api.nvim_buf_is_valid(bufnr) then return end

  -- <C-w> com o foco no explorador fecha o explorador
  if is_neo_tree(bufnr) then
    pcall(vim.cmd, 'Neotree close')
    return
  end

  if not confirm_close(bufnr) then return end

  local editor = M.editor_window()
  local was_current = vim.api.nvim_win_is_valid(editor) and vim.api.nvim_win_get_buf(editor) == bufnr

  local ids = tab_ids()
  local index = index_of(ids, bufnr)
  if not index then
    ids = listed_ids()
    index = index_of(ids, bufnr)
  end

  local target = index and (ids[index + 1] or ids[index - 1]) or nil
  if target == bufnr then target = nil end

  local wins = vim.fn.win_findbuf(bufnr)
  local replacement = target
  if not replacement and #wins > 0 then replacement = vim.api.nvim_create_buf(false, true) end

  if replacement then
    for _, win in ipairs(wins) do
      if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_set_buf(win, replacement) end
    end
  end

  -- Alterações não salvas já foram tratadas em confirm_close()
  pcall(vim.cmd, 'bdelete! ' .. bufnr)

  if was_current and replacement and vim.api.nvim_win_is_valid(editor) then
    vim.api.nvim_set_current_win(editor)
    vim.api.nvim_win_set_buf(editor, replacement)
  end
end

return M
