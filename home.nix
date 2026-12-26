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

  theme = {
    enable = true;
    outputDir = "${config.home.homeDirectory}/.config/atom/theme/active";
    wallpaperFile = "${config.home.homeDirectory}/.config/atom/theme/currentwallpaper.png";
    gtk.enable = true;
    fzf.enable = true;
    starship.enable = true;
    strata.enable = true;
    opencode.enable = true;
  };

  home.sessionPath = [ "$HOME/.config/scripts" "$HOME/.local/bin" ];

  home.sessionVariables = {
    TERMINAL = "ghostty";
    EDITOR   = "vim";
    XCOMPOSEFILE = "$HOME/.XCompose";
  };

  gtk = {
    enable = true;
    theme = {
      package = pkgs.adw-gtk3;
      name = "adw-gtk3-dark";
    };
    gtk4.theme = null;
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
    obsidian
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
    libnotify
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

  # Periodically check whether flake.lock is behind nixpkgs/home-manager upstream
  systemd.user.services.nixos-update-check = {
    Unit = {
      Description = "Check for NixOS and home-manager updates";
    };
    Service = {
      Type = "oneshot";
      Environment = "PATH=${lib.makeBinPath [ pkgs.bash pkgs.curl pkgs.git pkgs.jq pkgs.libnotify pkgs.coreutils ]}";
      ExecStart = "${config.home.homeDirectory}/.config/scripts/nixos-update-check check";
    };
  };

  systemd.user.timers.nixos-update-check = {
    Unit.Description = "Periodically check for NixOS and home-manager updates";
    Timer = {
      OnCalendar = "*-*-* 00,06,12,18:00:00";
      OnStartupSec = "1m";
      Persistent = true;
      RandomizedDelaySec = "15m";
    };
    Install.WantedBy = [ "timers.target" ];
  };

  xdg.configFile = let
    repoLink = name:
      config.lib.file.mkOutOfStoreSymlink "${flakeRoot}/config/${name}";
  in lib.genAttrs
    [ "hypr" "waybar" "quickshell" "rofi" "walker" "swaync" "ghostty" "btop" "scripts" "uwsm" ]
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

  programs.home-manager.enable = true;
}
