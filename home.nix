{ config, pkgs, lib, flakeRoot, ... }:
{
  home.stateVersion  = "25.11";


  home.sessionPath = [ "$HOME/.config/scripts" "$HOME/.local/bin" ];

  home.sessionVariables = {
    TERMINAL = "ghostty";
    EDITOR   = "vim";
    XCOMPOSEFILE = "$HOME/.XCompose";
  };

  home.pointerCursor = {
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
    wiremix
    bluetui
    util-linux  # rfkill lives here

    # power / brightness
    power-profiles-daemon
    brightnessctl
    ddcutil

    # apps
    ghostty
    (pkgs.callPackage ./packages/strata.nix { })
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
    btop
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

  xdg.configFile = let
    repoLink = name:
      config.lib.file.mkOutOfStoreSymlink "${flakeRoot}/config/${name}";
  in lib.genAttrs
    [ "hypr" "waybar" "quickshell" "rofi" "swaync" "scripts" "uwsm" ]
    (name: { source = repoLink name; });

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

  # Starship prompt inspired by a Windows Oh My Posh theme.
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      add_newline = false;
      format = "[](#9A348E)$directory[](fg:#9A348E bg:#b1c9d6)$git_branch$git_status[](fg:#b1c9d6) ";
      right_format = "$nodejs";

      directory = {
        style = "fg:#FFFFFF bg:#9A348E";
        format = "[$path]($style)";
        truncation_length = 1;
        truncate_to_repo = false;
      };

      git_branch = {
        style = "fg:#33658A bg:#b1c9d6";
        symbol = "";
        format = "[ $branch]($style)";
      };

      git_status = {
        style = "fg:#CC3802 bg:#b1c9d6";
        format = "([$all_status$ahead_behind]($style))";
        ahead = "[ ⇡\${count}](fg:#33658A bg:#b1c9d6)";
        behind = "[ ⇣\${count}](fg:#33658A bg:#b1c9d6)";
        staged = "[ +\${count}](fg:#048084 bg:#b1c9d6)";
        modified = "[ ~\${count}](fg:#CC3802 bg:#b1c9d6)";
        untracked = "[ ?\${count}](fg:#CC3802 bg:#b1c9d6)";
        deleted = "[ ✘\${count}](fg:#CC3802 bg:#b1c9d6)";
        stashed = "[ \$\${count}](fg:#DA627D bg:#b1c9d6)";
      };

      nodejs = {
        style = "fg:#FFFFFF bg:#FCA17D";
        symbol = " ";
        format = "[](fg:#FCA17D)[$symbol$version]($style)[](fg:#FCA17D)";
      };

    };
  };

  programs.home-manager.enable = true;
}
