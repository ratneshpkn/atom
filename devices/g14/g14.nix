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

  # Hibernation: 32 GiB swapfile sized for hibernation-to-disk.
  # resumeDevice is the root fs (where /var/lib/swapfile lives). resume_offset
  # is the byte-position of the swapfile within that fs and is machine-local
  # (it depends on where the kernel placed the file). install.sh recomputes
  # it via `filefrag` on every rebuild and writes /etc/nixos/resume-offset.
  # The conditional keeps a first-boot rebuild (before the swapfile exists)
  # from breaking: no file -> no kernel param -> system still boots fine.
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

  # 2022 ROG Zephyrus G14 (GA402RJ): All-AMD (Radeon 680M iGPU + RX 6700S dGPU).
  # Uses open-source amdgpu kernel driver + Mesa RADV Vulkan.
  services.xserver.videoDrivers = [ "amdgpu" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.amdgpu.opencl.enable = true;

  # REQUIRED on 2022 all-AMD G14: wait until the Radeon 680M iGPU DRM node and
  # asus-nb-wmi are ready before supergfxd scans PCI (otherwise supergfxd races
  # enumeration, misidentifies 07:00.0 as is_dgpu=true, and stalls boot).
  # Event-driven wait finishes in ~1.5-2s instead of a blind 5s sleep (5s cap).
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

  # G14 wakes from suspend with the dGPU re-attached even when supergfxd is
  # set to Integrated. Bounce Vfio -> Integrated to power it back off.
  # No-op when we're already in Hybrid (the user wants the dGPU live).
  # Replaces the arch-era /usr/lib/systemd/system-sleep/force-igpu script.
  powerManagement.resumeCommands = ''
    ${applyLimits}
    if [ "$(${pkgs.supergfxctl}/bin/supergfxctl -g)" = "Integrated" ]; then
      ${pkgs.coreutils}/bin/sleep 4
      ${pkgs.supergfxctl}/bin/supergfxctl -m Vfio || true
      ${pkgs.coreutils}/bin/sleep 1
      ${pkgs.supergfxctl}/bin/supergfxctl -m Integrated || true
    fi
  '';

  # Tiny privileged helper so the rofi toggle can flip the supergfxd mode
  # without a sudo password prompt — rofi has no tty for sudo to prompt on,
  # so a direct `sudo sed` fails silently and the toggle appears to do
  # nothing. NOPASSWD is restricted to this one wrapper, which itself
  # whitelists only Hybrid/Integrated, so the user can't sudo arbitrary sed.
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

  # Note: Ryzen 7 6800HS has hardware-locked Curve Optimizer registers, so
  # ryzen_smu / cpu-undervolt service is omitted.
  #
  # Automatic AC vs Battery tuning (G-Helper equivalent):
  # - Battery (DC): power-saver profile + CPU Boost OFF (cool, silent, 6-8W idle)
  # - Plugged in (AC): balanced profile + CPU Boost ON (full SmartShift gaming perf)
  # - Battery charge limit: 85%
  systemd.services.g14-power-tune = {
    description = "Apply 2022 G14 battery charge limit (85%) and AC/DC CPU boost policy";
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

  # Re-apply the 45W / 90°C CPU limits and 160W AC platform TDP whenever the
  # active power profile changes (rofi, powerprofilesctl, asusctl, hotkeys),
  # since firmware/SMU profile switches reset these values back to defaults.
  systemd.services.g14-power-profile-watch = {
    description = "Re-apply G14 45W/90C CPU and 160W platform limits on profile changes";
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
