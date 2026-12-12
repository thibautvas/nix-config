local plugins = {
  ["blink.cmp"] = "saghen",
  ["blink.lib"] = "saghen",
  ["fzf-lua"] = "ibhagwan",
  ["gitsigns.nvim"] = "lewis6991",
  ["gitutils.nvim"] = "thibautvas",
  ["kanagawa.nvim"] = "rebelot",
  ["nvim-web-devicons"] = "nvim-tree",
  ["oil.nvim"] = "stevearc",
}

local urls = {}
for plugin, author in pairs(plugins) do
  table.insert(urls, ("https://github.com/%s/%s"):format(author, plugin))
end
local ok = pcall(function()
  vim.pack.add(urls)
end)

if not ok then
  local exclude = {
    ["blink.cmp"] = true,
    ["blink.lib"] = true,
  }
  for plugin in pairs(plugins) do
    if not exclude[plugin] then
      pcall(vim.cmd.packadd, plugin)
    end
  end
end

vim.opt.timeoutlen = 300
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.guicursor = ""
vim.opt.cursorline = true
vim.opt.number = true
vim.opt.wrap = false
vim.opt.signcolumn = "yes"
vim.opt.laststatus = 0
vim.opt.scrolloff = 2
vim.api.nvim_create_autocmd("TextYankPost", {
  group = vim.api.nvim_create_augroup("highlight-yank", { clear = true }),
  callback = function()
    vim.highlight.on_yank()
  end,
})
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.inccommand = "split"
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smartcase = true

vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.keymap.set("n", "<C-d>", "<C-d>zz", { desc = "half page down and center" })
vim.keymap.set("n", "<C-u>", "<C-u>zz", { desc = "half page up and center" })
vim.keymap.set("n", "n", "nzzzv", { desc = "next result and center" })
vim.keymap.set("n", "N", "Nzzzv", { desc = "previous result and center" })
vim.keymap.set("n", "<Esc>", "<Cmd>nohlsearch<CR>", { desc = "clear highlights" })
vim.keymap.set("v", "<leader>y", '"+y', { desc = "yank to system clipboard" })
vim.keymap.set("t", "<Esc>", "<C-\\><C-n>", { desc = "escape out of terminal mode" })


-- lsp
vim.diagnostic.config({ virtual_text = true })
local servers = {
  ty = {
    cmd = { "ty", "server" },
    filetypes = { "python" },
  },
  ruff = {
    cmd = { "ruff", "server" },
    filetypes = { "python" },
  },
  nixd = {
    cmd = { "nixd" },
    filetypes = { "nix" },
  },
  lua_ls = {
    cmd = { "lua-language-server" },
    filetypes = { "lua" },
    root_markers = { ".luarc.json", ".git" },
    settings = {
      Lua = {
        format = { enable = true },
      },
    },
  },
}
if vim.lsp.config then
  for name, config in pairs(servers) do
    vim.lsp.config(name, config)
    vim.lsp.enable(name)
  end
end

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client.server_capabilities.documentFormattingProvider then
      return
    end
    vim.api.nvim_create_autocmd("BufWritePre", {
      group = vim.api.nvim_create_augroup("LspFormat." .. args.buf, { clear = true }),
      buffer = args.buf,
      callback = function()
        vim.lsp.buf.format({
          bufnr = args.buf,
          id = client.id,
        })
      end,
    })
  end,
})


-- treesitter
vim.api.nvim_create_autocmd("FileType", {
  callback = function()
    pcall(vim.treesitter.start)
  end,
})

local function find_node(spec)
  local node = vim.treesitter.get_node()
  local target = nil
  local s, e = vim.fn.getpos("v"), vim.fn.getpos(".")
  while node do
    if vim.list_contains(spec[1], node:type()) then
      target = spec[2] and node:field(spec[2])[1] or node
      local sr, sc, er, ec = target:range()
      local selected = s[2] == sr + 1 and s[3] == sc + 1 and e[2] == er + 1 and e[3] == ec
      if not (vim.fn.mode() == "v" and selected) then
        return target
      end
    end
    node = node:parent()
  end
  return target
end

local function select_node(node)
  local sr, sc, er, ec = node:range()
  if vim.fn.mode() ~= "v" then
    vim.cmd.normal({ "v", bang = true })
  end
  vim.api.nvim_win_set_cursor(0, { sr + 1, sc })
  vim.cmd.normal({ "o", bang = true })
  vim.api.nvim_win_set_cursor(0, { er + 1, ec - 1 })
end

local textobjects = {
  sql = {
    iq = { "statement", desc = "inner query" },
    at = { "select", desc = "outer select" },
    it = { "select_expression", desc = "inner select" },
    ac = { "where", desc = "outer where" },
    ic = { "where", "predicate", desc = "inner where" },
  },
}

for lang, types in pairs({
  lua = { "function_declaration", "function_definition" },
  nix = { "function_expression" },
  python = { "function_definition", "lambda" },
}) do
  textobjects[lang] = {
    af = { types, desc = "outer function" },
    ["if"] = { types, "body", desc = "inner function" },
  }
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = vim.tbl_keys(textobjects),
  callback = function(ev)
    for key, spec in pairs(textobjects[ev.match]) do
      vim.keymap.set({ "o", "x" }, key, function()
        select_node(find_node(spec))
      end, { buffer = ev.buf, desc = "Treesitter select " .. spec.desc })
    end
  end,
})


-- plugins
local function init(name, fn)
  local ok, mod = pcall(require, name)
  if ok then
    fn(mod)
  end
end


-- 0.12 experimental feature
init("vim._core.ui2", function(ui2)
  ui2.enable()
end)


-- blink.cmp
init("blink.cmp", function(bc)
  bc.setup({
    fuzzy = { implementation = "prefer_rust" },
  })
end)


