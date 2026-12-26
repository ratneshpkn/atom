{ config, pkgs, lib, flakeRoot, ... }:
let
  atomThemeDir = "${config.home.homeDirectory}/.config/atom/theme";
  btopThemed = pkgs.writeShellScriptBin "btop" ''
    theme_dir="${atomThemeDir}/active"
    if [ -d "$theme_dir" ]; then
      exec ${pkgs.btop}/bin/btop --themes-dir "$theme_dir" "$@"
    fi
    exec ${pkgs.btop}/bin/btop "$@"
  '';
  tokens = builtins.fromTOML (builtins.readFile ./config/theme/tokens.toml);
  sem = tokens.semantic;
in
{
  home.stateVersion  = "25.11";

  home.sessionPath = [ "$HOME/.config/scripts" "$HOME/.local/bin" ];

  home.sessionVariables = {
    TERMINAL = "ghostty";
    EDITOR   = "vim";
    XCOMPOSEFILE = "$HOME/.XCompose";
    FZF_DEFAULT_OPTS = "--color=bg+:${sem.surface_raised},bg:${sem.bg},spinner:${sem.accent},hl:${sem.accent},fg:${sem.text},header:${sem.text_muted},info:${sem.accent},pointer:${sem.accent},marker:${sem.success},fg+:${sem.text},prompt:${sem.accent},hl+:${sem.accent},border:${sem.border}";
  };

  gtk = let
    velvetCss = ''
      /* Velvet — generated from nixos/config/theme/tokens.toml */
      @define-color accent_color ${sem.accent};
      @define-color accent_bg_color ${sem.accent};
      @define-color accent_fg_color ${sem.on_accent};
      @define-color destructive_color ${sem.error};
      @define-color destructive_bg_color ${sem.accent_wine};
      @define-color destructive_fg_color ${sem.on_accent};
      @define-color success_color ${sem.success};
      @define-color warning_color ${sem.warning};
      @define-color error_color ${sem.error};
      @define-color window_bg_color ${sem.bg};
      @define-color window_fg_color ${sem.text};
      @define-color view_bg_color ${sem.surface};
      @define-color view_fg_color ${sem.text};
      @define-color headerbar_bg_color ${sem.surface};
      @define-color headerbar_fg_color ${sem.text};
      @define-color headerbar_border_color ${sem.hairline};
      @define-color card_bg_color ${sem.surface_raised};
      @define-color card_fg_color ${sem.text};
      @define-color popover_bg_color ${sem.surface_raised};
      @define-color popover_fg_color ${sem.text};
      @define-color sidebar_bg_color ${sem.surface};
      @define-color sidebar_fg_color ${sem.text};
      @define-color secondary_sidebar_bg_color ${sem.bg};
      @define-color secondary_sidebar_fg_color ${sem.text_muted};

      button.suggested-action,
      switch:checked {
        background-image: linear-gradient(135deg, ${sem.accent} 0%, ${sem.accent_mid} 55%, ${sem.accent_wine} 100%);
        color: ${sem.on_accent};
      }
      button.suggested-action:hover {
        background-image: linear-gradient(135deg, ${sem.accent_hover} 0%, ${sem.accent_hover_mid} 55%, ${sem.accent_hover_wine} 100%);
      }
      tooltip,
      tooltip.background {
        background-color: ${sem.bg_translucent};
        color: ${sem.text};
        border: 1px solid ${sem.hairline};
        border-radius: 8px;
      }
    '';
  in {
    enable = true;
    theme = {
      package = pkgs.adw-gtk3;
      name = "adw-gtk3-dark";
    };
    gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
    gtk4.theme = null;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = 1;
    gtk3.extraCss = velvetCss;
    gtk4.extraCss = velvetCss;
  };

  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    gtk-theme = "adw-gtk3-dark";
  };

  home.pointerCursor = {
    enable  = true;
    package = pkgs.bibata-cursors;
    name    = "Bibata-Modern-Ice";
    size    = 24;
    gtk.enable = true;
  };

  home.packages = with pkgs; [
    # hyprland ecosystem
    hyprlock
    hypridle
    hyprpicker
    hyprpaper
    swaybg

    # bar / notifications / launchers
    waybar
    quickshell
    swaynotificationcenter
    rofi
    walker
    elephant

    # clipboard + screenshot pipeline
    wl-clipboard
    cliphist
    wtype
    grim
    slurp
    satty
    wayfreeze
    imagemagick

    # audio / network / bt TUIs
    pamixer
    playerctl
    wiremix
    bluetui
    util-linux  # rfkill lives here

    # power / brightness
    power-profiles-daemon
    brightnessctl
    ddcutil

    # apps
    ghostty
    (pkgs.symlinkJoin {
      name = "strata";
      paths = [ (pkgs.callPackage ./packages/strata.nix { }) pkgs.gvfs ];
    })
    libreoffice
    brave
    google-chrome
    localsend
    qbittorrent
    mpv
    just
    zoxide
    docker-compose
    nodejs_latest
    yarn
    bun
    python3
    uv
    claude-code

    # GTK / Qt theme pickers
    nwg-look
    libsForQt5.qt5ct
    kdePackages.qt6ct
    libsForQt5.qtstyleplugin-kvantum
    kdePackages.qtstyleplugin-kvantum

    # CLI utilities
    btopThemed
    fzf
    jq
    unzip
    wget
    curl
    xdg-terminal-exec
    libsecret
    udiskie
    squashfsTools
  ];

  systemd.user.services.polkit-gnome = {
    Unit = {
      Description = "polkit-gnome-authentication-agent-1";
      PartOf = [ "graphical-session.target" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
    };
  };

  systemd.user.services.udiskie = {
    Unit = {
      Description = "udiskie removable-media auto-mounter";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.udiskie}/bin/udiskie --automount --notify --no-tray";
      Restart = "on-failure";
    };
  };

  systemd.user.services.elephant = {
    Unit = {
      Description = "Elephant launcher backend for Walker";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.elephant}/bin/elephant";
      Restart = "on-failure";
      RestartSec = 1;
    };
  };

  systemd.user.services.walker = {
    Unit = {
      Description = "Walker application launcher service";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" "elephant.service" ];
      Wants = [ "elephant.service" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.walker}/bin/walker --gapplication-service";
      Restart = "on-failure";
      RestartSec = 1;
    };
  };

  # Automatically register/remove ~/Apps/*.AppImage in ~/.local/share/applications/ for Walker
  systemd.user.services.sync-appimages = {
    Unit = {
      Description = "Sync ~/Apps/*.AppImage desktop entries for Walker";
      After = [ "graphical-session.target" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "oneshot";
      Environment = "PATH=${lib.makeBinPath [ pkgs.python3 pkgs.squashfsTools pkgs.coreutils ]}";
      ExecStart = "${config.home.homeDirectory}/.config/scripts/sync-appimages";
    };
  };

  systemd.user.paths.sync-appimages = {
    Unit = {
      Description = "Watch ~/Apps for added or removed AppImages";
    };
    Path = {
      PathChanged = "%h/Apps";
      MakeDirectory = true;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Event-driven Hyprland workspace/window session saver (listens on .socket2.sock, 0% idle CPU)
  systemd.user.services.hypr-session-watch = {
    Unit = {
      Description = "Watch Hyprland window events and save workspace session";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "simple";
      ExecStart = "${config.home.homeDirectory}/.config/scripts/hypr-session watch";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };

  xdg.configFile = let
    repoLink = name:
      config.lib.file.mkOutOfStoreSymlink "${flakeRoot}/config/${name}";
  in (lib.genAttrs
    [ "hypr" "waybar" "quickshell" "rofi" "walker" "swaync" "ghostty" "btop" "scripts" "uwsm" ]
    (name: { source = repoLink name; })) // {
    # Strata reads custom themes from ~/.config/strata/themes; keep its mutable
    # settings.toml/tabs.toml local and point the active theme at generated tokens.
    "strata/themes/velvet.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.config/atom/theme/active/strata.toml";
    # OpenCode V2 custom theme rendered from the same Velvet tokens.
    "opencode/cli.json".source = repoLink "opencode/cli.json";
    "opencode/themes/velvet.json".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.config/atom/theme/active/opencode.json";
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    history.size = 10000;
    initContent = ''
      eval "$(zoxide init zsh)"
    '';
  };

  # Render design-token outputs to ~/.config/atom/theme/active
  home.activation.themeRender = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${pkgs.python3}/bin/python3 ${config.home.homeDirectory}/.config/scripts/theme-render || true
  '';

  # Starship prompt styled in Velvet (tokens.toml)
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      add_newline = false;
      format = "[](${sem.accent})$directory[](fg:${sem.accent} bg:${sem.surface_raised})$git_branch$git_status[](fg:${sem.surface_raised}) ";
      right_format = "$nodejs";

      directory = {
        style = "fg:${sem.text} bg:${sem.accent}";
        format = "[$path]($style)";
        truncation_length = 1;
        truncate_to_repo = false;
      };

      git_branch = {
        style = "fg:${sem.text_muted} bg:${sem.surface_raised}";
        symbol = "";
        format = "[ $branch]($style)";
      };

      git_status = {
        style = "fg:${sem.warning} bg:${sem.surface_raised}";
        format = "([$all_status$ahead_behind]($style))";
        ahead = "[ ⇡\${count}](fg:${sem.info} bg:${sem.surface_raised})";
        behind = "[ ⇣\${count}](fg:${sem.info} bg:${sem.surface_raised})";
        staged = "[ +\${count}](fg:${sem.success} bg:${sem.surface_raised})";
        modified = "[ ~\${count}](fg:${sem.warning} bg:${sem.surface_raised})";
        untracked = "[ ?\${count}](fg:${sem.accent} bg:${sem.surface_raised})";
        deleted = "[ ✘\${count}](fg:${sem.error} bg:${sem.surface_raised})";
        stashed = "[ \$\${count}](fg:${sem.accent_mid} bg:${sem.surface_raised})";
      };

      nodejs = {
        style = "fg:${sem.bg} bg:${sem.peach}";
        symbol = " ";
        format = "[](fg:${sem.peach})[$symbol$version]($style)[](fg:${sem.peach})";
      };

    };
  };

  programs.home-manager.enable = true;
}
