{ self, lib, pkgs }:
{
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
}
