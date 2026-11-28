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
    environment.systemPackages = [
      start.helpers.start
      start.helpers.stop
    ];

    systemd.user.services.ojuny-login-splash = {
      description = "Ojuny login splash";
      partOf = [ cfg.sessionTarget ];
      after = [ "graphical-session-pre.target" ];
      before = [ "xdg-desktop-autostart.target" ];
      wantedBy = [ cfg.sessionTarget ];
      stopIfChanged = false;
      unitConfig = lib.optionalAttrs (!cfg.showOnRebuild) {
        ConditionPathExists = [ "!%t/ojuny-login-splash.started" ];
      };
      serviceConfig = {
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
    };
  };
}
