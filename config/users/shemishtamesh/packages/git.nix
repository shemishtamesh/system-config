{ pkgs, shared, ... }:
{
  home.packages = with pkgs; [
    gitleaks
    git-filter-repo
    gh
  ];
  programs = {
    git = {
      enable = true;
      settings = {
        user = {
          name = "shemishtamesh";
          email = "shemishtamail@gmail.com";
        };
        alias = {
          a = "add";
          b = "branch";
          w = "worktree";
          wa = "worktree add";
          wr = "worktree remove";
          wl = "worktree list";
          c = "commit";
          cm = "commit --message";
          ca = "commit --all";
          cam = "commit --all --message";
          cp = "!f() { if [ -n \"$1\" ]; then git commit --message \"$1\"; else git commit; fi; git push; }; f";
          cap = "!f() { if [ -n \"$1\" ]; then git commit --all --message \"$1\"; else git commit --all; fi; git push; }; f";
          ch = "checkout";
          cl = "clone";
          clb = "!${shared.scripts.git_clone_bare}";
          d = "diff";
          ds = "diff --compact-summary";
          dt = "difftool";
          f = "fetch";
          i = "init";
          l = "log --all --decorate --oneline --graph --pretty=format:'%C(yellow)%h %C(green)%an %C(blue)%ar %C(magenta)%D %C(white)%s'";
          m = "merge";
          mt = "mergetool";
          p = "pull";
          ps = "push";
          r = "reset";
          rb = "rebase";
          rm = "remote";
          rt = "remote";
          s = "status";
          sh = "stash";
          sw = "switch";
        };
        merge = {
          tool = "nvimdiff";
          conflictstyle = "diff3";
        };
        mergetool.keepBackup = false;
        mergetool.prompt = false;
        diff = {
          tool = "nvimdiff";
          colorMoved = "default";
          jupytext.textconv = "${pkgs.python3Packages.jupytext}/bin/jupytext --to py:percent --output -";
        };
        difftool.prompt = false;
        init.defaultBranch = "main";
        core = {
          editor = "nvim";
          compression = 9;
          whitespace = "error";
          preloadindex = true;
        };
        pull.ff = "only";
        "url \"git@github.com:/\"".insteadOf = "gh:";
        "url \"git@github.com:shemishtamesh/\"".insteadOf = "me:";
        status = {
          short = true;
          branch = true;
          showStash = true;
          showUntrackedFiles = "all";
        };
        commit.verbose = true;
        branch.sort = "-committerdate";
        tag.sort = "-taggerdate";
        remote.pushDefault = "origin";
        push.autoSetupRemote = "true";
      };
      attributes = [ "*.ipynb diff=jupytext" ];
      ignores = [
        ".venv"
        ".envrc"
        ".direnv"
        ".claude"
        ".pi"
        "*.generated-jupytext.*"
        ".worktrees"
        ".databrickscfg"
        ".databricks"
      ];
      hooks.pre-commit =
        pkgs.writeScript "pre-commit-script" # sh
          ''
            ${pkgs.gitleaks}/bin/gitleaks git \
                --no-banner \
                --staged \
                --verbose \
                --redact \
                --log-level warn
          '';
      signing.format = null;
    };
    delta = {
      enable = true;
      options = {
        navigate = true;
        side-by-side = true;
      };
      enableGitIntegration = true;
    };
  };
}
