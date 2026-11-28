self:
{ config, lib, pkgs, ... }:

let
  cfg = config.services.ojuny-login-splash;
  helpers = import ./helpers.nix { inherit pkgs; };
  arguments = lib.concatStringsSep " " (
    lib.optional (cfg.seconds != null) "--seconds ${toString cfg.seconds}"
    ++ lib.optional (cfg.fade != null) "--fade ${toString cfg.fade}"
    ++ [
      "--fade-in ${toString cfg.fadeIn}"
      "--fade-out ${toString cfg.fadeOut}"
    ]
  );
  startScript = pkgs.writeShellApplication {
    name = "ojuny-login-splash-run";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      marker="''${XDG_RUNTIME_DIR:?}/ojuny-login-splash.started"
      seconds="${if cfg.seconds != null then toString cfg.seconds else ""}"
      if [ -e "$marker" ]; then
        seconds=10
      fi
      : > "$marker"
      args=(--fade-in ${toString cfg.fadeIn} --fade-out ${toString cfg.fadeOut})
      if [ -n "$seconds" ]; then
        args=(--seconds "$seconds" "''${args[@]}")
      fi
      exec ${cfg.package}/bin/ojuny-login-splash "''${args[@]}"
    '';
  };
in
{
  options.services.ojuny-login-splash = {
    enable = lib.mkEnableOption "the Ojuny login splash";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      description = "Package providing ojuny-login-splash.";
    };

    seconds = lib.mkOption {
      type = lib.types.nullOr lib.types.float;
      default = 10.0;
      description = "Exit after this many seconds. Null keeps the splash until ESC or --quit.";
    };

    showOnRebuild = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start the splash on every service start, including rebuilds. When false, it starts once per boot or login.";
    };

    fade = lib.mkOption {
      type = lib.types.nullOr lib.types.float;
      default = null;
      description = "Fade and grow over this many seconds instead of rotating.";
    };

    fadeIn = lib.mkOption {
      type = lib.types.float;
      default = 0.3;
      description = "Asset fade-in duration in seconds. 0 disables it.";
    };

    fadeOut = lib.mkOption {
      type = lib.types.float;
      default = 0.3;
      description = "Asset and background fade-out duration in seconds before a timed exit. 0 disables it.";
    };

    sessionTarget = lib.mkOption {
      type = lib.types.str;
      default = "mango-session.target";
      description = "Systemd user target that starts the splash.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      helpers.start
      helpers.stop
    ];

    systemd.user.services.ojuny-login-splash = {
      Unit = {
        Description = "Ojuny login splash";
        PartOf = [ cfg.sessionTarget ];
        After = [ "graphical-session-pre.target" ];
        Before = [ "xdg-desktop-autostart.target" ];
        ConditionPathExists =
          lib.mkIf (!cfg.showOnRebuild) [ "!%t/ojuny-login-splash.started" ];
      };

      Service = {
        Type = "exec";
        ExecStartPre =
          lib.mkIf (!cfg.showOnRebuild)
            "${pkgs.coreutils}/bin/touch %t/ojuny-login-splash.started";
        ExecStart =
          if cfg.showOnRebuild then
            "${startScript}/bin/ojuny-login-splash-run"
          else
            "${cfg.package}/bin/ojuny-login-splash ${arguments}";
        ExecStop = "${cfg.package}/bin/ojuny-login-splash --quit";
        Restart = "no";
        TimeoutStopSec = 1;
      };

      Install.WantedBy = [ cfg.sessionTarget ];
    };
  };
}
