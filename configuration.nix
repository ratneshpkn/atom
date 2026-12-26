{ config, pkgs, lib, ... }:
let
  wallpaper = "${config.users.users.r.home}/.config/atom/theme/currentwallpaper.png";
in
{
  theme = {
    sddm = {
      enable = true;
      name = "atom";
      backgroundOwner = "r";
      backgroundGroup = "users";
    };
    grub = {
      enable = true;
      wallpaper =
        if builtins.pathExists wallpaper
        then builtins.path { path = wallpaper; name = "grub-wallpaper.png"; }
        else null;
    };
  };

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    device = "nodev";
    useOSProber = true;
    configurationLimit = 5;
    gfxmodeEfi = "auto";
    # NixOS defaults this to its NixOS-logo bootloader wallpaper; the theme
    # supplies its own desktop-image, so clear the default splash.
    splashImage = null;
  };
  boot.loader.efi = {
    canTouchEfiVariables = true;
    efiSysMountPoint = "/boot";
  };
  boot.supportedFilesystems = [ "ntfs" "exfat" ];
  boot.initrd.compressor = "zstd";

  # 6.18 LTS (MT7922 BT fix requires >= 6.18.33)
  boot.kernelPackages = pkgs.linuxPackages_6_18;
  boot.kernelModules = [ "ntsync" ];
  hardware.enableRedistributableFirmware = true;

  # Avoid multi-GB core dumps stalling the system when browser/Electron tabs crash
  systemd.coredump.settings.Coredump = {
    Storage = "none";
    ProcessSizeMax = 0;
  };

  fileSystems."/mnt/windows" = {
    device = "/dev/disk/by-label/OS";
    fsType = "ntfs3";
    options = [ "rw" "uid=1000" "gid=100" "nofail" "x-systemd.device-timeout=5s" "x-gvfs-show" "x-gvfs-name=Windows" ];
  };

  networking.networkmanager.enable = true;
  systemd.services.NetworkManager-wait-online.enable = false;
  # LocalSend (TCP/UDP 53317)
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];
  networking.firewall.trustedInterfaces = [ "docker0" "br-+" ];
  time.timeZone = "Asia/Kolkata";
  time.hardwareClockInLocalTime = true;

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  # Re-assert BR/EDR page scan after bluetoothd init so classic keyboards (Keychron K8 Pro) reconnect pre-login
  hardware.bluetooth.settings = {
    General = {
      AlwaysPairable = true;
      FastConnectable = true;
    };
  };
  systemd.services.bluetooth-page-scan = {
    description = "Force BR/EDR page scan (connectable) on after bluetoothd init";
    after = [ "bluetooth.service" ];
    bindsTo = [ "bluetooth.service" ];
    wantedBy = [ "bluetooth.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "bluetooth-force-connectable" ''
        for i in $(seq 1 45); do
          if ${pkgs.bluez}/bin/btmgmt --index 0 info 2>/dev/null |
             grep -q 'current settings:.* connectable'; then
            sleep 2
            if ${pkgs.bluez}/bin/btmgmt --index 0 info 2>/dev/null |
               grep -q 'current settings:.* connectable'; then
              exit 0
            fi
          fi
          ${pkgs.bluez}/bin/btmgmt --index 0 connectable on >/dev/null 2>&1
          sleep 1
        done
        echo "connectable still off after 45s" >&2
        exit 1
      '';
    };
  };

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    extraConfig.pipewire."92-low-latency" = {
      "context.properties" = {
        "default.clock.rate" = 48000;
        "default.clock.quantum" = 512;
        "default.clock.min-quantum" = 64;
        "default.clock.max-quantum" = 1024;
      };
    };
  };

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };
  services.printing.enable = true;

  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
    withUWSM = true;
  };

  services.flatpak.enable = true;
  systemd.services.flatpak-repo = {
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.flatpak pkgs.gnugrep ];
    script = ''
      flatpak remotes --columns=name 2>/dev/null | grep -qx flathub && exit 0
      flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true
    '';
  };

  systemd.tmpfiles.rules = [
    "L+ /bin/bash - - - - ${pkgs.bash}/bin/bash"
  ];

  xdg.portal.enable = true;
  security.polkit.enable = true;
  services.gnome.gnome-keyring.enable = true;
  programs.seahorse.enable = true;
  services.power-profiles-daemon.enable = true;
  hardware.i2c.enable = true;
  virtualisation.docker = {
    enable = true;
    enableOnBoot = false;
  };

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/backlight/%k/brightness"
    ACTION=="add", SUBSYSTEM=="leds", KERNEL=="asus::kbd_backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/leds/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/leds/%k/brightness"
  '';

  programs.gamemode = {
    enable = true;
    settings.general = {
      renice = 10;
      inhibit_screensaver = 1;
    };
  };
  services.udisks2 = {
    enable = true;
    settings."mount_options.conf".defaults.ntfs_drivers = "ntfs,ntfs3";
  };
  services.gvfs.enable = true;
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      zlib
      zstd
      stdenv.cc.cc
      curl
      openssl
      attr
      libssh
      bzip2
      libxml2
      acl
      libsodium
      util-linux
      xz
      systemd
      webkitgtk_4_1
      libsoup_3
      gtk3
      alsa-lib
      freetype
      fontconfig
      libx11
      glib.out
      pipewire.jack
    ];
  };
  programs.appimage = {
    enable = true;
    binfmt = true;
    package = pkgs.appimage-run.override {
      extraPkgs = pkgs: [ pkgs.webkitgtk_4_1 pkgs.libsoup_3 ];
    };
  };

  # --- Fonts ---
  fonts.packages = with pkgs; [
    plus-jakarta-sans
    nerd-fonts.jetbrains-mono
    nerd-fonts.caskaydia-mono
    noto-fonts
    noto-fonts-color-emoji
  ];

  environment.sessionVariables = {
    XDG_CURRENT_DESKTOP   = "Hyprland";
    XDG_SESSION_TYPE      = "wayland";
    NIXOS_OZONE_WL        = "1";
    QT_QPA_PLATFORMTHEME  = "qt6ct";
    LIBVA_DRIVER_NAME     = "radeonsi";
  };

  # --- User ---
  programs.zsh.enable = true;
  users.users.r = {
    isNormalUser = true;
    description = "Atom";
    shell = pkgs.zsh;
    extraGroups = [ "networkmanager" "wheel" "video" "i2c" "docker" ];
    packages = with pkgs; [ ];
  };

  services.tailscale.enable = true;

  programs.google-chrome = {
    enable = true;
    commandLineArgs = [
      "--ozone-platform=wayland"
      "--enable-gpu-rasterization"
      "--enable-zero-copy"
      "--enable-features=VaapiVideoDecoder,VaapiIgnoreDriverChecks"
    ];
  };

  nixpkgs.config.allowUnfree = true;
  environment.systemPackages = with pkgs; [
    vim
    wget
    git
    glib
    distrobox
    ntfs3g
    lutris
    protonup-qt
  ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  nix.gc = {
    automatic = true;
    dates = "daily";
    options = "--delete-older-than 14d";
  };

  system.stateVersion = "25.11";
}
