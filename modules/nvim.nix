{
  self,
  lib,
  vimPlugins,
  neovim-unwrapped,
  gitMinimal,
  lua-language-server,
  nixd,
  nixfmt,
  ruff,
  ty,
  zls,
  zig,
  wrapNeovimUnstable,
  wrapGit ? false,
  ...
}:

let
  luaRcContent = builtins.readFile (self + /dotfiles/nvim.lua);

  plugins =
    let
      tsPlugins = p: [
        p.bash
        p.nix
        p.python
        p.sql
        p.zig
      ];
    in
    [
      (vimPlugins.nvim-treesitter.withPlugins tsPlugins)
      vimPlugins.nvim-treesitter-textobjects
      vimPlugins.blink-cmp
      vimPlugins.fzf-lua
      vimPlugins.gitsigns-nvim
      vimPlugins.gitutils-nvim
      vimPlugins.kanagawa-nvim
      vimPlugins.oil-nvim
      vimPlugins.nvim-web-devicons
    ];

  lspWrapped.extraPkgs = [
    ty
    ruff
    nixd
    nixfmt
    lua-language-server
    zig
    zls
  ];

  gitWrapped = {
    extraPkgs = [ gitMinimal ];
    runtimeScript = ''
      git config user.name &>/dev/null ||
        export GIT_AUTHOR_NAME='placeholder' \
               GIT_COMMITTER_NAME='placeholder'
      git config user.email &>/dev/null ||
        export GIT_AUTHOR_EMAIL='place@holder.com' \
               GIT_COMMITTER_EMAIL='place@holder.com'
    '';
  };

  wrapperArgs =
    let
      extraPath = [
        "--prefix"
        "PATH"
        ":"
        (lib.makeBinPath (lspWrapped.extraPkgs ++ lib.optionals wrapGit gitWrapped.extraPkgs))
      ];
      runtimeScripts = lib.optionals wrapGit [
        "--run"
        gitWrapped.runtimeScript
      ];
    in
    extraPath ++ runtimeScripts;

in
wrapNeovimUnstable neovim-unwrapped {
  inherit luaRcContent plugins wrapperArgs;
}
