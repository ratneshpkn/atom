{ config, lib, pkgs, flakeRoot, ... }:
let
  # Per-profile CPU power (mW) and Tctl temp limits for the G14 (Ryzen 7 6800HS):
  # - quiet:       18W / 80°C
  # - balanced:    30W / 85°C
  # - performance: 45W / 90°C (+ 160W platform SmartShift ceiling on AC only)
  applyLimits = pkgs.writeShellScript "g14-apply-limits" ''
    AC_ONLINE=$(cat /sys/class/power_supply/AC0/online 2>/dev/null || cat /sys/class/power_supply/ACAD/online 2>/dev/null || echo 1)
    PROFILE=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null || echo balanced)
    case "$PROFILE" in
      quiet)
        ${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=18000 --fast-limit=18000 --slow-limit=18000 --tctl-temp=80 || true
        ;;
      performance)
        ${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=45000 --fast-limit=45000 --slow-limit=45000 --tctl-temp=90 || true
        if [ "$AC_ONLINE" = "1" ]; then
          for f in ppt_pl1_spl ppt_pl2_sppt ppt_fppt; do
            [ -w "/sys/devices/platform/asus-nb-wmi/$f" ] && echo 45 > "/sys/devices/platform/asus-nb-wmi/$f" || true
          done
          [ -w /sys/devices/platform/asus-nb-wmi/ppt_platform_sppt ] && echo 160 > /sys/devices/platform/asus-nb-wmi/ppt_platform_sppt || true
        fi
        ;;
      *)
        ${pkgs.ryzenadj}/bin/ryzenadj --stapm-limit=30000 --fast-limit=30000 --slow-limit=30000 --tctl-temp=85 || true
        ;;
    esac
  '';

  # Switch the internal G14 panel between 60Hz (battery) and 120Hz (AC) in any live Hyprland session.
  setRefresh = pkgs.writeShellScript "g14-set-refresh" ''
    HZ="''${1:-120}"
    for sock in /run/user/1000/hypr/*/.socket.sock; do
      [ -S "$sock" ] || continue
      SIG="$(basename "$(dirname "$sock")")"
      ${pkgs.util-linux}/bin/runuser -u r -- \
        env XDG_RUNTIME_DIR=/run/user/1000 HYPRLAND_INSTANCE_SIGNATURE="$SIG" \
        ${pkgs.hyprland}/bin/hyprctl eval "hl.monitor({ output = 'desc:Thermotrex Corporation TL140ADXP01', mode = '2560x1600@''${HZ}', position = 'auto', scale = 1.6 })" >/dev/null 2>&1 || true
    done
  '';
in
{
  imports = [
    /etc/nixos/hardware-configuration.nix
  ];

  networking.hostName = "g14";

  # 24 GiB hibernation swapfile; resume_offset is computed by install.sh via filefrag
  swapDevices = [
    { device = "/var/lib/swapfile"; size = 24 * 1024; }
  ];
  boot.resumeDevice = config.fileSystems."/".device;
  boot.kernelParams = [
    "amdgpu.ppfeaturemask=0xffffffff"
  ] ++ lib.optional (builtins.pathExists /etc/nixos/resume-offset)
    "resume_offset=${builtins.readFile /etc/nixos/resume-offset}";


  services.asusd.enable = true;
  services.supergfxd.enable = true;
  services.lact.enable = true;

  # asusctl 6.3.7 sets ReadWritePaths=/etc/asusd/ with ProtectSystem=strict,
  # causing systemd to fail with 226/NAMESPACE if /etc/asusd doesn't exist yet.
  systemd.tmpfiles.rules = [
    "d /etc/asusd 0755 root root -"
  ];

  # 2022 ROG Zephyrus G14 (GA402RJ): Radeon 680M iGPU + RX 6700S dGPU
  services.xserver.videoDrivers = [ "amdgpu" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.amdgpu.opencl.enable = true;

  # Wait for iGPU DRM node and asus-nb-wmi before supergfxd scans PCI (avoids boot race)
  systemd.services.supergfxd.serviceConfig.ExecStartPre =
    pkgs.writeShellScript "supergfxd-wait-drm" ''
      for _ in $(${pkgs.coreutils}/bin/seq 1 25); do
        if [ -e /dev/dri/by-path/pci-0000:07:00.0-card ] && [ -d /sys/devices/platform/asus-nb-wmi ]; then
          ${pkgs.coreutils}/bin/sleep 0.5
          exit 0
        fi
        ${pkgs.coreutils}/bin/sleep 0.2
      done
    '';

  # Re-apply TDP limits on resume and bounce Integrated mode if dGPU re-attached
  powerManagement.resumeCommands = ''
    ${applyLimits}
    if [ "$(${pkgs.supergfxctl}/bin/supergfxctl -g)" = "Integrated" ]; then
      ${pkgs.coreutils}/bin/sleep 4
      ${pkgs.supergfxctl}/bin/supergfxctl -m Vfio || true
      ${pkgs.coreutils}/bin/sleep 1
      ${pkgs.supergfxctl}/bin/supergfxctl -m Integrated || true
    fi
  '';

  # Passwordless wrapper for rofi GPU mode toggle (whitelists only Hybrid/Integrated)
  environment.etc."gpu-set-mode" = {
    source = pkgs.writeShellScript "gpu-set-mode" ''
      set -eu
      case "''${1:-}" in
        Hybrid|Integrated) ;;
        *) echo "usage: gpu-set-mode {Hybrid|Integrated}" >&2; exit 1 ;;
      esac
      ${pkgs.gnused}/bin/sed -i \
        "s/\"mode\": \".*\"/\"mode\": \"$1\"/" /etc/supergfxd.conf
    '';
  };

  security.sudo.extraRules = [{
    users = [ "r" ];
    commands = [{
      command = "/etc/gpu-set-mode";
      options = [ "NOPASSWD" ];
    }];
  }];

  # Automatic AC/DC tuning: 85% battery cap; Battery=Quiet/60Hz/ABM3/Wi-Fi power_save; AC=Balanced/120Hz/ABM0
  systemd.services.g14-power-tune = {
    description = "Apply 2022 G14 battery charge limit (85%) and AC/DC power policy";
    wantedBy = [ "graphical.target" ];
    after = [ "asusd.service" "power-profiles-daemon.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "g14-power-tune" ''
        AC_ONLINE=$(cat /sys/class/power_supply/AC0/online 2>/dev/null || cat /sys/class/power_supply/ACAD/online 2>/dev/null || echo 1)
        STATE_FILE=/run/g14-power-tune.state
        # ASUS EC emits periodic Mains change events (e.g. at 85% charge limit) without AC state changing.
        # Skip re-applying unless AC_ONLINE actually transitioned so we don't trigger DRM modesets / dGPU wakes.
        if [ -f "$STATE_FILE" ] && [ "$(cat "$STATE_FILE" 2>/dev/null)" = "$AC_ONLINE" ]; then
          exit 0
        fi
        printf '%s\n' "$AC_ONLINE" > "$STATE_FILE"

        ${pkgs.asusctl}/bin/asusctl battery limit 85 || true
        ${pkgs.asusctl}/bin/asusctl anime --off-when-unplugged true --off-when-suspended true --off-when-lid-closed true || true
        ${pkgs.asusctl}/bin/asusctl profile set -a Balanced || true
        ${pkgs.asusctl}/bin/asusctl profile set -b Quiet || true
        ${pkgs.coreutils}/bin/sleep 1
        if [ "$AC_ONLINE" = "0" ]; then
          ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set power-saver || true
          for p in /sys/class/drm/card*-eDP-*/amdgpu/panel_power_savings; do
            [ -w "$p" ] && echo 3 > "$p" || true
          done
          for iface in /sys/class/net/wlp*; do
            [ -d "$iface" ] && ${pkgs.iw}/bin/iw dev "$(basename "$iface")" set power_save on || true
          done
          ${setRefresh} 60
        else
          ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set balanced || true
          for p in /sys/class/drm/card*-eDP-*/amdgpu/panel_power_savings; do
            [ -w "$p" ] && echo 0 > "$p" || true
          done
          for iface in /sys/class/net/wlp*; do
            [ -d "$iface" ] && ${pkgs.iw}/bin/iw dev "$(basename "$iface")" set power_save off || true
          done
          ${setRefresh} 120
        fi
        ${applyLimits}
      '';
    };
  };

  # Re-apply per-profile CPU/platform TDP limits whenever active power profile changes
  systemd.services.g14-power-profile-watch = {
    description = "Re-apply G14 per-profile TDP limits on profile changes";
    wantedBy = [ "graphical.target" ];
    after = [ "dbus.service" "power-profiles-daemon.service" ];
    serviceConfig = {
      Restart = "always";
      RestartSec = 2;
      ExecStart = pkgs.writeShellScript "g14-power-profile-watch" ''
        ${pkgs.dbus}/bin/dbus-monitor --system \
          "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/freedesktop/UPower/PowerProfiles'" \
        | while read -r line; do
          case "$line" in
            *"ActiveProfile"*)
              ${pkgs.coreutils}/bin/sleep 1
              ${applyLimits}
              ;;
          esac
        done
      '';
    };
  };

  services.udev.extraRules = ''
    ACTION=="change", SUBSYSTEM=="power_supply", ATTR{type}=="Mains", RUN+="${pkgs.systemd}/bin/systemctl --no-block restart g14-power-tune.service"
    # Keep ASUS ROG Azoth 2.4GHz wireless receiver (0b05:1a85) awake (prevents USB autosuspend dropouts)
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="0b05", ATTR{idProduct}=="1a85", TEST=="power/control", ATTR{power/control}="on"
  '';

  environment.systemPackages = with pkgs; [
    asusctl
    supergfxctl
    ryzenadj
    lact
    mangohud
  ];

  home-manager.users.r = { config, ... }: {
    xdg.configFile."rog".source =
      config.lib.file.mkOutOfStoreSymlink "${flakeRoot}/devices/g14/rog";
  };
}
