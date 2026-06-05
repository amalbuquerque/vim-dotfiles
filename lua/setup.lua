-- getting the vimrc.lua from ~/.config/nvim/lua/stuff.lua
local lua_stuff = require('stuff')

-- reload a lua module without restarting nvim, e.g. :Reload stuff
-- uses plenary's reloader so submodules (stuff.foo) are cleared too
vim.api.nvim_create_user_command("Reload", function(opts)
  local mod = opts.args
  require('plenary.reload').reload_module(mod)
  require(mod)
  print("Reloaded " .. mod)
end, { nargs = 1 })

-- Claudius as a simple way to interact with LLMs
local claudius_chat = require('claudius_chat')
vim.keymap.set('v', '<leader>CC', claudius_chat.handle_visual_selection, { silent = true, noremap = true })
vim.keymap.set('n', '<leader>CC', claudius_chat.toggle_chat, { silent = true, noremap = true })

local function copy_to_clipboard(text)
    local cmd = vim.g.vim_pbcopy_remote_cmd or vim.g.vim_pbcopy_local_cmd
    vim.fn.system(cmd, text)
    print('Copied to system clipboard')
end

vim.keymap.set('n', '<leader>P', function()
    local path = vim.fn.expand('%:p')
    vim.fn.setreg('+', path)
    vim.fn.setreg('p', path)
    copy_to_clipboard(path)
    print('Copied: ' .. path)
end)

local function paste_from_clipboard()
    local clipboard = vim.fn.system('xclip -selection clipboard -o')
    -- Remove trailing newline that system() adds
    clipboard = clipboard:gsub('\n+$', '')

    vim.api.nvim_paste(clipboard, true, -1)
end

vim.keymap.set('n', 'gp', paste_from_clipboard)

vim.api.nvim_create_autocmd({'BufEnter', 'BufWinEnter'}, {
    pattern = { '*.chat' },
    callback = function()
        vim.schedule(function()
            vim.keymap.set('n', '<C-s>', '<cmd>ClaudiusSend<cr>', { buffer=0, silent = true, noremap = true })
            vim.keymap.set('i', '<C-s>', '<cmd>ClaudiusSendAndInsert<cr>', { buffer=0, silent = true, noremap = true })
            vim.keymap.set('n', '<Leader><', '<cmd>ClaudiusNextMessage<cr>', { buffer=0, silent = true, noremap = true })
            vim.keymap.set('n', '<Leader>>', '<cmd>ClaudiusPrevMessage<cr>', { buffer=0, silent = true, noremap = true })
        end)
    end
})

vim.keymap.set('n', '<leader>n', lua_stuff.switch_to_selected_term_window, { desc = 'Switch to the selected term window', noremap = true })

local telescope = require('telescope')
local actions = require("telescope.actions")

local action_state = require("telescope.actions.state")

local function remove_selected(prompt_bufnr)
  local picker = action_state.get_current_picker(prompt_bufnr)
  picker:delete_selection(function(_) end)  -- noop callback; we just want it hidden
end

telescope.setup{
  defaults = {
    preview = {
      hide_on_startup = true -- hide previewer when picker starts
    },
    mappings = {
      n = {
        ["-"] = actions.toggle_selection + actions.move_selection_better,
        ["_"] = actions.toggle_selection + actions.move_selection_worse,
        -- smart means it sends everything if nothing is selected 💃
        ["Q"] = actions.smart_send_to_qflist + actions.open_qflist,
        ["dd"] = remove_selected,
      },
      i = {
        -- map actions.which_key to <C-h> (default: <C-/>)
        -- actions.which_key shows the mappings for your picker,
        -- e.g. git_{create, delete, ...}_branch for the git_branches picker
        ["<C-/>"] = actions.which_key,
        ["<esc>"] = actions.close,
        ["<C-q>"] = actions.smart_send_to_qflist + actions.open_qflist,
        ['<C-s>'] = require("telescope.actions.layout").toggle_preview,
        ["<C-x>"] = remove_selected
      }
    }
  },
  pickers = {
    buffers = {
      mappings = {
        n = {
            ['<c-d>'] = require('telescope.actions').delete_buffer
        }
      }
    }
  },
}
telescope.load_extension('fzf')
telescope.load_extension('buffer_lines')

local builtin = require('telescope.builtin')

