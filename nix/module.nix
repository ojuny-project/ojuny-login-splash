self:
{ config, lib, pkgs, ... }:
let
  cfg = config.services.ojuny-login-splash;
  options = import ./options.nix { inherit self lib pkgs; };
  start = import ./start.nix { inherit lib pkgs cfg; };
in
{
  options.services.ojuny-login-splash = options;

  config = lib.mkIf cfg.enable {
    home.packages = [
      start.helpers.start
      start.helpers.stop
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
            "${start.startScript}/bin/ojuny-login-splash-run"
          else
            "${cfg.package}/bin/ojuny-login-splash ${start.arguments}";
        ExecStop = "${cfg.package}/bin/ojuny-login-splash --quit";
        Restart = "no";
        TimeoutStopSec = 1;
      };

      Install.WantedBy = [ cfg.sessionTarget ];
    };
  };
}
