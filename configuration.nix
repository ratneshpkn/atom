{ config, pkgs, lib, ... }:

let
  sddm-theme-atom = pkgs.stdenvNoCC.mkDerivation {
    pname = "sddm-theme-atom";
    version = "1.0.0";
    src = ./sddm/theme;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p $out/share/sddm/themes/atom
      cp -r $src/. $out/share/sddm/themes/atom/
      runHook postInstall
    '';
  };

  grub-theme-velvet = pkgs.stdenvNoCC.mkDerivation {
    pname = "grub-theme-velvet";
    version = "1.0.0";
    src = pkgs.catppuccin-grub;
    nativeBuildInputs = [ pkgs.imagemagick ];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r $src/. $out/
      chmod -R u+w $out

      # Recolor background to Velvet charcoal (#15171d) and selection pill to Velvet accent (#7c3aed).
      # Force PNG24/PNG32 (truecolor) because GRUB2's PNG reader does not support indexed/palette PNGs.
      magick -size 640x480 xc:"#15171d" PNG24:$out/background.png
      for f in select_w.png select_c.png select_e.png; do
        magick $out/$f -fill "#7c3aed" -colorize 100 PNG32:$out/$f
      done

      substituteInPlace $out/theme.txt \
        --replace-fail '#1E1E2E' '#15171d' \
        --replace-fail 'selected_item_color = "#CDD6F4"' 'selected_item_color = "#ffffff"' \
        --replace-fail 'item_color = "#CDD6F4"' 'item_color = "#a7abc0"' \
        --replace-fail '  color = "#CDD6F4"' '  color = "#a7abc0"'
      runHook postInstall
    '';
  };
in
{
  # Machine-specific bits (hardware-configuration import, hostName, swap +
  # hibernation offset, device-specific quirks) live under devices/<host>/.
  # The flake selects which devices/* module to merge in per host.

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    device = "nodev";
    useOSProber = true;
    # Keep 5 GRUB entries so the 256MB shared Windows EFI /boot partition stays
    # safely below full even across major kernel/initrd upgrades.
    configurationLimit = 5;
    gfxmodeEfi = "1920x1200";
    theme = grub-theme-velvet;
  };
  boot.loader.efi = {
    canTouchEfiVariables = true;
    efiSysMountPoint = "/boot";
  };
  boot.supportedFilesystems = [ "ntfs" "exfat" ];
  
  # zstd initrd compression (systemd stage-1 initrd is default in NixOS 26.11)
  boot.initrd.compressor = "zstd";

  # 6.18 LTS: MT7922 BT fix e3ac0d9f1a20 needs >= 6.18.33; 26.05 ships 6.18.44.
  boot.kernelPackages = pkgs.linuxPackages_6_18;
  # Kernel-level Windows NT thread sync for GE-Proton 11+ (lower CPU overhead & better 1% lows).
  boot.kernelModules = [ "ntsync" ];
  hardware.enableRedistributableFirmware = true;

  boot.kernelParams = [
    "pcie_aspm.policy=powersave"
  ];

  # Mount Windows C: ("OS") automatically at boot (in-kernel ntfs3 for fast game I/O)
  fileSystems."/mnt/windows" = {
    device = "/dev/disk/by-label/OS";
    fsType = "ntfs3";
    options = [ "rw" "uid=1000" "gid=100" "nofail" "x-systemd.device-timeout=5s" "x-gvfs-show" "x-gvfs-name=Windows" ];
  };

  networking.networkmanager.enable = true;
  # Don't stall boot waiting for Wi-Fi association (~7.7s speedup)
  systemd.services.NetworkManager-wait-online.enable = false;
  # LocalSend discovery (UDP multicast) + transfer/registration (TCP) on 53317.
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];
  networking.firewall.trustedInterfaces = [ "docker0" "br-+" ];
  time.timeZone = "Asia/Kolkata";
  time.hardwareClockInLocalTime = true;

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  # Classic (BR/EDR) keyboards (Keychron K8 Pro) reconnect by paging IN to the
  # host. On kernel 6.18 the kernel advertises mgmt connection-control, and
  # bluez 5.86 then deliberately clears global page scan ("connectable") at
  # controller power-on, relying on per-device accept lists. That leaves
  # classic keyboards unable to reconnect at boot until something else sets
  # connectable. Force page scan back on, and make the adapter bondable +
  # pairable at boot so reconnection and new pairings both work pre-login.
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
        # bluetoothd clears global connectable once during controller init when
        # the kernel supports mgmt connection-control. Re-assert it until it
        # sticks (verify after a settle delay, not just at set time).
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

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    package = pkgs.kdePackages.sddm;
    theme = "atom";
    extraPackages = with pkgs.kdePackages; [
      qtsvg
      qtmultimedia
      qtvirtualkeyboard
    ];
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

  # Mutable SDDM background dir (the theme reads from here; the theme dir in
  # /nix/store is read-only). World-readable so the sddm user can load the image;
  # owned by r:users so custom-set-wallpaper can write without sudo.
  systemd.tmpfiles.rules = [
    # Replaces what envfs used to synthesize for #!/bin/bash shebangs.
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
    enableOnBoot = false; # Socket-activate on first docker command (~1.9s faster boot)
  };

  # Allow users in the `video` group to adjust screen & keyboard backlights via brightnessctl
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/backlight/%k/brightness"
    ACTION=="add", SUBSYSTEM=="leds", KERNEL=="asus::kbd_backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/leds/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/leds/%k/brightness"
  '';

  # Gaming stack (Gamemode; Lutris + Heroic + ProtonUp-Qt in systemPackages)
  programs.gamemode = {
    enable = true;
    settings.general = {
      renice = 10;
      inhibit_screensaver = 1;
    };
  };
  services.udisks2 = {
    enable = true;
    # kernel ntfs3 fails (fsconfig ENOENT) on this kernel; use ntfs-3g (FUSE) first
    settings."mount_options.conf".defaults.ntfs_drivers = "ntfs,ntfs3";
  };
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      # Keep the nix-ld defaults and add TONE3000's runtime dependencies.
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

  nixpkgs.config.allowUnfree = true;
  environment.systemPackages = with pkgs; [
    vim
    wget
    git
    glib
    distrobox
    sddm-theme-atom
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