local function tmux_to_quickfix(lines)
  local tslime = vim.g.tslime
  local target_pane = tslime['session'] .. ':' .. tslime['window'] .. '.' .. tslime['pane']
  -- TODO: Search for an optional expression to mark the first line we're interested to copy
  local cmd = string.format("/home/andre/dotfiles/get_lines_from_tmux_marked_pane.sh %d %s", lines or 200, target_pane)
  print(string.format("Running this command: '%s'", cmd))

  local results = vim.fn.systemlist(cmd)

  local qf_entries = {}
  for _, line in ipairs(results) do
    table.insert(qf_entries, { text = line })
  end

  vim.fn.setqflist(qf_entries, 'r')
  vim.cmd('copen')
end

vim.keymap.set('n', '<leader>r', builtin.oldfiles, { desc = 'Recently opened files', noremap = true })
vim.keymap.set('n', '<leader>TT', builtin.tags, { desc = '[G]o to C[T]ags (telescope)', noremap = true })
vim.keymap.set('n', '<leader>TE', tmux_to_quickfix, { desc = 'Tmux pane', noremap = true })
vim.keymap.set('n', '::', ':Tmux ', { noremap = true })

require('onedark').setup()

local lsp_status = require('lsp-status')
lsp_status.register_progress()

lsp_status.config({
  kind_labels = kind_labels,
  indicator_errors = "?",
  indicator_warnings = "!",
  indicator_info = "i",
  indicator_hint = "?",
  -- the default is a wide codepoint which breaks absolute and relative
  -- line counts if placed before airline's Z section
  status_symbol = "",
})

local cmp = require('cmp')
local cmp_ultisnips_mappings = require("cmp_nvim_ultisnips.mappings")

cmp.setup({
  snippet = {
    -- REQUIRED - you must specify a snippet engine
    expand = function(args)
      vim.fn["UltiSnips#Anon"](args.body) -- For `ultisnips` users.
    end,
  },
  window = {
    -- completion = cmp.config.window.bordered(),
    -- documentation = cmp.config.window.bordered(),
  },
  mapping = cmp.mapping.preset.insert({
    ["<Tab>"] = cmp.mapping(
      function(fallback)
        if cmp.visible() then
          cmp.select_next_item()
        else
          cmp_ultisnips_mappings.expand_or_jump_forwards(fallback)
        end
      end,
      { "i", "s" }
    ),
    ["<S-Tab>"] = cmp.mapping(
      function(fallback)
        if cmp.visible() then
          cmp.select_prev_item()
        else
          cmp_ultisnips_mappings.jump_backwards(fallback)
        end
      end,
      { "i", "s" }
    ),
    ['<C-b>'] = cmp.mapping.scroll_docs(-4),
    ['<C-f>'] = cmp.mapping.scroll_docs(4),
    -- C-Space already "fixes" the current list, to allow further refining
    -- ['<C-Space>'] = cmp.mapping.complete(),
    ['<C-e>'] = cmp.mapping.abort(),
    -- Accept currently selected item. Set `select` to `false` to only confirm explicitly selected items.
    ['<CR>'] = cmp.mapping.confirm({ select = true }),
  }),
  sources = cmp.config.sources({
    { name = 'nvim_lsp_signature_help' },
    { name = 'emoji' },
    {
       name = 'buffer',
       option = {
         get_bufnrs = function()
           return vim.api.nvim_list_bufs()
         end
       }
    },
    { name = 'nvim_lsp' },
    { name = 'ultisnips' }, -- For ultisnips users.
    { name = 'treesitter' },
    { name = 'buffer' }
    -- {
    --   name = 'tags',
    --   option = {
    --     -- this is the default options, change them if you want.
    --     -- Delayed time after user input, in milliseconds.
    --     complete_defer = 100,
    --     -- Max items when searching `taglist`.
    --     max_items = 10,
    --     -- The number of characters that need to be typed to trigger
    --     -- auto-completion.
    --     keyword_length = 3,
    --     -- Use exact word match when searching `taglist`, for better search performance.
    --     exact_match = false,
    --     -- Prioritize searching result for current buffer.
    --     current_buffer_only = false,
    --   },
    -- }
  })
})

require("cmp_nvim_ultisnips").setup {
  -- filetype_source = "ultisnips_default",
  filetype_source = "treesitter",
  show_snippets = "expandable",
}

