{ lib, pkgs, cfg }:
let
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

  helpers = import ./helpers.nix { inherit pkgs; };
in
{
  inherit arguments startScript helpers;
}
