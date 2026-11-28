{
  pkgs,
}:
{
  start = pkgs.writeShellApplication {
    name = "ojuny-login-splash-start";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.systemd
    ];
    text = ''
      rm -f "''${XDG_RUNTIME_DIR:?}/ojuny-login-splash.started"
      systemctl --user start ojuny-login-splash.service
    '';
  };

  stop = pkgs.writeShellApplication {
    name = "ojuny-login-splash-stop";
    runtimeInputs = [ pkgs.systemd ];
    text = ''
      systemctl --user stop ojuny-login-splash.service
    '';
  };
}