-- Use buffer source for `/` and `?` (if you enabled `native_menu`, this won't work anymore).
cmp.setup.cmdline({ '/', '?' }, {
  mapping = cmp.mapping.preset.cmdline(),
  sources = {
    { name = 'buffer' }
  }
})

-- Use cmdline & path source for ':' (if you enabled `native_menu`, this won't work anymore).
cmp.setup.cmdline(':', {
  mapping = cmp.mapping.preset.cmdline(),
  sources = cmp.config.sources({
    { name = 'path' }
  }, {
    { name = 'cmdline' }
  })
})

local lspconfig = require('lspconfig')

-- Set up lspconfig for Expert
vim.lsp.config('expert', {
    cmd = { '/home/andre/projs/personal/expert_linux_amd64', '--stdio' },
})

vim.lsp.config('dexter', {
  cmd = { 'dexter', 'lsp' },
  root_markers = { '.dexter.db', '.git', 'mix.exs' },
  filetypes = { 'elixir', 'eelixir' },
})

vim.lsp.enable('dexter')

-- URL handling
if vim.fn.has "mac" == 1 then
    vim.keymap.set("n", "gx", '<Cmd>call jobstart(["open", expand("<cfile>")], {"detach": v:true})<CR>', attach_opts)
elseif vim.fn.has "unix" == 1 then
    vim.keymap.set(
        "n",
        "gx",
        '<Cmd>call jobstart(["xdg-open", expand("<cfile>")], {"detach": v:true})<CR>',
        attach_opts
    )
else
    vim.keymap.set("n", "gx", function()
        print "Error: gx is not supported on this OS!"
    end, attach_opts)
end

require("trouble").setup {
-- your configuration comes here
-- or leave it empty to use the default settings
-- refer to the configuration section below
}

require'treesitter-context'.setup{
  enable = true,
  max_lines = 2, -- How many lines the window should span. Values <= 0 mean no limit.
  min_window_height = 0, -- Minimum editor window height to enable context. Values <= 0 mean no limit.
  line_numbers = true,
  multiline_threshold = 20, -- Maximum number of lines to show for a single context
  trim_scope = 'outer', -- Which context lines to discard if `max_lines` is exceeded. Choices: 'inner', 'outer'
  mode = 'cursor',  -- Line used to calculate context. Choices: 'cursor', 'topline'
  -- Separator between context and content. Should be a single character string, like '-'.
  -- When separator is set, the context will only show up when there are at least 2 lines above cursorline.
  separator = nil,
  zindex = 20, -- The Z-index of the context window
  on_attach = nil, -- (fun(buf: integer): boolean) return false to disable attaching
}

-- from https://github.com/neovim/neovim/discussions/28010#discussioncomment-10187140
function my_paste(reg)
    return function(lines)
        local content = vim.fn.getreg('"')
        return vim.split(content, '\n')
    end
end

if (os.getenv('SSH_TTY') ~= nil) then
    vim.g.clipboard = {
      name = 'OSC 52',
      copy = {
        ['+'] = require('vim.ui.clipboard.osc52').copy('+'),
        ['*'] = require('vim.ui.clipboard.osc52').copy('*'),
      },
      paste = {
        ["+"] = my_paste("+"),
        ["*"] = my_paste("*"),
    },
}
end

function my_git_status()
  local original_pwd = vim.fn.getcwd()

  local function has_git(path)
    local git = path .. "/.git"
    return vim.fn.isdirectory(git) == 1 or vim.fn.filereadable(git) == 1
  end

  if has_git(original_pwd) then
    vim.cmd("Git")
    return
  end

  local found_dir = nil
  local current = original_pwd
  for _ = 1, 2 do
    current = vim.fn.fnamemodify(current, ":h")
    if has_git(current) then
      found_dir = current
      break
    end
  end

  if not found_dir then
    vim.notify("No .git found within 2 levels above " .. original_pwd,
vim.log.levels.WARN)
    return
  end

  vim.cmd("cd " .. vim.fn.fnameescape(found_dir))
  vim.cmd("Git")
  vim.cmd("cd " .. vim.fn.fnameescape(original_pwd))
end

require('lualine').setup({
  sections = {
    lualine_a = {'mode'},
    lualine_b = {'diff', 'diagnostics', 'lsp_status'},
    lualine_c = {'filename'},
    lualine_x = {'encoding', 'fileformat', 'filetype'},
    lualine_y = {'progress'},
    lualine_z = {'location'}
  }
})
