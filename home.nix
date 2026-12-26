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
in
{
  home.stateVersion  = "25.11";


  home.sessionPath = [ "$HOME/.config/scripts" "$HOME/.local/bin" ];

  home.sessionVariables = {
    TERMINAL = "ghostty";
    EDITOR   = "vim";
    XCOMPOSEFILE = "$HOME/.XCompose";
    FZF_DEFAULT_OPTS = "--color=bg+:#1d2029,bg:#15171d,spinner:#7c3aed,hl:#7c3aed,fg:#f3f1f5,header:#a7abc0,info:#7c3aed,pointer:#7c3aed,marker:#a6e3a1,fg+:#f3f1f5,prompt:#7c3aed,hl+:#7c3aed,border:#2e3242";
  };

  gtk = let
    velvetCss = ''
      /* Velvet (Catppuccin Mocha) */
      @define-color accent_color #7c3aed;
      @define-color accent_bg_color #7c3aed;
      @define-color accent_fg_color #ffffff;
      @define-color destructive_color #f38ba8;
      @define-color destructive_bg_color #9e1828;
      @define-color destructive_fg_color #ffffff;
      @define-color success_color #a6e3a1;
      @define-color warning_color #f9e2af;
      @define-color error_color #f38ba8;
      @define-color window_bg_color #15171d;
      @define-color window_fg_color #f3f1f5;
      @define-color view_bg_color #101218;
      @define-color view_fg_color #f3f1f5;
      @define-color headerbar_bg_color #101218;
      @define-color headerbar_fg_color #f3f1f5;
      @define-color headerbar_border_color rgba(243, 241, 245, 0.12);
      @define-color card_bg_color #1d2029;
      @define-color card_fg_color #f3f1f5;
      @define-color popover_bg_color #1d2029;
      @define-color popover_fg_color #f3f1f5;
      @define-color sidebar_bg_color #101218;
      @define-color sidebar_fg_color #f3f1f5;
      @define-color secondary_sidebar_bg_color #15171d;
      @define-color secondary_sidebar_fg_color #a7abc0;

      button.suggested-action,
      switch:checked {
        background-image: linear-gradient(135deg, #7c3aed 0%, #881b56 55%, #9e1828 100%);
        color: #ffffff;
      }
      button.suggested-action:hover {
        background-image: linear-gradient(135deg, #8b5cf6 0%, #9d1e63 55%, #b81d2f 100%);
      }
      tooltip,
      tooltip.background {
        background-color: rgba(21, 23, 29, 0.96);
        color: #f3f1f5;
        border: 1px solid rgba(243, 241, 245, 0.12);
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

  # Tell xdg-desktop-portal, browsers (Chrome/Brave/Firefox), Electron & GTK3/4 apps to prefer dark mode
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
    localsend
    # Optional apps (install later via install-ai-tools.sh or uncomment here):
    # google-chrome
    # obsidian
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

    # GTK / Qt theme config GUIs.  Themes are NOT installed declaratively here —
    # use these tools (or `nix-env`/add packages later) to pick one at runtime.
    #   nwg-look          -> GTK theme/icon/cursor/font picker
    #   qt5ct / qt6ct     -> Qt5/Qt6 platform-theme picker (style + palette + icons)
    #   kvantummanager    -> Kvantum SVG-style picker (comes with qtstyleplugin-kvantum)
    nwg-look
    libsForQt5.qt5ct
    kdePackages.qt6ct
    libsForQt5.qtstyleplugin-kvantum
    kdePackages.qtstyleplugin-kvantum

    # CLI niceties carried over from the Arch list
    btopThemed
    fzf
    jq
    unzip
    wget
    curl
    xdg-terminal-exec

    # auth / secrets client lib
    libsecret

    # removable-media auto-mount daemon (user-session side; pairs with
    # services.udisks2 in configuration.nix). Started by the systemd user unit
    # below, which UWSM hooks onto graphical-session.target.
    udiskie

    # Used by sync-appimages to extract .desktop metadata & icons from ~/Apps/*.AppImage
    squashfsTools
  ];

  # Polkit authentication agent (replaces the Arch autostart.conf exec-once line).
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

  # USB / removable-media auto-mount. Pairs with services.udisks2 in
  # configuration.nix. graphical-session.target is raised by UWSM at session
  # start — bare Hyprland would NOT raise it, so this unit only fires under
  # the "Hyprland (UWSM)" SDDM session.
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

  # Walker launcher backend + GApplication daemon (auto-restarts on crash, logs to journalctl --user)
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

  xdg.configFile = let
    repoLink = name:
      config.lib.file.mkOutOfStoreSymlink "${flakeRoot}/config/${name}";
  in (lib.genAttrs
    [ "hypr" "waybar" "quickshell" "rofi" "walker" "swaync" "ghostty" "btop" "scripts" "uwsm" ]
    (name: { source = repoLink name; })) // {
    # Symlink only themes/ so Strata can still write mutable settings.toml & tabs.toml
    "strata/themes".source = repoLink "strata/themes";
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

  # Starship prompt styled in Velvet (Catppuccin Mocha)
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      add_newline = false;
      format = "[](#7c3aed)$directory[](fg:#7c3aed bg:#1d2029)$git_branch$git_status[](fg:#1d2029) ";
      right_format = "$nodejs";

      directory = {
        style = "fg:#f3f1f5 bg:#7c3aed";
        format = "[$path]($style)";
        truncation_length = 1;
        truncate_to_repo = false;
      };

      git_branch = {
        style = "fg:#a7abc0 bg:#1d2029";
        symbol = "";
        format = "[ $branch]($style)";
      };

      git_status = {
        style = "fg:#f9e2af bg:#1d2029";
        format = "([$all_status$ahead_behind]($style))";
        ahead = "[ ⇡\${count}](fg:#89b4fa bg:#1d2029)";
        behind = "[ ⇣\${count}](fg:#89b4fa bg:#1d2029)";
        staged = "[ +\${count}](fg:#a6e3a1 bg:#1d2029)";
        modified = "[ ~\${count}](fg:#f9e2af bg:#1d2029)";
        untracked = "[ ?\${count}](fg:#7c3aed bg:#1d2029)";
        deleted = "[ ✘\${count}](fg:#f38ba8 bg:#1d2029)";
        stashed = "[ \$\${count}](fg:#881b56 bg:#1d2029)";
      };

      nodejs = {
        style = "fg:#15171d bg:#fab387";
        symbol = " ";
        format = "[](fg:#fab387)[$symbol$version]($style)[](fg:#fab387)";
      };

    };
  };

  programs.home-manager.enable = true;
}