-- fzf-lua
init("fzf-lua", function(fl)
  fl.setup({
    winopts = { split = "enew" },
    buffers = {
      winopts = {
        preview = { hidden = true },
      }
    },
    files = {
      cwd_prompt = false,
      winopts = {
        preview = { hidden = true },
      },
    },
    keymap = function()
      local t = {
        builtin = {},
        fzf = { ["ctrl-q"] = "select-all+accept" },
      }
      for key, action in pairs({
        r = "toggle-preview",
        j = "preview-down",
        k = "preview-up",
        d = "preview-page-down",
        u = "preview-page-up",
      }) do
        t.builtin["<C-" .. key .. ">"] = action
        t.fzf["ctrl-" .. key] = action
      end
      return t
    end
  })

  vim.keymap.set("n", "<leader>fd", fl.files, { desc = "FzfLua files" })
  vim.keymap.set("n", "<leader>ff", fl.buffers, { desc = "FzfLua buffers" })
  vim.keymap.set("n", "<leader>fs", fl.git_status, { desc = "FzfLua git status" })
  vim.keymap.set("n", "<leader>fg", fl.live_grep_native, { desc = "FzfLua live grep" })

  local work_dir = vim.env.WORK_DIR or vim.env.HOME .. "/repos"
  vim.keymap.set("n", "<leader>fa", function()
    fl.files({ cwd = work_dir })
  end, { desc = "FzfLua WORK_DIR files" })
end)


-- gitsigns.nvim
init("gitsigns", function(gs)
  for dir, keymap in pairs({
    next = "<M-h>",
    prev = "<M-H>",
  }) do
    vim.keymap.set({ "n", "v" }, keymap, function()
      gs.nav_hunk(dir, { target = "all" }, function()
        vim.cmd("norm! zz")
      end)
    end, { desc = "Gitsigns " .. dir .. " hunk" })
  end

  for action, keymap in pairs({
    stage = "<leader>ha",
    reset = "<leader>hr",
  }) do
    vim.keymap.set("n", keymap, gs[action .. "_hunk"], {
      desc = "Gitsigns " .. action .. " hunk",
    })
    vim.keymap.set("v", keymap, function()
      gs[action .. "_hunk"]({ vim.fn.line("."), vim.fn.line("v") })
    end, { desc = "Gitsigns " .. action .. " hunk (visual)" })
  end

  vim.keymap.set("n", "<leader>hd", gs.preview_hunk_inline, { desc = "Gitsigns diff hunk" })

  vim.keymap.set({ "o", "x" }, "ih", gs.select_hunk, { desc = "Gitsigns select hunk" })
end)


-- gitutils.nvim
init("gitutils", function(gu)
  gu.setup()

  vim.api.nvim_create_autocmd({ "VimEnter", "DirChanged" }, {
    pattern = "*",
    callback = require("gitutils.helpers").refresh_head,
  })

  vim.opt.rulerformat = "%50(%{g:gitutils_head}%= %l,%c%)"

  vim.keymap.set("n", "<leader>hc", gu.commit, { desc = "Gitutils commit" })
  vim.keymap.set("n", "<leader>he", gu.extend, { desc = "Gitutils extend" })
  vim.keymap.set("n", "<leader>hb", gu.checkout, { desc = "Gitutils checkout" })
  vim.keymap.set("n", "<leader>hx", function()
    local rebase_dir = vim.fn.systemlist({ "git", "rev-parse", "--git-path", "rebase-merge" })[1]
    local rebasing = vim.fn.isdirectory(rebase_dir) == 1
    (rebasing and gu.continue or gu.rebase)()
  end, { desc = "Gitutils interactive rebase" })

  vim.keymap.set("n", "<leader>hf", function()
    require("gitsigns").stage_hunk(nil, {}, gu.extend)
  end, { desc = "Gitsigns stage and Gitutils extend" })
  vim.keymap.set("v", "<leader>hf", function()
    require("gitsigns").stage_hunk({ vim.fn.line("."), vim.fn.line("v") }, {}, gu.extend)
  end, { desc = "Gitsigns stage and Gitutils extend" })

  vim.keymap.set("n", "<leader>ht", gu.diffthis, { desc = "Gitutils diff buffer" })
  vim.keymap.set("n", "<leader>hg", gu.diff, { desc = "Gitutils diff repo" })
  vim.keymap.set("n", "]g", function()
    gu.qf_diff("next")
  end, { desc = "Gitutils next diff" })
  vim.keymap.set("n", "[g", function()
    gu.qf_diff("prev")
  end, { desc = "Gitutils prev diff" })
  vim.keymap.set("n", "[s", function()
    gu.diffpast("prev")
  end, { desc = "Gitutils older commit diff" })
  vim.keymap.set("n", "]s", function()
    gu.diffpast("next")
  end, { desc = "Gitutils newer commit diff" })
end)


-- kanagawa.nvim
init("kanagawa", function(kw)
  kw.setup({
    transparent = true,
    statementStyle = { bold = false },
    overrides = function()
      local t = {}
      for _, key in ipairs({
        "ModeMsg",
        "CursorLineNr",
        "Boolean",
        "@keyword.operator",
        "@string.escape",
      }) do
        t[key] = { bold = false }
      end
      for _, key in ipairs({
        "LineNr",
        "SignColumn",
      }) do
        t[key] = { bg = "none" }
      end
      return t
    end,
  })

  vim.cmd.colorscheme("kanagawa")
end)


-- oil.nvim
init("oil", function(ol)
  ol.setup({
    view_options = { show_hidden = true },
    skip_confirm_for_simple_edits = true,
  })

  vim.keymap.set("n", "-", ol.open, { desc = "Oil in parent directory" })
end)
