-- JavaScript / TypeScript debugging (nvim-dap) and testing (neotest)

vim.pack.add {
  'https://github.com/mfussenegger/nvim-dap',
  'https://github.com/rcarriga/nvim-dap-ui',
  'https://github.com/nvim-neotest/nvim-nio',
  'https://github.com/nvim-neotest/neotest',
  'https://github.com/marilari88/neotest-vitest',
  'https://github.com/nvim-neotest/neotest-jest',
  'https://github.com/AkisArou/neotest-nodejs',
}

-- ============================================================
-- Debugger (nvim-dap + js-debug-adapter)
-- ============================================================

local dap = require 'dap'
local dapui = require 'dapui'

local js_debug_server =
  vim.fs.joinpath(vim.env.MASON or vim.fs.joinpath(vim.fn.stdpath 'data', 'mason'), 'packages', 'js-debug-adapter', 'js-debug', 'src', 'dapDebugServer.js')

dap.adapters['pwa-node'] = {
  type = 'server',
  host = 'localhost',
  port = '${port}',
  executable = {
    command = 'node',
    args = { js_debug_server, '${port}' },
  },
}

local function node_configs()
  return {
    {
      type = 'pwa-node',
      request = 'launch',
      name = 'Debug: Launch current file',
      program = '${file}',
      cwd = '${workspaceFolder}',
      runtimeExecutable = 'node',
      sourceMaps = true,
      resolveSourceMapLocations = {
        '${workspaceFolder}/**',
        '!**/node_modules/**',
      },
      skipFiles = { '<node_internals>/**' },
      console = 'integratedTerminal',
      internalConsoleOptions = 'neverOpen',
    },
    {
      type = 'pwa-node',
      request = 'launch',
      name = 'Debug: npm run dev',
      runtimeExecutable = 'npm',
      runtimeArgs = { 'run', 'dev' },
      cwd = '${workspaceFolder}',
      sourceMaps = true,
      skipFiles = { '<node_internals>/**' },
      console = 'integratedTerminal',
      internalConsoleOptions = 'neverOpen',
    },
    {
      type = 'pwa-node',
      request = 'attach',
      name = 'Debug: Attach to Node process',
      processId = require('dap.utils').pick_process,
      cwd = '${workspaceFolder}',
      sourceMaps = true,
      skipFiles = { '<node_internals>/**' },
    },
  }
end

for _, ft in ipairs { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' } do
  dap.configurations[ft] = node_configs()
end

---@diagnostic disable-next-line: missing-fields
dapui.setup {
  icons = { expanded = '▾', collapsed = '▸', current_frame = '*' },
  ---@diagnostic disable-next-line: missing-fields
  controls = {
    icons = {
      pause = '⏸',
      play = '▶',
      step_into = '⏎',
      step_over = '⏭',
      step_out = '⏮',
      step_back = 'b',
      run_last = '▶▶',
      terminate = '⏹',
      disconnect = '⏏',
    },
  },
}

dap.listeners.after.event_initialized['dapui_config'] = dapui.open
dap.listeners.before.event_terminated['dapui_config'] = dapui.close
dap.listeners.before.event_exited['dapui_config'] = dapui.close

vim.keymap.set('n', '<F5>', dap.continue, { desc = 'Debug: Start/Continue' })
vim.keymap.set('n', '<F10>', dap.step_over, { desc = 'Debug: Step Over' })
vim.keymap.set('n', '<F11>', dap.step_into, { desc = 'Debug: Step Into' })
vim.keymap.set('n', '<F12>', dap.step_out, { desc = 'Debug: Step Out' })
vim.keymap.set('n', '<leader>db', dap.toggle_breakpoint, { desc = 'Debug: Toggle Breakpoint' })
vim.keymap.set('n', '<leader>dB', function() dap.set_breakpoint(vim.fn.input 'Breakpoint condition: ') end, { desc = 'Debug: Set Conditional Breakpoint' })
vim.keymap.set('n', '<leader>du', dapui.toggle, { desc = 'Debug: Toggle DAP UI' })
vim.keymap.set('n', '<leader>dr', dap.repl.open, { desc = 'Debug: Open REPL' })
vim.keymap.set('n', '<leader>dx', dap.terminate, { desc = 'Debug: Terminate Session' })

-- ============================================================
-- Tests (neotest + vitest + jest + node:test)
-- ============================================================

local neotest = require 'neotest'

-- Run node:test files in a single process when debugging so breakpoints hit reliably
---@param default_config table
---@param args table
---@return table
local function node_test_strategy_config(default_config, args)
  if args.strategy == 'dap' and default_config and default_config.args then
    if not vim.tbl_contains(default_config.args, '--test-isolation=none') then table.insert(default_config.args, 1, '--test-isolation=none') end
  end
  return default_config
end

neotest.setup {
  adapters = {
    require 'neotest-vitest',
    require 'neotest-jest' {
      jest_test_discovery = true,
    },
    require 'neotest-nodejs' {
      nodeArguments = function(default_args)
        return vim.list_extend({
          '--experimental-transform-types',
          '--no-warnings=ExperimentalWarning',
        }, default_args)
      end,
      strategy_config = node_test_strategy_config,
    },
  },
  status = { virtual_text = true },
  output = { open_on_run = true },
}

vim.keymap.set('n', '<leader>tn', function() neotest.run.run() end, { desc = 'Test: Run Nearest' })
vim.keymap.set('n', '<leader>tf', function() neotest.run.run(vim.fn.expand '%') end, { desc = 'Test: Run File' })
vim.keymap.set('n', '<leader>tA', function() neotest.run.run(vim.uv.cwd()) end, { desc = 'Test: Run All' })
vim.keymap.set('n', '<leader>td', function() neotest.run.run { strategy = 'dap' } end, { desc = 'Test: Debug Nearest' })
vim.keymap.set('n', '<leader>tD', function() neotest.run.run { vim.fn.expand '%', strategy = 'dap' } end, { desc = 'Test: Debug File' })
vim.keymap.set('n', '<leader>ta', function() neotest.run.attach() end, { desc = 'Test: Attach' })
vim.keymap.set('n', '<leader>tl', function() neotest.run.run_last() end, { desc = 'Test: Run Last' })
vim.keymap.set('n', '<leader>tS', function() neotest.run.stop() end, { desc = 'Test: Stop' })
vim.keymap.set('n', '<leader>ts', function() neotest.summary.toggle() end, { desc = 'Test: Toggle Summary' })
vim.keymap.set('n', '<leader>to', function() neotest.output.open { enter = true, auto_close = true } end, { desc = 'Test: Show Output' })
vim.keymap.set('n', '<leader>tO', function() neotest.output_panel.toggle() end, { desc = 'Test: Toggle Output Panel' })
vim.keymap.set('n', '<leader>tW', function() neotest.watch.toggle(vim.fn.expand '%') end, { desc = 'Test: Toggle Watch' })
