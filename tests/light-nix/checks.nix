{
  pkgs,
  lib,
  self,
  nixpkgs,
  binaryInfo,
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  source = ../..;
  systems = [
    "aarch64-linux"
    "x86_64-linux"
  ];

  assets = self.packages.${system}.assets;
  package = self.packages.${system}.default;
  latestTag = binaryInfo.latest;
  latestRelease = binaryInfo.releases.${latestTag};

  python = pkgs.python3.withPackages (packages: [
    packages.pillow
    packages.numpy
  ]);

  tools = [
    pkgs.bash
    pkgs.coreutils
    pkgs.findutils
    pkgs.gnugrep
    pkgs.gnused
    pkgs.diffutils
    pkgs.binutils
    pkgs.patchelf
    pkgs.jq
    python
  ];

  test =
    name: script:
    pkgs.runCommand "light-nix-${name}" {
      nativeBuildInputs = tools;
    } script;

  pass =
    name:
    test name ''
      touch $out
    '';

  metaWord =
    file: index:
    "python3 -c 'import struct,sys; d=open(sys.argv[1],\"rb\").read(); print(struct.unpack(\"<8I\", d)[int(sys.argv[2])])' ${file} ${toString index}";

  tipsWord =
    file: index:
    "python3 -c 'import struct,sys; d=open(sys.argv[1],\"rb\").read(); print(struct.unpack(\"<\" + \"I\" * (len(d)//4), d)[int(sys.argv[2])])' ${file} ${toString index}";

  assetDrv = args: pkgs.callPackage ../../nix/assets.nix args;

  fixtureLogo8 =
    pkgs.runCommand "fixture-logo-8"
      {
        nativeBuildInputs = [ python ];
      }
      ''
        python3 -c 'import sys; from PIL import Image; Image.new("RGBA", (8, 8), (79, 91, 88, 255)).save(sys.argv[1], format="PNG")' "$out"
      '';

  fixtureLogoMid =
    pkgs.runCommand "fixture-logo-mid"
      {
        nativeBuildInputs = [ python ];
      }
      ''
        python3 - "$out" <<'PY'
        import sys
        from PIL import Image
        image = Image.new("RGBA", (4, 1))
        image.putpixel((0, 0), (0x4F, 0x5B, 0x58, 255))
        image.putpixel((1, 0), ((0x4F + 0xE6) // 2, (0x5B + 0x7E) // 2, (0x58 + 0x80) // 2, 255))
        image.putpixel((2, 0), (0xE6, 0x7E, 0x80, 255))
        image.putpixel((3, 0), (255, 0, 255, 255))
        image.save(sys.argv[1], format="PNG")
        PY
      '';

  fixtureTips =
    name: contents:
    pkgs.writeTextFile {
      inherit name;
      text = contents;
    };

  fixturePackage = pkgs.runCommand "fixture-ojuny-login-splash" { } ''
    mkdir -p "$out/bin"
    touch "$out/bin/ojuny-login-splash"
    chmod 755 "$out/bin/ojuny-login-splash"
  '';

  fixtureBundleScript = pkgs.writeTextFile {
    name = "fixture-bundle.sh";
    text = ''
      #!/bin/sh
      mkdir -p dat/nix/store
      printf '%s\n' "x /nix/store/bbbb-app/bin/ojuny-login-splash" > dat/nix/store/aaaa-app-startup
      mkdir -p dat/nix/store/bbbb-app/share/applications
      echo fixture > dat/nix/store/bbbb-app/share/applications/probe.txt
    '';
  };

  fixtureNoStartupScript = pkgs.writeTextFile {
    name = "fixture-bundle-nostartup.sh";
    text = ''
      #!/bin/sh
      mkdir -p dat/nix/store
    '';
  };

  fixtureBundleFile = pkgs.runCommand "ojuny-login-splash.bin" { } ''
    cp ${fixtureBundleScript} "$out"
  '';

  fixtureNoStartupFile = pkgs.runCommand "ojuny-login-splash.bin" { } ''
    cp ${fixtureNoStartupScript} "$out"
  '';

  mkFixtureBinary =
    file: fetchurl:
    pkgs.callPackage ../../nix/binary.nix {
      name = "ojuny-login-splash";
      inherit file fetchurl;
      info = {
        repo = "probe/repo";
        inherit system;
        tag = "v0.1.0";
        version = "0.1.0";
        url = "file://fixture";
        hash = "";
      };
      postInstall = "";
    };

  fixtureBinary = mkFixtureBinary "ojuny-login-splash.bin" (_: fixtureBundleFile);

  fixtureBinaryNoStartup = mkFixtureBinary "ojuny-login-splash.bin" (_: fixtureNoStartupFile);

  fixtureBinaryPostInstall = pkgs.callPackage ../../nix/binary.nix {
    name = "ojuny-login-splash";
    file = "ojuny-login-splash.bin";
    fetchurl = _: fixtureBundleFile;
    info = {
      repo = "probe/repo";
      inherit system;
      tag = "v0.1.0";
      version = "0.1.0";
      url = "file://fixture";
      hash = "";
    };
    postInstall = ''
      touch "$out/postinstall-marker"
    '';
  };

  releaseFlake = pkgs.runCommand "release-flake" { } ''
    mkdir -p "$out/flake"
    GITHUB_REPOSITORY=ojuny-project/ojuny-login-splash
    TAG=v1.2.3
    cat > "$out/flake/flake.nix" <<EOF
    {
      inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
      inputs.ojuny-login-splash.url = "github:$GITHUB_REPOSITORY/$TAG";

      outputs = { self, nixpkgs, ojuny-login-splash }:
        let
          systems = [ "x86_64-linux" ];
        in {
          packages = nixpkgs.lib.genAttrs systems (system: {
            ojuny-login-splash = ojuny-login-splash.packages.''${system}.default;
            default = ojuny-login-splash.packages.''${system}.default;
          });
        };
    }
    EOF
    tar -czf "$out/ojuny-login-splash-flake.tar.gz" -C "$out/flake" flake.nix
  '';

  evaluateReleaseFlake =
    expression: expected:
    pkgs.runCommand "release-flake-eval"
      {
        nativeBuildInputs = [ pkgs.nix ];
      }
      ''
        cat > expr.nix <<'EOF'
        { np, work, system, packagePath }:
        let
          pkgsFor = import np { inherit system; };
          nixpkgs = {
            outPath = np;
            lib = pkgsFor.lib;
            legacyPackages = builtins.listToAttrs [{ name = system; value = pkgsFor; }];
          };
          splash = {
            packages = builtins.listToAttrs [{
              name = system;
              value.default = builtins.storePath packagePath;
            }];
          };
          flake = import (work + "/flake/flake.nix");
          self = flake.outputs { inherit self nixpkgs; ojuny-login-splash = splash; };
        in
        ${expression}
        EOF
        actual=$(HOME=$PWD/home nix-instantiate --eval --strict --json --readonly-mode \
          --arg np ${pkgs.path} --argstr work ${releaseFlake} \
          --argstr system ${system} --argstr packagePath ${package} expr.nix)
        if [ "$actual" != ${lib.escapeShellArg expected} ]; then
          echo "expected ${expected} but got $actual" >&2
          exit 1
        fi
        touch $out
      '';

  mkUnitOptions = lib: {
    Description = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    PartOf = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    After = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    Before = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    ConditionPathExists = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
  };

  mkServiceOptions = lib: {
    Type = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    ExecStartPre = lib.mkOption {
      type = lib.types.str;
      default = "";
    };
    ExecStart = lib.mkOption {
      type = lib.types.str;
      default = "";
    };
    ExecStop = lib.mkOption {
      type = lib.types.str;
      default = "";
    };
    Restart = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    TimeoutStopSec = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.int lib.types.str);
      default = null;
    };
  };

  mkInstallOptions = lib: {
    WantedBy = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
  };

  evalModule =
    pkgsFor: settings: extraModules:
    pkgsFor.lib.evalModules {
      specialArgs = {
        pkgs = pkgsFor;
      };
      modules = [
        self.homeManagerModules.default
        ({ lib, ... }: {
          options.home.packages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
          };
          options.home.username = lib.mkOption {
            type = lib.types.str;
            default = "fixture";
          };
          options.systemd.user.services = lib.mkOption {
            type = lib.types.attrsOf (
              lib.types.submodule {
                options = {
                  Unit = lib.mkOption {
                    type = lib.types.submodule { options = mkUnitOptions lib; };
                    default = { };
                  };
                  Service = lib.mkOption {
                    type = lib.types.submodule { options = mkServiceOptions lib; };
                    default = { };
                  };
                  Install = lib.mkOption {
                    type = lib.types.submodule { options = mkInstallOptions lib; };
                    default = { };
                  };
                };
              }
            );
            default = { };
          };
          config.services.ojuny-login-splash = settings;
        })
      ]
      ++ extraModules;
    };

  moduleFor = settings: evalModule pkgs settings [ ];
  moduleForPkgs = pkgsFor: settings: evalModule pkgsFor settings [ ];

  serviceOf = evaluated: evaluated.config.systemd.user.services.ojuny-login-splash;

  flakeSource = builtins.readFile ../../flake.nix;

  fixtureEval =
    name: prepare: expression: expected:
    pkgs.runCommand "light-nix-${name}"
      {
        nativeBuildInputs = tools ++ [ pkgs.nix ];
        NIX_CONFIG = "experimental-features = nix-command flakes";
      }
      ''
        work=$PWD/work
        cp -r ${source} "$work"
        chmod -R u+w "$work"
        ${prepare}
        mkdir -p home
        cat > expr.nix <<'EOF'
        { np, work, system }:
        let
          pkgsFor = import np { inherit system; };
          nixpkgs = {
            outPath = np;
            lib = pkgsFor.lib;
            legacyPackages = builtins.listToAttrs [{ name = system; value = pkgsFor; }];
          };
          flake = import (work + "/flake.nix");
          self = flake.outputs { inherit self nixpkgs; };
        in
        ${expression}
        EOF
        actual=$(HOME=$PWD/home nix-instantiate --eval --strict --json --readonly-mode --arg np ${pkgs.path} --argstr work "$work" --argstr system ${system} expr.nix)
        if [ "$actual" != ${lib.escapeShellArg expected} ]; then
          echo "${name}: expected ${expected} but got $actual" >&2
          exit 1
        fi
        touch $out
      '';

  fixtureFails =
    name: prepare: expression: needle:
    pkgs.runCommand "light-nix-${name}"
      {
        nativeBuildInputs = tools ++ [ pkgs.nix ];
        NIX_CONFIG = "experimental-features = nix-command flakes";
      }
      ''
        work=$PWD/work
        cp -r ${source} "$work"
        chmod -R u+w "$work"
        ${prepare}
        mkdir -p home
        cat > expr.nix <<'EOF'
        { np, work, system }:
        let
          pkgsFor = import np { inherit system; };
          nixpkgs = {
            outPath = np;
            lib = pkgsFor.lib;
            legacyPackages = builtins.listToAttrs [{ name = system; value = pkgsFor; }];
          };
          flake = import (work + "/flake.nix");
          self = flake.outputs { inherit self nixpkgs; };
        in
        ${expression}
        EOF
        set +e
        HOME=$PWD/home nix-instantiate --eval --strict --json --readonly-mode --arg np ${pkgs.path} --argstr work "$work" --argstr system ${system} expr.nix >out 2>err
        code=$?
        set -e
        if [ "$code" -eq 0 ]; then
          echo "${name}: evaluation unexpectedly succeeded" >&2
          exit 1
        fi
        if ! grep -qF ${lib.escapeShellArg needle} err; then
          echo "${name}: stderr did not contain the expected message" >&2
          cat err >&2
          exit 1
        fi
        touch $out
      '';
in
{
  # INVENTORY: flake.1.1
  light-nix-flake-1-1 =
    assert builtins.attrNames self.packages == systems;
    assert builtins.attrNames self.devShells == systems;
    assert builtins.attrNames self.checks == systems;
    assert builtins.attrNames self.apps == systems;
    assert builtins.attrNames self.hydraJobs == systems;
    pass "flake-1-1";

  # INVENTORY: flake.1.2
  light-nix-flake-1-2 =
    assert builtins.attrNames self.packages == systems;
    assert !(self.packages ? i686-linux);
    assert !(self.packages ? aarch64-darwin);
    pass "flake-1-2";

  # INVENTORY: flake.1.3
  light-nix-flake-1-3 =
    assert
      builtins.attrNames self.packages.aarch64-linux == [
        "assets"
        "default"
      ];
    assert
      builtins.attrNames self.packages.x86_64-linux == [
        "assets"
        "default"
        "ojuny-login-splash-binary"
      ];
    assert
      builtins.attrNames self.devShells.aarch64-linux == builtins.attrNames self.devShells.x86_64-linux;
    assert builtins.attrNames self.apps.aarch64-linux == builtins.attrNames self.apps.x86_64-linux;
    pass "flake-1-3";

  # INVENTORY: flake.1.4
  light-nix-flake-1-4 =
    assert self.packages.aarch64-linux.default.system == "aarch64-linux";
    assert self.packages.x86_64-linux.default.system == "x86_64-linux";
    pass "flake-1-4";

  # INVENTORY: flake.1.5
  light-nix-flake-1-5 =
    assert lib.hasPrefix "/nix/store/" self.packages.${system}.default.drvPath;
    assert lib.hasSuffix ".drv" self.packages.${system}.default.drvPath;
    pass "flake-1-5";

  # INVENTORY: flake.2.1
  light-nix-flake-2-1 = test "flake-2-1" ''
    test -d ${assets}
    test -f ${assets}/meta
    touch $out
  '';

  # INVENTORY: flake.2.2
  light-nix-flake-2-2 = test "flake-2-2" ''
    find ${assets} -maxdepth 1 -type f -printf '%f\n' | sort > actual
    printf '%s\n' logo.rgba meta text.rgba tips.meta > expected
    diff -u expected actual
    touch $out
  '';

  # INVENTORY: flake.2.3
  light-nix-flake-2-3 =
    assert assets.name == "ojuny-login-splash-assets-0.1.0";
    pass "flake-2-3";

  # INVENTORY: flake.2.4
  light-nix-flake-2-4 = test "flake-2-4" ''
    test ! -e ${assets}/bin
    touch $out
  '';

  # INVENTORY: flake.2.5
  light-nix-flake-2-5 = test "flake-2-5" ''
    [ "$(${tipsWord "${assets}/tips.meta" 0})" = "1" ]
    [ "$(${tipsWord "${assets}/tips.meta" 1})" = "0" ]
    touch $out
  '';

  # INVENTORY: flake.3.1
  light-nix-flake-3-1 = test "flake-3-1" ''
    test -x ${package}/bin/ojuny-login-splash
    touch $out
  '';

  # INVENTORY: flake.3.2
  light-nix-flake-3-2 = test "flake-3-2" ''
    strings -a ${package}/bin/ojuny-login-splash | grep -qF ${assets}
    touch $out
  '';

  # INVENTORY: flake.3.3
  light-nix-flake-3-3 =
    assert self.apps.${system}.default.program == "${package}/bin/ojuny-login-splash";
    pass "flake-3-3";

  # INVENTORY: flake.3.4
  light-nix-flake-3-4 =
    assert
      self.packages.${system}.default.drvPath == (pkgs.callPackage ../../nix/package.nix {
        assets = pkgs.callPackage ../../nix/assets.nix { };
      }).drvPath;
    pass "flake-3-4";

  # INVENTORY: flake.3.5
  light-nix-flake-3-5 =
    assert self.packages.${system}.default.meta.mainProgram == "ojuny-login-splash";
    pass "flake-3-5";

  # INVENTORY: flake.4.2
  light-nix-flake-4-2 =
    assert !(self.packages.aarch64-linux ? ojuny-login-splash-binary);
    pass "flake-4-2";

  # INVENTORY: flake.4.3
  light-nix-flake-4-3 =
    assert lib.hasInfix "builtins.pathExists ./binary-url.json" flakeSource;
    assert lib.hasInfix "optionalAttrs" flakeSource;
    assert lib.hasPrefix "/nix/store/" self.packages.aarch64-linux.default.drvPath;
    pass "flake-4-3";

  # INVENTORY: flake.4.4
  light-nix-flake-4-4 =
    assert lib.hasInfix "binaryInfo != null" flakeSource;
    assert lib.hasInfix "binaryInfo.latest != \"\"" flakeSource;
    pass "flake-4-4";

  # INVENTORY: flake.4.5
  light-nix-flake-4-5 =
    assert (self.lib.mkBinary { system = "x86_64-linux"; }).version == latestRelease.version;
    pass "flake-4-5";

  # INVENTORY: flake.4.7
  light-nix-flake-4-7 =
    fixtureEval "flake-4-7"
      ''
        python3 -c '
        import json, pathlib
        path = pathlib.Path("work/binary-url.json")
        data = json.loads(path.read_text())
        release = data["releases"][data["latest"]]
        release["packages"]["ojuny-splash-test"] = {
            "file": "ojuny-splash-test.bin",
            "url": "https://example.invalid/ojuny-splash-test.bin",
            "hash": "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
        }
        path.write_text(json.dumps(data, indent=2) + "\n")
        '
      ''
      "(self.lib.mkBinary { inherit system; package = \"ojuny-splash-test\"; }).name"
      "\"ojuny-splash-test-0.1.0\"";

  # INVENTORY: flake.4.8
  light-nix-flake-4-8 =
    assert lib.hasInfix "builtins.pathExists ./binary-url.json" flakeSource;
    assert lib.hasPrefix "/nix/store/" self.packages.aarch64-linux.default.drvPath;
    pass "flake-4-8";

  # INVENTORY: flake.5.1
  light-nix-flake-5-1 =
    assert
      self.devShells.${system}.default.DEJAVU_FONT
      == "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf";
    assert self.devShells.${system}.default.ASSET_DIR == "build/assets";
    assert lib.hasInfix "export DEJAVU_FONT" self.devShells.${system}.default.shellHook;
    assert lib.hasInfix "export ASSET_DIR" self.devShells.${system}.default.shellHook;
    pass "flake-5-1";

  # INVENTORY: flake.5.2
  light-nix-flake-5-2 =
    let
      inputs = self.devShells.${system}.default.nativeBuildInputs or [ ];
      has = prefix: lib.any (input: lib.hasPrefix prefix (input.name or "")) inputs;
    in
    assert has "gcc";
    assert has "gnumake";
    assert has "pkg-config";
    assert has "wayland-scanner";
    pass "flake-5-2";

  # INVENTORY: flake.5.3
  light-nix-flake-5-3 = test "flake-5-3" ''
    grep -qF 'packages.pillow' ${source}/nix/devshell.nix
    grep -qF 'packages.numpy' ${source}/nix/devshell.nix
    python3 -c 'import PIL, numpy'
    touch $out
  '';

  # INVENTORY: flake.5.4
  light-nix-flake-5-4 =
    assert self.devShells.aarch64-linux ? default;
    assert self.devShells.aarch64-linux.default.name != "";
    pass "flake-5-4";

  # INVENTORY: flake.5.5
  light-nix-flake-5-5 =
    assert builtins.pathExists "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf";
    pass "flake-5-5";

  # INVENTORY: flake.6.3
  light-nix-flake-6-3 = test "flake-6-3" ''
    test ! -s ${self.checks.${system}.unit}
    touch $out
  '';

  # INVENTORY: flake.6.4
  light-nix-flake-6-4 =
    assert !(builtins.pathExists "${self.checks.${system}.unit.src}/.git");
    assert builtins.pathExists "${self.checks.${system}.unit.src}/Makefile";
    pass "flake-6-4";

  # INVENTORY: flake.6.5
  light-nix-flake-6-5 =
    assert self.checks.x86_64-linux ? unit;
    assert self.checks.aarch64-linux ? unit;
    pass "flake-6-5";

  # INVENTORY: flake.7.1
  light-nix-flake-7-1 = test "flake-7-1" ''
    test -e ${self.checks.${system}.default}
    touch $out
  '';

  # INVENTORY: flake.7.4
  light-nix-flake-7-4 = test "flake-7-4" ''
    test -e ${self.checks.${system}.default}
    touch $out
  '';

  # INVENTORY: flake.8.1
  light-nix-flake-8-1 = test "flake-8-1" ''
    actual=$(${package}/bin/ojuny-login-splash --version)
    [ "$actual" = "ojuny-login-splash 0.1.0" ]
    touch $out
  '';

  # INVENTORY: flake.8.2
  light-nix-flake-8-2 =
    assert self.apps.${system}.default.type == "app";
    pass "flake-8-2";

  # INVENTORY: flake.8.3
  light-nix-flake-8-3 =
    assert self.apps.${system}.default.meta.description == "Run the Ojuny login splash";
    pass "flake-8-3";

  # INVENTORY: flake.8.4
  light-nix-flake-8-4 = test "flake-8-4" ''
    set +e
    ${package}/bin/ojuny-login-splash --bogus >out 2>err
    code=$?
    set -e
    [ "$code" = 2 ]
    test ! -s out
    grep -qF 'usage: ojuny-login-splash [options]' err
    touch $out
  '';

  # INVENTORY: flake.9.1
  light-nix-flake-9-1 = test "flake-9-1" ''
    program=${self.apps.${system}.ci.program}
    test -x "$program"
    grep -qF 'exec nix flake check' "$program"
    touch $out
  '';

  # INVENTORY: flake.9.2
  light-nix-flake-9-2 = test "flake-9-2" ''
    grep -q -- '-nix-' ${self.apps.${system}.ci.program}
    touch $out
  '';

  # INVENTORY: flake.9.3
  light-nix-flake-9-3 = test "flake-9-3" ''
    grep -qF '"$@"' ${self.apps.${system}.ci.program}
    touch $out
  '';

  # INVENTORY: flake.9.4
  light-nix-flake-9-4 =
    assert self.apps.${system}.ci.meta.description == "Run nix flake check";
    pass "flake-9-4";

  # INVENTORY: flake.10.1
  light-nix-flake-10-1 =
    let
      result = moduleFor { enable = true; };
    in
    assert
      builtins.attrNames result.config.services.ojuny-login-splash == [
        "enable"
        "fade"
        "fadeIn"
        "fadeOut"
        "package"
        "seconds"
        "sessionTarget"
        "showOnRebuild"
      ];
    pass "flake-10-1";

  # INVENTORY: flake.10.2
  light-nix-flake-10-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasPrefix "${package}/bin/ojuny-login-splash" service.Service.ExecStart;
    pass "flake-10-2";

  # INVENTORY: flake.10.3
  light-nix-flake-10-3 =
    let
      result = moduleForPkgs nixpkgs.legacyPackages.aarch64-linux { enable = true; };
    in
    assert result.config.services.ojuny-login-splash.package.name == "ojuny-login-splash-0.1.0";
    pass "flake-10-3";

  # INVENTORY: flake.11.1
  light-nix-flake-11-1 =
    assert
      builtins.attrNames (builtins.removeAttrs self.hydraJobs.x86_64-linux [ "full" ])
      == builtins.attrNames self.checks.x86_64-linux;
    assert
      builtins.attrNames self.hydraJobs.aarch64-linux == builtins.attrNames self.checks.aarch64-linux;
    pass "flake-11-1";

  # INVENTORY: flake.11.2
  light-nix-flake-11-2 =
    assert self.hydraJobs ? x86_64-linux;
    assert self.hydraJobs ? aarch64-linux;
    pass "flake-11-2";

  # INVENTORY: flake.11.3
  light-nix-flake-11-3 =
    let
      names = builtins.filter (name: name != "light-nix-flake-11-3" && name != "full") (
        builtins.attrNames self.hydraJobs.${system}
      );
      same = name: self.hydraJobs.${system}.${name}.drvPath == self.checks.${system}.${name}.drvPath;
    in
    assert lib.all same names;
    pass "flake-11-3";

  # INVENTORY: flake.12.1
  light-nix-flake-12-1 =
    assert builtins.attrNames self.lib == [ "mkBinary" ];
    pass "flake-12-1";

  # INVENTORY: flake.12.2
  light-nix-flake-12-2 =
    assert (self.lib.mkBinary { system = "x86_64-linux"; }).version == latestRelease.version;
    pass "flake-12-2";

  # INVENTORY: flake.12.3
  light-nix-flake-12-3 = fixtureEval "flake-12-3" ''
    python3 -c '
    import json, pathlib
    path = pathlib.Path("work/binary-url.json")
    data = json.loads(path.read_text())
    data["releases"]["v9.9.9"] = {
        "tag": "v9.9.9",
        "version": "9.9.9",
        "packages": {
            "ojuny-login-splash": {
                "file": "ojuny-login-splash.bin",
                "url": "https://example.invalid/ojuny-login-splash.bin",
                "hash": "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
            }
        },
    }
    path.write_text(json.dumps(data, indent=2) + "\n")
    '
  '' "(self.lib.mkBinary { inherit system; tag = \"v9.9.9\"; }).version" "\"9.9.9\"";

  # INVENTORY: flake.12.4
  light-nix-flake-12-4 = fixtureEval "flake-12-4" ''
    python3 -c '
    import json, pathlib
    path = pathlib.Path("work/binary-url.json")
    data = json.loads(path.read_text())
    release = data["releases"][data["latest"]]
    release["packages"]["other"] = {
        "file": "other.bin",
        "url": "https://example.invalid/other.bin",
        "hash": "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
    }
    path.write_text(json.dumps(data, indent=2) + "\n")
    '
  '' "(self.lib.mkBinary { inherit system; package = \"other\"; }).pname" "\"other\"";

  # INVENTORY: flake.12.5
  light-nix-flake-12-5 = fixtureEval "flake-12-5" ''
    python3 -c '
    import json, pathlib
    path = pathlib.Path("work/binary-url.json")
    data = json.loads(path.read_text())
    release = data["releases"][data["latest"]]
    release["packages"]["ojuny-login-splash"]["program"] = "custom-name"
    path.write_text(json.dumps(data, indent=2) + "\n")
    '
  '' "(self.lib.mkBinary { inherit system; }).meta.mainProgram" "\"custom-name\"";

  # INVENTORY: flake.12.6
  light-nix-flake-12-6 = fixtureEval "flake-12-6" ''
    python3 -c '
    import json, pathlib
    path = pathlib.Path("work/binary-url.json")
    data = json.loads(path.read_text())
    data["system"] = "aarch64-linux"
    path.write_text(json.dumps(data, indent=2) + "\n")
    '
  '' "(self.lib.mkBinary { system = \"aarch64-linux\"; }).system" "\"aarch64-linux\"";

  # INVENTORY: flake.12.7
  light-nix-flake-12-7 =
    let
      binary = self.lib.mkBinary { system = "x86_64-linux"; };
      recorded = latestRelease.packages.ojuny-login-splash;
    in
    assert binary.version == latestRelease.version;
    assert
      binary.meta.description == "${binaryInfo.repo} pre-built Linux binary (${latestRelease.tag})";
    assert binary.meta.homepage == "https://github.com/${binaryInfo.repo}";
    assert binary.src.outputHash == recorded.hash;
    pass "flake-12-7";

  # INVENTORY: flake.13.2
  light-nix-flake-13-2 = fixtureFails "flake-13-2" "" ''
    (self.lib.mkBinary { system = "x86_64-linux"; tag = "v0.0.0"; }).drvPath
  '' "ojuny-login-splash: release 'v0.0.0' is not recorded in binary-url.json";

  # INVENTORY: flake.13.3
  light-nix-flake-13-3 = fixtureFails "flake-13-3" "" ''
    (self.lib.mkBinary { system = "x86_64-linux"; package = "nope"; }).drvPath
  '' "ojuny-login-splash: package 'nope' is not recorded in release 'v0.1.0'";

  # INVENTORY: flake.13.4
  light-nix-flake-13-4 = fixtureFails "flake-13-4" ''
    python3 -c 'import pathlib; path = pathlib.Path("work/binary-url.json"); path.write_bytes(path.read_bytes()[:10])'
  '' "self.packages.x86_64-linux.default.drvPath" "parse error";

  # INVENTORY: flake.13.5
  light-nix-flake-13-5 = fixtureFails "flake-13-5" "" ''
    (self.lib.mkBinary { system = "x86_64-linux"; tag = "v9.9.9"; }).drvPath
  '' "'v9.9.9'";

  # INVENTORY: flake.13.6
  light-nix-flake-13-6 =
    fixtureFails "flake-13-6"
      ''
        python3 -c '
        import json, pathlib
        path = pathlib.Path("work/binary-url.json")
        data = json.loads(path.read_text())
        data["latest"] = "v9.9.9"
        path.write_text(json.dumps(data, indent=2) + "\n")
        '
      ''
      "(self.lib.mkBinary { inherit system; }).drvPath"
      "ojuny-login-splash: release 'v9.9.9' is not recorded in binary-url.json";

  # INVENTORY: flake.13.1
  light-nix-flake-13-1 =
    assert lib.hasInfix "ojuny-login-splash: binary-url.json is missing" flakeSource;
    fixtureFails "flake-13-1" ''rm -f "$work/binary-url.json"'' ''
      (self.lib.mkBinary { system = "x86_64-linux"; tag = "v9.9.9"; }).drvPath
    '' "expected a set but found null";

  # INVENTORY: flake.13.7
  light-nix-flake-13-7 =
    assert lib.hasInfix "ojuny-login-splash: binary-url.json is missing" flakeSource;
    fixtureFails "flake-13-7" ''rm -f "$work/binary-url.json"'' ''
      (self.lib.mkBinary { inherit system; }).drvPath
    '' "expected a set but found null";

  # INVENTORY: flake.14.1
  light-nix-flake-14-1 =
    let
      lock = builtins.fromJSON (builtins.readFile ../../flake.lock);
      rev = lock.nodes.nixpkgs.locked.rev;
    in
    assert builtins.match "[0-9a-f]{40}" rev != null;
    pass "flake-14-1";

  # INVENTORY: flake.14.2
  light-nix-flake-14-2 =
    let
      lock = builtins.fromJSON (builtins.readFile ../../flake.lock);
      original = lock.nodes.nixpkgs.original;
    in
    assert original.type == "github";
    assert original.owner == "NixOS";
    assert original.repo == "nixpkgs";
    assert original.ref == "nixos-unstable";
    pass "flake-14-2";

  # INVENTORY: flake.14.3
  light-nix-flake-14-3 =
    let
      lock = builtins.fromJSON (builtins.readFile ../../flake.lock);
      names = builtins.filter (name: lib.hasPrefix "nixpkgs" name) (builtins.attrNames lock.nodes);
    in
    assert builtins.length names == 1;
    pass "flake-14-3";

  # INVENTORY: flake.14.4
  light-nix-flake-14-4 =
    let
      flake = import ../../flake.nix;
      syntheticNixpkgs = {
        outPath = pkgs.path;
        lib = pkgs.lib;
        legacyPackages = builtins.listToAttrs [
          {
            name = system;
            value = pkgs;
          }
        ];
      };
      self' = flake.outputs {
        self = self';
        nixpkgs = syntheticNixpkgs;
      };
    in
    assert lib.hasPrefix "/nix/store/" self'.packages.${system}.default.drvPath;
    pass "flake-14-4";

  # INVENTORY: pkg.1.1
  light-nix-pkg-1-1 =
    assert package.name == "ojuny-login-splash-0.1.0";
    pass "pkg-1-1";

  # INVENTORY: pkg.1.2
  light-nix-pkg-1-2 = test "pkg-1-2" ''
    actual=$(${package}/bin/ojuny-login-splash --version)
    [ "$actual" = "ojuny-login-splash 0.1.0" ]
    touch $out
  '';

  # INVENTORY: pkg.1.3
  light-nix-pkg-1-3 =
    assert package.pname == "ojuny-login-splash";
    assert package.meta.mainProgram == "ojuny-login-splash";
    assert builtins.pathExists "${package}/bin/ojuny-login-splash";
    pass "pkg-1-3";

  # INVENTORY: pkg.2.1
  light-nix-pkg-2-1 = test "pkg-2-1" ''
    strings -a ${package}/bin/ojuny-login-splash | grep -qF ${assets}
    touch $out
  '';

  # INVENTORY: pkg.2.2
  light-nix-pkg-2-2 = test "pkg-2-2" ''
    strings -a ${package}/bin/ojuny-login-splash | grep -qF '0.1.0'
    touch $out
  '';

  # INVENTORY: pkg.2.3
  light-nix-pkg-2-3 = test "pkg-2-3" ''
    strings -a ${package}/bin/ojuny-login-splash | grep -qF ${pkgs.mesa}/share/glvnd/egl_vendor.d
    touch $out
  '';

  # INVENTORY: pkg.2.4
  light-nix-pkg-2-4 = test "pkg-2-4" ''
    strings -a ${package}/bin/ojuny-login-splash | grep -qF ${pkgs.mesa}/lib/dri
    touch $out
  '';

  # INVENTORY: pkg.2.5
  light-nix-pkg-2-5 =
    let
      overridden = pkgs.callPackage ../../nix/package.nix {
        assets = pkgs.callPackage ../../nix/assets.nix { background = "#101010"; };
      };
    in
    test "pkg-2-5" ''
      default_path=$(strings -a ${package}/bin/ojuny-login-splash | grep -oE '/nix/store/[a-z0-9]+-ojuny-login-splash-assets[^ ]*' | head -n1)
      overridden_path=$(strings -a ${overridden}/bin/ojuny-login-splash | grep -oE '/nix/store/[a-z0-9]+-ojuny-login-splash-assets[^ ]*' | head -n1)
      test -n "$default_path"
      test -n "$overridden_path"
      test "$default_path" != "$overridden_path"
      touch $out
    '';

  # INVENTORY: pkg.2.6
  light-nix-pkg-2-6 =
    assert lib.hasInfix "RPATH=" (builtins.readFile ../../nix/package.nix);
    assert lib.hasInfix "lib.makeLibraryPath [ libGL wayland mesa ]" (
      builtins.readFile ../../nix/package.nix
    );
    pass "pkg-2-6";

  # INVENTORY: pkg.3.1
  light-nix-pkg-3-1 = test "pkg-3-1" ''
    test -x ${package}/bin/ojuny-login-splash
    grep -qF 'install -Dm755 build/ojuny-login-splash' ${source}/nix/package.nix
    touch $out
  '';

  # INVENTORY: pkg.3.2
  light-nix-pkg-3-2 = test "pkg-3-2" ''
    find ${package} -maxdepth 2 -mindepth 1 | sort > actual
    printf '%s\n' ${package}/bin ${package}/bin/ojuny-login-splash > expected
    diff -u expected actual
    touch $out
  '';

  # INVENTORY: pkg.3.3
  light-nix-pkg-3-3 = test "pkg-3-3" ''
    [ "$(basename ${package}/bin/ojuny-login-splash)" = "${package.meta.mainProgram}" ]
    touch $out
  '';

  # INVENTORY: pkg.3.4
  light-nix-pkg-3-4 =
    assert lib.hasInfix "install -Dm755 build/ojuny-login-splash" (
      builtins.readFile ../../nix/package.nix
    );
    pass "pkg-3-4";

  # INVENTORY: pkg.4.1
  light-nix-pkg-4-1 = test "pkg-4-1" ''
    rpath=$(patchelf --print-rpath ${package}/bin/ojuny-login-splash)
    test -n "$rpath"
    echo "$rpath" | tr ':' '\n' | grep -qF ${pkgs.libGL}
    echo "$rpath" | tr ':' '\n' | grep -qF ${pkgs.wayland}
    echo "$rpath" | tr ':' '\n' | grep -qF ${pkgs.mesa}
    touch $out
  '';

  # INVENTORY: pkg.4.2
  light-nix-pkg-4-2 = test "pkg-4-2" ''
    rpath=$(patchelf --print-rpath ${package}/bin/ojuny-login-splash)
    ! echo "$rpath" | tr ':' '\n' | grep -qF ${pkgs.gcc}
    ! echo "$rpath" | tr ':' '\n' | grep -qF ${pkgs.gnumake}
    ! echo "$rpath" | tr ':' '\n' | grep -qF ${pkgs.wayland-scanner}
    touch $out
  '';

  # INVENTORY: pkg.4.3
  light-nix-pkg-4-3 = test "pkg-4-3" ''
    readelf -d ${package}/bin/ojuny-login-splash > dynamic
    grep 'NEEDED' dynamic | grep -qF libwayland-client
    ! grep 'NEEDED' dynamic | grep -qE 'libEGL|libGLESv2'
    ldd ${package}/bin/ojuny-login-splash > ldd.txt
    ! grep -q 'not found' ldd.txt
    touch $out
  '';

  # INVENTORY: pkg.4.4
  light-nix-pkg-4-4 = test "pkg-4-4" ''
    expected=${
      pkgs.lib.makeLibraryPath [
        pkgs.libGL
        pkgs.wayland
        pkgs.mesa
      ]
    }
    [ "$(patchelf --print-rpath ${package}/bin/ojuny-login-splash)" = "$expected" ]
    touch $out
  '';

  # INVENTORY: pkg.5.1
  light-nix-pkg-5-1 =
    assert package.meta.description == "Minimal Ojuny login splash for mango";
    pass "pkg-5-1";

  # INVENTORY: pkg.5.2
  light-nix-pkg-5-2 =
    assert package.meta.license.shortName == "gpl3Only";
    assert lib.hasInfix "GNU GENERAL PUBLIC LICENSE" (builtins.readFile ../../LICENSE);
    pass "pkg-5-2";

  # INVENTORY: pkg.5.3
  light-nix-pkg-5-3 = test "pkg-5-3" ''
    test -x "${package}/bin/${package.meta.mainProgram}"
    touch $out
  '';

  # INVENTORY: pkg.5.4
  light-nix-pkg-5-4 =
    assert package.meta.platforms == lib.platforms.linux;
    assert self.packages.aarch64-linux.default.pname == "ojuny-login-splash";
    pass "pkg-5-4";

  # INVENTORY: module.1.1
  light-nix-module-1-1 =
    let
      result = moduleFor { };
    in
    assert result.config.services.ojuny-login-splash.enable == false;
    assert result.config.systemd.user.services == { };
    pass "module-1-1";

  # INVENTORY: module.1.2
  light-nix-module-1-2 =
    let
      result = moduleFor { enable = true; };
    in
    assert result.config.systemd.user.services ? ojuny-login-splash;
    pass "module-1-2";

  # INVENTORY: module.1.3
  light-nix-module-1-3 =
    let
      result = moduleFor { enable = true; };
    in
    assert
      result.options.services.ojuny-login-splash.enable.description
      == "Whether to enable the Ojuny login splash.";
    pass "module-1-3";

  # INVENTORY: module.1.4
  light-nix-module-1-4 =
    let
      result = evalModule pkgs { enable = false; } [
        { config.home.username = "kept"; }
      ];
    in
    assert result.config.home.username == "kept";
    assert result.config.systemd.user.services == { };
    pass "module-1-4";

  # INVENTORY: module.1.5
  light-nix-module-1-5 =
    let
      result = moduleFor { enable = true; };
    in
    assert !(result.config ? mango);
    assert !(result.config ? wayland);
    assert !(result.config ? compositor);
    pass "module-1-5";

  # INVENTORY: module.2.1
  light-nix-module-2-1 =
    let
      result = moduleFor { enable = true; };
    in
    assert result.config.services.ojuny-login-splash.package.name == "ojuny-login-splash-0.1.0";
    pass "module-2-1";

  # INVENTORY: module.2.2
  light-nix-module-2-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        package = fixturePackage;
      });
    in
    assert lib.hasPrefix "${fixturePackage}/bin/ojuny-login-splash" service.Service.ExecStart;
    assert lib.hasPrefix "${fixturePackage}/bin/ojuny-login-splash" service.Service.ExecStop;
    pass "module-2-2";

  # INVENTORY: module.2.3
  light-nix-module-2-3 =
    assert
      !(builtins.tryEval (
        (moduleFor {
          enable = true;
          package = "/bin/false";
        }).config.services.ojuny-login-splash.package
      )).success;
    pass "module-2-3";

  # INVENTORY: module.2.4
  light-nix-module-2-4 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        package = fixturePackage;
      });
    in
    assert lib.hasPrefix "${fixturePackage}/bin/ojuny-login-splash" service.Service.ExecStart;
    pass "module-2-4";

  # INVENTORY: module.3.1
  light-nix-module-3-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasInfix "--seconds 10.000000" service.Service.ExecStart;
    pass "module-3-1";

  # INVENTORY: module.3.2
  light-nix-module-3-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        seconds = null;
      });
    in
    assert !(lib.hasInfix "--seconds" service.Service.ExecStart);
    pass "module-3-2";

  # INVENTORY: module.3.3
  light-nix-module-3-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        seconds = 0.0;
      });
    in
    assert lib.hasInfix "--seconds 0.000000" service.Service.ExecStart;
    pass "module-3-3";

  # INVENTORY: module.3.4
  light-nix-module-3-4 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        seconds = 0.5;
      });
    in
    assert lib.hasInfix "--seconds 0.500000" service.Service.ExecStart;
    pass "module-3-4";

  # INVENTORY: module.3.5
  light-nix-module-3-5 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        seconds = -1.0;
      });
    in
    assert lib.hasInfix "--seconds -1.000000" service.Service.ExecStart;
    pass "module-3-5";

  # INVENTORY: module.3.6
  light-nix-module-3-6 =
    assert
      !(builtins.tryEval (
        (moduleFor {
          enable = true;
          seconds = "10";
        }).config.services.ojuny-login-splash.seconds
      )).success;
    pass "module-3-6";

  # INVENTORY: module.4.1
  light-nix-module-4-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Unit.ConditionPathExists == [ "!%t/ojuny-login-splash.started" ];
    pass "module-4-1";

  # INVENTORY: module.4.2
  light-nix-module-4-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasInfix "/bin/touch %t/ojuny-login-splash.started" service.Service.ExecStartPre;
    pass "module-4-2";

  # INVENTORY: module.4.3
  light-nix-module-4-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        showOnRebuild = true;
      });
    in
    assert service.Unit.ConditionPathExists == [ ];
    assert service.Service.ExecStartPre == "";
    pass "module-4-3";

  # INVENTORY: module.4.5
  light-nix-module-4-5 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasPrefix "!%t/" (builtins.head service.Unit.ConditionPathExists);
    pass "module-4-5";

  # INVENTORY: module.5.1
  light-nix-module-5-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert !(lib.hasInfix "--fade " service.Service.ExecStart);
    pass "module-5-1";

  # INVENTORY: module.5.2
  light-nix-module-5-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        fade = 2.5;
      });
    in
    assert lib.hasInfix "--fade 2.500000" service.Service.ExecStart;
    pass "module-5-2";

  # INVENTORY: module.5.3
  light-nix-module-5-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        fade = 0.0;
      });
    in
    assert lib.hasInfix "--fade 0.000000" service.Service.ExecStart;
    pass "module-5-3";

  # INVENTORY: module.5.4
  light-nix-module-5-4 =
    assert
      !(builtins.tryEval (
        (moduleFor {
          enable = true;
          fade = "2";
        }).config.services.ojuny-login-splash.fade
      )).success;
    pass "module-5-4";

  # INVENTORY: module.5.5
  light-nix-module-5-5 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        fade = 2.5;
        seconds = 10.0;
      });
      start = service.Service.ExecStart;
    in
    assert lib.hasInfix "--seconds 10.000000" start;
    assert lib.hasInfix "--fade 2.500000" start;
    assert (builtins.match ".*--seconds [^ ]+ --fade [^ ]+.*" start) != null;
    pass "module-5-5";

  # INVENTORY: module.6.1
  light-nix-module-6-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasInfix "--fade-in 0.300000" service.Service.ExecStart;
    pass "module-6-1";

  # INVENTORY: module.6.2
  light-nix-module-6-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        fadeIn = 0.0;
      });
    in
    assert lib.hasInfix "--fade-in 0.000000" service.Service.ExecStart;
    pass "module-6-2";

  # INVENTORY: module.6.3
  light-nix-module-6-3 =
    assert
      !(builtins.tryEval (
        (moduleFor {
          enable = true;
          fadeIn = 1;
        }).config.services.ojuny-login-splash.fadeIn
      )).success;
    pass "module-6-3";

  # INVENTORY: module.6.4
  light-nix-module-6-4 =
    assert
      !(builtins.tryEval (
        (moduleFor {
          enable = true;
          fadeIn = "1";
        }).config.services.ojuny-login-splash.fadeIn
      )).success;
    pass "module-6-4";

  # INVENTORY: module.7.1
  light-nix-module-7-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasInfix "--fade-out 0.300000" service.Service.ExecStart;
    pass "module-7-1";

  # INVENTORY: module.7.2
  light-nix-module-7-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        fadeOut = 0.0;
      });
    in
    assert lib.hasInfix "--fade-out 0.000000" service.Service.ExecStart;
    pass "module-7-2";

  # INVENTORY: module.7.3
  light-nix-module-7-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        fadeOut = 20.0;
        seconds = 5.0;
      });
    in
    assert lib.hasInfix "--seconds 5.000000" service.Service.ExecStart;
    assert lib.hasInfix "--fade-out 20.000000" service.Service.ExecStart;
    pass "module-7-3";

  # INVENTORY: module.7.4
  light-nix-module-7-4 =
    assert
      !(builtins.tryEval (
        (moduleFor {
          enable = true;
          fadeOut = "1";
        }).config.services.ojuny-login-splash.fadeOut
      )).success;
    pass "module-7-4";

  # INVENTORY: module.8.1
  light-nix-module-8-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Unit.PartOf == [ "mango-session.target" ];
    assert service.Install.WantedBy == [ "mango-session.target" ];
    pass "module-8-1";

  # INVENTORY: module.8.2
  light-nix-module-8-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        sessionTarget = "custom.target";
      });
    in
    assert service.Unit.PartOf == [ "custom.target" ];
    assert service.Install.WantedBy == [ "custom.target" ];
    pass "module-8-2";

  # INVENTORY: module.8.3
  light-nix-module-8-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        sessionTarget = "custom.target";
      });
    in
    assert service.Unit.After == [ "graphical-session-pre.target" ];
    assert service.Unit.Before == [ "xdg-desktop-autostart.target" ];
    pass "module-8-3";

  # INVENTORY: module.8.4
  light-nix-module-8-4 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        sessionTarget = "";
      });
    in
    assert service.Unit.PartOf == [ "" ];
    pass "module-8-4";

  # INVENTORY: module.9.1
  light-nix-module-9-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        seconds = 10.0;
        fade = 2.5;
        fadeIn = 0.3;
        fadeOut = 0.3;
      });
    in
    assert lib.hasSuffix "--seconds 10.000000 --fade 2.500000 --fade-in 0.300000 --fade-out 0.300000"
      service.Service.ExecStart;
    pass "module-9-1";

  # INVENTORY: module.9.2
  light-nix-module-9-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasSuffix "--seconds 10.000000 --fade-in 0.300000 --fade-out 0.300000"
      service.Service.ExecStart;
    pass "module-9-2";

  # INVENTORY: module.9.3
  light-nix-module-9-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        seconds = null;
      });
      start = service.Service.ExecStart;
    in
    assert lib.hasSuffix "--fade-in 0.300000 --fade-out 0.300000" start;
    assert !(lib.hasInfix "--seconds" start);
    assert !(lib.hasInfix "  " start);
    pass "module-9-3";

  # INVENTORY: module.9.4
  light-nix-module-9-4 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert !(lib.hasInfix "\"" service.Service.ExecStart);
    assert !(lib.hasInfix "\\" service.Service.ExecStart);
    pass "module-9-4";

  # INVENTORY: module.9.5
  light-nix-module-9-5 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Service.ExecStop == "${package}/bin/ojuny-login-splash --quit";
    pass "module-9-5";

  # INVENTORY: module.10.1
  light-nix-module-10-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Unit.Description == "Ojuny login splash";
    pass "module-10-1";

  # INVENTORY: module.10.2
  light-nix-module-10-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Unit.PartOf == [ "mango-session.target" ];
    pass "module-10-2";

  # INVENTORY: module.10.3
  light-nix-module-10-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Unit.After == [ "graphical-session-pre.target" ];
    pass "module-10-3";

  # INVENTORY: module.10.4
  light-nix-module-10-4 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Unit.Before == [ "xdg-desktop-autostart.target" ];
    pass "module-10-4";

  # INVENTORY: module.10.5
  light-nix-module-10-5 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert !(service.Unit ? Wants);
    assert !(service.Unit ? Requires);
    pass "module-10-5";

  # INVENTORY: module.10.6
  light-nix-module-10-6 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert
      builtins.attrNames service == [
        "Install"
        "Service"
        "Unit"
      ];
    pass "module-10-6";

  # INVENTORY: module.11.1
  light-nix-module-11-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Service.Type == "exec";
    pass "module-11-1";

  # INVENTORY: module.11.2
  light-nix-module-11-2 =
    let
      service = serviceOf (moduleFor {
        enable = true;
        seconds = 10.0;
      });
    in
    assert
      service.Service.ExecStart
      == "${package}/bin/ojuny-login-splash --seconds 10.000000 --fade-in 0.300000 --fade-out 0.300000";
    pass "module-11-2";

  # INVENTORY: module.11.3
  light-nix-module-11-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Service.ExecStop == "${package}/bin/ojuny-login-splash --quit";
    pass "module-11-3";

  # INVENTORY: module.11.4
  light-nix-module-11-4 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Service.Restart == "no";
    pass "module-11-4";

  # INVENTORY: module.11.5
  light-nix-module-11-5 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Service.TimeoutStopSec == 1;
    pass "module-11-5";

  # INVENTORY: module.11.6
  light-nix-module-11-6 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert !(service.Service ? RemainAfterExit);
    assert !(service.Service ? User);
    assert !(service.Service ? Group);
    pass "module-11-6";

  # INVENTORY: module.12.1
  light-nix-module-12-1 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert service.Install.WantedBy == [ "mango-session.target" ];
    pass "module-12-1";

  # INVENTORY: module.13.3
  light-nix-module-13-3 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasPrefix "${pkgs.coreutils}/bin/touch " service.Service.ExecStartPre;
    pass "module-13-3";

  # INVENTORY: module.13.5
  light-nix-module-13-5 =
    let
      service = serviceOf (moduleFor {
        enable = true;
      });
    in
    assert lib.hasInfix "%t/ojuny-login-splash.started" service.Service.ExecStartPre;
    pass "module-13-5";

  # INVENTORY: build.8.1
  light-nix-build-8-1 =
    let
      inputs = self.devShells.${system}.default.nativeBuildInputs or [ ];
      has = prefix: lib.any (input: lib.hasPrefix prefix (input.name or "")) inputs;
    in
    assert has "gcc";
    assert has "gnumake";
    assert has "pkg-config";
    assert has "wayland";
    assert has "wayland-scanner";
    assert has "libglvnd";
    assert has "mesa";
    pass "build-8-1";

  # INVENTORY: build.8.2
  light-nix-build-8-2 = test "build-8-2" ''
    grep -qF 'python3.withPackages' ${source}/nix/devshell.nix
    grep -qF 'packages.pillow' ${source}/nix/devshell.nix
    grep -qF 'packages.numpy' ${source}/nix/devshell.nix
    python3 -c 'import PIL, numpy'
    touch $out
  '';

  # INVENTORY: build.8.3
  light-nix-build-8-3 =
    assert builtins.pathExists "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf";
    assert
      self.devShells.${system}.default.DEJAVU_FONT
      == "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf";
    pass "build-8-3";

  # INVENTORY: build.8.4
  light-nix-build-8-4 =
    assert self.devShells.${system}.default.ASSET_DIR == "build/assets";
    pass "build-8-4";

  # INVENTORY: build.8.5
  light-nix-build-8-5 =
    let
      hook = self.devShells.${system}.default.shellHook;
    in
    assert lib.hasInfix "export EGL_VENDOR_DIR" hook;
    assert lib.hasInfix "export GL_DRIVER_DIR" hook;
    assert lib.hasInfix "export RPATH" hook;
    pass "build-8-5";

  # INVENTORY: build.8.6
  light-nix-build-8-6 =
    assert lib.hasInfix "ojuny-login-splash: make assets && make test"
      self.devShells.${system}.default.shellHook;
    pass "build-8-6";

  # INVENTORY: build.8.7
  light-nix-build-8-7 =
    pkgs.runCommand "light-nix-build-8-7"
      {
        nativeBuildInputs = [
          pkgs.bash
          pkgs.coreutils
          pkgs.gnumake
          pkgs.gcc
          pkgs.pkg-config
          pkgs.wayland
          pkgs.wayland-scanner
          pkgs.libGL
          pkgs.mesa
          pkgs.dejavu_fonts
          python
        ];
      }
      ''
        cp -r ${source} work
        chmod -R u+w work
        cd work
        make assets CC=${pkgs.gcc}/bin/gcc ASSET_DIR=build/assets FONT=${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf
        make test CC=${pkgs.gcc}/bin/gcc
        touch $out
      '';

  # INVENTORY: build.8.8
  light-nix-build-8-8 =
    let
      inputs = self.devShells.${system}.default.nativeBuildInputs or [ ];
      has = prefix: lib.any (input: lib.hasPrefix prefix (input.name or "")) inputs;
    in
    assert has "strace";
    assert has "sway";
    assert has "wtype";
    assert has "grim";
    assert has "jq";
    pass "build-8-8";

  # INVENTORY: assets.1.1
  light-nix-assets-1-1 =
    let
      explicit = assetDrv { fontSize = 32; };
    in
    test "assets-1-1" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      meta=${assets}/meta
      [ "$($probe word "$meta" 0)" = 1 ]
      [ "$($probe word "$meta" 1)" = $((0x242424)) ]
      [ "$($probe word "$meta" 4)" = 512 ]
      [ "$($probe word "$meta" 7)" = 32 ]
      [ "$($probe word ${assets}/tips.meta 0)" = 1 ]
      [ "$($probe word ${assets}/tips.meta 1)" = 0 ]
      [ "$($probe word ${assets}/tips.meta 2)" = 10 ]
      cmp ${assets}/text.rgba ${explicit}/text.rgba
      touch $out
    '';

  # INVENTORY: assets.1.2
  light-nix-assets-1-2 =
    assert (assetDrv { }).name == "ojuny-login-splash-assets-0.1.0";
    pass "assets-1-2";

  # INVENTORY: assets.1.3
  light-nix-assets-1-3 =
    let
      changed = assetDrv {
        background = "#101010";
        foreground = "#ff0000";
      };
    in
    test "assets-1-3" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/meta 1)" = $((0x101010)) ]
      read -r index red green blue alpha <<< "$($probe first-opaque ${changed}/text.rgba)"
      [ "$red" = 255 ]
      [ "$green" = 0 ]
      [ "$blue" = 0 ]
      [ "$alpha" = 255 ]
      touch $out
    '';

  # INVENTORY: assets.1.4
  light-nix-assets-1-4 =
    let
      explicit = assetDrv {
        targetFills = [
          "#4F5B58"
          "#E67E80"
          "#7FBBB3"
          "#DBBC7F"
        ];
      };
    in
    test "assets-1-4" ''
      cmp ${assets}/logo.rgba ${explicit}/logo.rgba
      touch $out
    '';

  # INVENTORY: assets.1.5
  light-nix-assets-1-5 =
    let
      override = assetDrv {
        tips = [ "list-tip" ];
        tipsFile = fixtureTips "tips-one.txt" "file-tip\n";
      };
    in
    test "assets-1-5" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${override}/tips.meta 1)" = 1 ]
      test -f ${override}/tip-0.rgba
      test ! -e ${override}/tip-1.rgba
      touch $out
    '';

  # INVENTORY: assets.1.6
  light-nix-assets-1-6 =
    let
      changed = assetDrv { logoSrc = fixtureLogo8; };
    in
    test "assets-1-6" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/meta 2)" = 12 ]
      [ "$($probe word ${changed}/meta 3)" = 12 ]
      touch $out
    '';

  # INVENTORY: assets.1.7
  light-nix-assets-1-7 =
    let
      drv = assetDrv { };
    in
    assert drv.dontUnpack == true;
    assert drv.dontConfigure == true;
    assert drv.dontBuild == true;
    pass "assets-1-7";

  # INVENTORY: assets.1.8
  light-nix-assets-1-8 =
    let
      empty = assetDrv { tips = [ ]; };
    in
    test "assets-1-8" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${empty}/tips.meta 0)" = 1 ]
      [ "$($probe word ${empty}/tips.meta 1)" = 0 ]
      [ "$($probe word ${empty}/tips.meta 2)" = 10 ]
      touch $out
    '';

  # INVENTORY: assets.1.9
  light-nix-assets-1-9 =
    let
      shortText = assetDrv { text = "A"; };
    in
    test "assets-1-9" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      default_width=$($probe word ${assets}/meta 5)
      default_height=$($probe word ${assets}/meta 6)
      short_width=$($probe word ${shortText}/meta 5)
      short_height=$($probe word ${shortText}/meta 6)
      [ "$short_width" -lt "$default_width" ]
      [ "$short_height" -lt "$default_height" ]
      touch $out
    '';

  # INVENTORY: assets.1.10
  light-nix-assets-1-10 = test "assets-1-10" ''
    set +e
    python3 ${source}/scripts/gen-assets.py \
      --logo /nope/missing.png \
      --out-dir "$PWD/out" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf 2>err
    code=$?
    set -e
    [ "$code" -ne 0 ]
    grep -qF '/nope/missing.png' err
    touch $out
  '';

  # INVENTORY: assets.2.1
  light-nix-assets-2-1 =
    let
      changed = assetDrv {
        targetFills = [
          "#000000"
          "#ffffff"
          "#ff0000"
          "#00ff00"
        ];
      };
    in
    test "assets-2-1" ''
      python3 - ${source}/assets/ojuny-logo.png ${changed}/meta ${changed}/logo.rgba <<'PY'
      import struct, sys
      from PIL import Image

      source = Image.open(sys.argv[1]).convert("RGBA")
      meta = struct.unpack("<8I", open(sys.argv[2], "rb").read())
      data = open(sys.argv[3], "rb").read()
      border = (meta[2] - meta[4]) // 2
      width = meta[2]
      fills = [(0x4F, 0x5B, 0x58), (0xE6, 0x7E, 0x80), (0x7F, 0xBB, 0xB3), (0xDB, 0xBC, 0x7F)]
      targets = [(0, 0, 0), (255, 255, 255), (255, 0, 0), (0, 255, 0)]
      for fill, target in zip(fills, targets):
          found = None
          for y in range(source.height):
              for x in range(source.width):
                  if source.getpixel((x, y))[:3] == fill and source.getpixel((x, y))[3] == 255:
                      found = (x, y)
                      break
              if found:
                  break
          if found is None:
              raise SystemExit(f"source fill missing: {fill}")
          x, y = found
          index = ((y + border) * width + (x + border)) * 4
          pixel = tuple(data[index : index + 4])
          if pixel != (*target, 255):
              raise SystemExit(f"{fill} mapped to {pixel}, expected {target}")
      PY
      touch $out
    '';

  # INVENTORY: assets.2.2
  light-nix-assets-2-2 =
    let
      changed = assetDrv {
        logoSrc = fixtureLogoMid;
        targetFills = [
          "#000000"
          "#ffffff"
          "#ff0000"
          "#00ff00"
        ];
      };
    in
    test "assets-2-2" ''
      python3 - ${changed}/meta ${changed}/logo.rgba <<'PY'
      import struct, sys

      meta = struct.unpack("<8I", open(sys.argv[1], "rb").read())
      data = open(sys.argv[2], "rb").read()
      border = (meta[2] - meta[4]) // 2
      width = meta[2]
      index = ((border) * width + (1 + border)) * 4
      pixel = tuple(data[index : index + 4])
      if any(abs(value - 127) > 2 for value in pixel[:3]):
          raise SystemExit(f"blended pixel is {pixel}")
      PY
      touch $out
    '';

  # INVENTORY: assets.2.3
  light-nix-assets-2-3 =
    let
      changed = assetDrv {
        logoSrc = fixtureLogoMid;
        targetFills = [
          "#000000"
          "#ffffff"
          "#ff0000"
          "#00ff00"
        ];
      };
    in
    test "assets-2-3" ''
      python3 - ${changed}/meta ${changed}/logo.rgba <<'PY'
      import struct, sys

      meta = struct.unpack("<8I", open(sys.argv[1], "rb").read())
      data = open(sys.argv[2], "rb").read()
      border = (meta[2] - meta[4]) // 2
      width = meta[2]
      index = ((border) * width + (3 + border)) * 4
      pixel = tuple(data[index : index + 3])
      if pixel not in {(0, 0, 0), (255, 255, 255), (255, 0, 0), (0, 255, 0)}:
          raise SystemExit(f"outside colour became {pixel}")
      PY
      touch $out
    '';

  # INVENTORY: assets.2.4
  light-nix-assets-2-4 = test "assets-2-4" ''
    set +e
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/out" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf \
      --source-fills '#4F5B58' \
      --target-fills '#000000,#ffffff' 2>err
    code=$?
    set -e
    [ "$code" -ne 0 ]
    grep -qF 'source and target fill counts differ' err
    touch $out
  '';

  # INVENTORY: assets.2.5
  light-nix-assets-2-5 =
    let
      changed = assetDrv { sourceFills = [ ]; };
    in
    test "assets-2-5" ''
      ${python}/bin/python3 ${source}/tests/light-nix/probe.py cmp-content ${source}/assets/ojuny-logo.png ${changed}/logo.rgba ${changed}/meta
      touch $out
    '';

  # INVENTORY: assets.2.6
  light-nix-assets-2-6 =
    let
      changed = assetDrv {
        targetFills = [
          "#000000"
          "#ffffff"
          "#ff0000"
          "#00ff00"
        ];
      };
    in
    test "assets-2-6" ''
      ${python}/bin/python3 ${source}/tests/light-nix/probe.py cmp-alpha ${source}/assets/ojuny-logo.png ${changed}/logo.rgba ${changed}/meta
      touch $out
    '';

  # INVENTORY: assets.2.7
  light-nix-assets-2-7 =
    let
      changed = assetDrv {
        targetFills = [
          "#2e3440"
          "#4c566a"
          "#81a1c1"
          "#88c0d0"
        ];
      };
    in
    test "assets-2-7" ''
      python3 - ${source}/assets/ojuny-logo.png ${changed}/meta ${changed}/logo.rgba <<'PY'
      import struct, sys
      from PIL import Image

      source = Image.open(sys.argv[1]).convert("RGBA")
      meta = struct.unpack("<8I", open(sys.argv[2], "rb").read())
      data = open(sys.argv[3], "rb").read()
      border = (meta[2] - meta[4]) // 2
      width = meta[2]
      fills = [(0x4F, 0x5B, 0x58), (0xE6, 0x7E, 0x80), (0x7F, 0xBB, 0xB3), (0xDB, 0xBC, 0x7F)]
      targets = [(0x2E, 0x34, 0x40), (0x4C, 0x56, 0x6A), (0x81, 0xA1, 0xC1), (0x88, 0xC0, 0xD0)]
      for fill, target in zip(fills, targets):
          found = None
          for y in range(source.height):
              for x in range(source.width):
                  if source.getpixel((x, y))[:3] == fill and source.getpixel((x, y))[3] == 255:
                      found = (x, y)
                      break
              if found:
                  break
          if found is None:
              raise SystemExit(f"source fill missing: {fill}")
          x, y = found
          index = ((y + border) * width + (x + border)) * 4
          pixel = tuple(data[index : index + 3])
          if any(abs(pixel[i] - target[i]) > 2 for i in range(3)):
              raise SystemExit(f"{fill} mapped to {pixel}, expected {target}")
      PY
      touch $out
    '';

  # INVENTORY: assets.3.1
  light-nix-assets-3-1 = test "assets-3-1" ''
    python3 - ${assets}/meta <<'PY'
    import struct, sys
    meta = struct.unpack("<8I", open(sys.argv[1], "rb").read())
    content, padded = meta[4], meta[2]
    border = (padded - content) // 2
    if border != round(content * 22 / 100):
        raise SystemExit(f"border {border} for content {content}")
    PY
    touch $out
  '';

  # INVENTORY: assets.3.2
  light-nix-assets-3-2 = test "assets-3-2" ''
    python3 - ${assets}/meta ${assets}/logo.rgba <<'PY'
    import struct, sys
    meta = struct.unpack("<8I", open(sys.argv[1], "rb").read())
    data = open(sys.argv[2], "rb").read()
    width, height = meta[2], meta[3]
    border = (meta[2] - meta[4]) // 2
    for y in range(height):
        for x in range(width):
            if x < border or y < border or x >= width - border or y >= height - border:
                index = (y * width + x) * 4
                if data[index + 3] != 0:
                    raise SystemExit(f"border pixel {x},{y} is opaque")
    PY
    touch $out
  '';

  # INVENTORY: assets.3.3
  light-nix-assets-3-3 =
    let
      changed = assetDrv { borderPercent = 0; };
    in
    test "assets-3-3" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/meta 2)" = "$($probe word ${changed}/meta 4)" ]
      touch $out
    '';

  # INVENTORY: assets.3.4
  light-nix-assets-3-4 = test "assets-3-4" ''
    python3 - ${assets}/meta <<'PY'
    import struct, sys
    meta = struct.unpack("<8I", open(sys.argv[1], "rb").read())
    if not (meta[2] > meta[4] and meta[3] > meta[4]):
        raise SystemExit(f"bad padded/content words: {meta}")
    PY
    touch $out
  '';

  # INVENTORY: assets.3.5
  light-nix-assets-3-5 =
    let
      changed = assetDrv { borderPercent = 10.6; };
    in
    test "assets-3-5" ''
      python3 - ${changed}/meta <<'PY'
      import struct, sys
      meta = struct.unpack("<8I", open(sys.argv[1], "rb").read())
      content = meta[4]
      border = (meta[2] - content) // 2
      if border != round(content * 10.6 / 100):
          raise SystemExit(f"border {border} for content {content}")
      PY
      touch $out
    '';

  # INVENTORY: assets.4.1
  light-nix-assets-4-1 =
    let
      large = assetDrv { fontSize = 48; };
    in
    test "assets-4-1" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${large}/meta 6)" -gt "$($probe word ${assets}/meta 6)" ]
      touch $out
    '';

  # INVENTORY: assets.4.2
  light-nix-assets-4-2 =
    let
      changed = assetDrv {
        text = "Hi";
        fontSize = 32;
      };
    in
    test "assets-4-2" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      read -r expected_width expected_height <<< "$($probe bbox ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf 32 Hi)"
      [ "$($probe word ${changed}/meta 5)" = "$expected_width" ]
      [ "$($probe word ${changed}/meta 6)" = "$expected_height" ]
      touch $out
    '';

  # INVENTORY: assets.4.3
  light-nix-assets-4-3 =
    let
      changed = assetDrv { foreground = "#00ff00"; };
    in
    test "assets-4-3" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      read -r index red green blue alpha <<< "$($probe first-opaque ${changed}/text.rgba)"
      [ "$red" = 0 ]
      [ "$green" = 255 ]
      [ "$blue" = 0 ]
      [ "$alpha" = 255 ]
      touch $out
    '';

  # INVENTORY: assets.4.4
  light-nix-assets-4-4 = test "assets-4-4" ''
    set +e
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/out" \
      --font /nope/missing.ttf 2>err
    code=$?
    set -e
    [ "$code" -ne 0 ]
    grep -qF 'cannot open resource' err
    touch $out
  '';

  # INVENTORY: assets.4.5
  light-nix-assets-4-5 =
    let
      changed = assetDrv { text = ""; };
    in
    test "assets-4-5" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/meta 5)" = 1 ]
      [ "$($probe word ${changed}/meta 6)" = 1 ]
      [ "$($probe size ${changed}/text.rgba)" = 4 ]
      [ "$(od -An -tu1 ${changed}/text.rgba | tr -d ' \n')" = 0000 ]
      touch $out
    '';

  # INVENTORY: assets.4.6
  light-nix-assets-4-6 =
    let
      large = assetDrv { fontSize = 64; };
    in
    test "assets-4-6" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${large}/meta 6)" -gt "$($probe word ${assets}/meta 6)" ]
      touch $out
    '';

  # INVENTORY: assets.5.1
  light-nix-assets-5-1 =
    let
      changed = assetDrv { textGap = 17; };
    in
    test "assets-5-1" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/meta 7)" = 17 ]
      touch $out
    '';

  # INVENTORY: assets.5.2
  light-nix-assets-5-2 =
    let
      changed = assetDrv { textGap = 0; };
    in
    test "assets-5-2" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/meta 7)" = 0 ]
      touch $out
    '';

  # INVENTORY: assets.5.3
  light-nix-assets-5-3 =
    let
      changed = assetDrv { textGap = 5000; };
    in
    test "assets-5-3" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/meta 7)" = 5000 ]
      touch $out
    '';

  # INVENTORY: assets.5.4
  light-nix-assets-5-4 = test "assets-5-4" ''
    set +e
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/out" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf \
      --text-gap -1 2>err
    code=$?
    set -e
    [ "$code" -ne 0 ]
    grep -qF 'text gap must not be negative' err
    touch $out
  '';

  # INVENTORY: assets.6.1
  light-nix-assets-6-1 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
    in
    test "assets-6-1" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/tips.meta 0)" = 1 ]
      [ "$($probe word ${changed}/tips.meta 1)" = 2 ]
      [ "$($probe word ${changed}/tips.meta 2)" = 10 ]
      [ "$($probe size ${changed}/tips.meta)" = 28 ]
      test -f ${changed}/tip-0.rgba
      test -f ${changed}/tip-1.rgba
      touch $out
    '';

  # INVENTORY: assets.6.2
  light-nix-assets-6-2 =
    let
      fileOnly = assetDrv { tips = [ "file-tip" ]; };
      override = assetDrv {
        tips = [ "list-tip" ];
        tipsFile = fixtureTips "tips-file.txt" "file-tip\n";
      };
    in
    test "assets-6-2" ''
      cmp ${override}/tip-0.rgba ${fileOnly}/tip-0.rgba
      test ! -e ${override}/tip-1.rgba
      touch $out
    '';

  # INVENTORY: assets.6.3
  light-nix-assets-6-3 =
    let
      mixed = fixtureTips "tips-mixed.txt" "\n# comment\na\nb\n";
      changed = assetDrv { tipsFile = mixed; };
    in
    test "assets-6-3" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/tips.meta 1)" = 2 ]
      find ${changed} -maxdepth 1 -name 'tip-*.rgba' -printf '%f\n' | sort > actual
      printf '%s\n' tip-0.rgba tip-1.rgba > expected
      diff -u expected actual
      touch $out
    '';

  # INVENTORY: assets.6.4
  light-nix-assets-6-4 =
    let
      empty = fixtureTips "tips-empty.txt" "";
      changed = assetDrv { tipsFile = empty; };
    in
    test "assets-6-4" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/tips.meta 0)" = 1 ]
      [ "$($probe word ${changed}/tips.meta 1)" = 0 ]
      [ "$($probe word ${changed}/tips.meta 2)" = 10 ]
      touch $out
    '';

  # INVENTORY: assets.6.5
  light-nix-assets-6-5 =
    let
      ordered = fixtureTips "tips-order.txt" "first\nsecond\n";
      changed = assetDrv { tipsFile = ordered; };
      first = assetDrv { tips = [ "first" ]; };
      second = assetDrv { tips = [ "second" ]; };
    in
    test "assets-6-5" ''
      cmp ${changed}/tip-0.rgba ${first}/tip-0.rgba
      cmp ${changed}/tip-1.rgba ${second}/tip-0.rgba
      touch $out
    '';

  # INVENTORY: assets.6.6
  light-nix-assets-6-6 =
    let
      crlf = fixtureTips "tips-crlf.txt" "first\r\nsecond\r\n";
      lf = fixtureTips "tips-lf.txt" "first\nsecond\n";
      changed = assetDrv { tipsFile = crlf; };
      reference = assetDrv { tipsFile = lf; };
    in
    test "assets-6-6" ''
      cmp ${changed}/tip-0.rgba ${reference}/tip-0.rgba
      cmp ${changed}/tip-1.rgba ${reference}/tip-1.rgba
      touch $out
    '';

  # INVENTORY: assets.6.7
  light-nix-assets-6-7 =
    let
      changed = assetDrv { tips = [ "héllo" ]; };
    in
    test "assets-6-7" ''
      test -f ${changed}/tip-0.rgba
      touch $out
    '';

  # INVENTORY: assets.7.1
  light-nix-assets-7-1 =
    let
      defaultTip = assetDrv { tips = [ "a" ]; };
      explicit = assetDrv {
        tips = [ "a" ];
        tipFontSize = 18;
      };
    in
    test "assets-7-1" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      cmp ${defaultTip}/tip-0.rgba ${explicit}/tip-0.rgba
      read -r index red green blue alpha <<< "$($probe first-opaque ${defaultTip}/tip-0.rgba)"
      [ "$red" = 168 ]
      [ "$green" = 153 ]
      [ "$blue" = 132 ]
      [ "$alpha" = 255 ]
      touch $out
    '';

  # INVENTORY: assets.7.2
  light-nix-assets-7-2 =
    let
      changed = assetDrv {
        tips = [ "a" ];
        tipForeground = "#0000ff";
      };
    in
    test "assets-7-2" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      read -r index red green blue alpha <<< "$($probe first-opaque ${changed}/tip-0.rgba)"
      [ "$red" = 0 ]
      [ "$green" = 0 ]
      [ "$blue" = 255 ]
      [ "$alpha" = 255 ]
      touch $out
    '';

  # INVENTORY: assets.7.3
  light-nix-assets-7-3 =
    let
      small = assetDrv {
        tips = [ "a" ];
        tipFontSize = 18;
      };
      large = assetDrv {
        tips = [ "a" ];
        tipFontSize = 36;
      };
    in
    test "assets-7-3" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${large}/tips.meta 4)" -gt "$($probe word ${small}/tips.meta 4)" ]
      touch $out
    '';

  # INVENTORY: assets.7.4
  light-nix-assets-7-4 =
    let
      changed = assetDrv { tips = [ "a" ]; };
    in
    test "assets-7-4" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/tips.meta 2)" = 10 ]
      touch $out
    '';

  # INVENTORY: assets.7.5
  light-nix-assets-7-5 = test "assets-7-5" ''
    set +e
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/out" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf \
      --tip-font-size 0 2>err
    code=$?
    set -e
    [ "$code" -ne 0 ]
    grep -qF 'tip font size must be positive' err
    touch $out
  '';

  # INVENTORY: assets.7.6
  light-nix-assets-7-6 = test "assets-7-6" ''
    set +e
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/out" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf \
      --tip-gap -1 2>err
    code=$?
    set -e
    [ "$code" -ne 0 ]
    grep -qF 'tip gap must not be negative' err
    touch $out
  '';

  # INVENTORY: assets.8.1
  light-nix-assets-8-1 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
    in
    test "assets-8-1" ''
      find ${changed} -maxdepth 1 -type f -printf '%f\n' | sort > actual
      printf '%s\n' logo.rgba meta text.rgba tip-0.rgba tip-1.rgba tips.meta > expected
      diff -u expected actual
      touch $out
    '';

  # INVENTORY: assets.8.2
  light-nix-assets-8-2 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
    in
    test "assets-8-2" ''
      [ "$(find ${changed} -maxdepth 1 -type f | wc -l)" = 6 ]
      touch $out
    '';

  # INVENTORY: assets.8.3
  light-nix-assets-8-3 = test "assets-8-3" ''
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/new/deep" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf
    test -f "$PWD/new/deep/meta"
    touch $out
  '';

  # INVENTORY: assets.8.4
  light-nix-assets-8-4 = test "assets-8-4" ''
    three=$(mktemp)
    printf 'a\nb\nc\n' > "$three"
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/out" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf \
      --tips-file "$three"
    one=$(mktemp)
    printf 'a\n' > "$one"
    python3 ${source}/scripts/gen-assets.py \
      --logo ${source}/assets/ojuny-logo.png \
      --out-dir "$PWD/out" \
      --font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf \
      --tips-file "$one"
    test -f "$PWD/out/tip-1.rgba"
    test -f "$PWD/out/tip-2.rgba"
    [ "$(${python}/bin/python3 ${source}/tests/light-nix/probe.py word "$PWD/out/tips.meta" 1)" = 1 ]
    touch $out
  '';

  # INVENTORY: assets.8.5
  light-nix-assets-8-5 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
    in
    test "assets-8-5" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      $probe check-rgba ${changed}/logo.rgba "$($probe word ${changed}/meta 2)" "$($probe word ${changed}/meta 3)"
      $probe check-rgba ${changed}/text.rgba "$($probe word ${changed}/meta 5)" "$($probe word ${changed}/meta 6)"
      $probe check-rgba ${changed}/tip-0.rgba "$($probe word ${changed}/tips.meta 3)" "$($probe word ${changed}/tips.meta 4)"
      $probe check-rgba ${changed}/tip-1.rgba "$($probe word ${changed}/tips.meta 5)" "$($probe word ${changed}/tips.meta 6)"
      touch $out
    '';

  # INVENTORY: assets.9.1
  light-nix-assets-9-1 =
    assert builtins.pathExists "${assets}/meta";
    test "assets-9-1" ''
      [ "$(${python}/bin/python3 ${source}/tests/light-nix/probe.py size ${assets}/meta)" = 32 ]
      touch $out
    '';

  # INVENTORY: assets.9.2
  light-nix-assets-9-2 = test "assets-9-2" ''
    [ "$(${python}/bin/python3 ${source}/tests/light-nix/probe.py word ${assets}/meta 0)" = 1 ]
    touch $out
  '';

  # INVENTORY: assets.9.3
  light-nix-assets-9-3 =
    let
      changed = assetDrv { background = "#123456"; };
    in
    test "assets-9-3" ''
      [ "$(${python}/bin/python3 ${source}/tests/light-nix/probe.py word ${changed}/meta 1)" = $((0x123456)) ]
      touch $out
    '';

  # INVENTORY: assets.9.4
  light-nix-assets-9-4 =
    let
      changed = assetDrv { borderPercent = 22; };
    in
    test "assets-9-4" ''
      python3 - ${changed}/meta <<'PY'
      import struct, sys
      meta = struct.unpack("<8I", open(sys.argv[1], "rb").read())
      if not (meta[2] > meta[4] and meta[3] > meta[4]):
          raise SystemExit(f"bad metadata: {meta}")
      PY
      touch $out
    '';

  # INVENTORY: assets.9.5
  light-nix-assets-9-5 =
    let
      changed = assetDrv { text = "Hi"; };
    in
    test "assets-9-5" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      $probe check-rgba ${changed}/text.rgba "$($probe word ${changed}/meta 5)" "$($probe word ${changed}/meta 6)"
      [ "$($probe word ${changed}/meta 5)" -gt 0 ]
      [ "$($probe word ${changed}/meta 6)" -gt 0 ]
      touch $out
    '';

  # INVENTORY: assets.9.6
  light-nix-assets-9-6 =
    let
      changed = assetDrv { textGap = 32; };
    in
    test "assets-9-6" ''
      [ "$(${python}/bin/python3 ${source}/tests/light-nix/probe.py word ${changed}/meta 7)" = 32 ]
      touch $out
    '';

  # INVENTORY: assets.10.1
  light-nix-assets-10-1 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
    in
    test "assets-10-1" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${changed}/tips.meta 0)" = 1 ]
      [ "$($probe size ${changed}/tips.meta)" -ge 12 ]
      touch $out
    '';

  # INVENTORY: assets.10.2
  light-nix-assets-10-2 =
    let
      two = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
      one = assetDrv { tips = [ "a" ]; };
    in
    test "assets-10-2" ''
      probe="${python}/bin/python3 ${source}/tests/light-nix/probe.py"
      [ "$($probe word ${two}/tips.meta 1)" = "$(find ${two} -maxdepth 1 -name 'tip-*.rgba' | wc -l)" ]
      [ "$($probe word ${one}/tips.meta 1)" = "$(find ${one} -maxdepth 1 -name 'tip-*.rgba' | wc -l)" ]
      touch $out
    '';

  # INVENTORY: assets.10.3
  light-nix-assets-10-3 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
    in
    test "assets-10-3" ''
      python3 - ${changed}/tips.meta ${changed}/tip-0.rgba ${changed}/tip-1.rgba <<'PY'
      import struct, sys
      words = struct.unpack("<" + "I" * (len(open(sys.argv[1], "rb").read()) // 4), open(sys.argv[1], "rb").read())
      for index, path in enumerate(sys.argv[2:]):
          width, height = words[3 + 2 * index], words[4 + 2 * index]
          if len(open(path, "rb").read()) != width * height * 4:
              raise SystemExit(f"pair {index} does not match {path}")
      PY
      touch $out
    '';

  # INVENTORY: assets.10.4
  light-nix-assets-10-4 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
      };
    in
    test "assets-10-4" ''
      [ "$(${python}/bin/python3 ${source}/tests/light-nix/probe.py size ${changed}/tips.meta)" = 28 ]
      touch $out
    '';

  # INVENTORY: assets.10.5
  light-nix-assets-10-5 =
    let
      changed = assetDrv {
        tips = [
          "a"
          "b"
        ];
        tipGap = 7;
      };
    in
    test "assets-10-5" ''
      [ "$(${python}/bin/python3 ${source}/tests/light-nix/probe.py word ${changed}/tips.meta 2)" = 7 ]
      touch $out
    '';

  # INVENTORY: release.3.1
  light-nix-release-3-1 = test "release-3-1" ''
    grep -qF 'nix bundle .#packages.x86_64-linux.default -o dist/ojuny-login-splash' ${source}/.github/workflows/release.yml
    test -x ${package}/bin/ojuny-login-splash
    touch $out
  '';

  # INVENTORY: release.3.2
  light-nix-release-3-2 = test "release-3-2" ''
    mkdir dist
    cp -L ${package}/bin/ojuny-login-splash dist/ojuny-login-splash
    cp -L dist/ojuny-login-splash dist/ojuny-login-splash.bin
    rm dist/ojuny-login-splash
    test -f dist/ojuny-login-splash.bin
    test ! -L dist/ojuny-login-splash.bin
    test ! -e dist/ojuny-login-splash
    touch $out
  '';

  # INVENTORY: release.3.3
  light-nix-release-3-3 = test "release-3-3" ''
    [ "$(${package}/bin/ojuny-login-splash --version)" = "ojuny-login-splash 0.1.0" ]
    touch $out
  '';

  # INVENTORY: release.5.1
  light-nix-release-5-1 = test "release-5-1" ''
    grep -qF 'github:NixOS/nixpkgs/nixos-unstable' ${releaseFlake}/flake/flake.nix
    touch $out
  '';

  # INVENTORY: release.5.2
  light-nix-release-5-2 = test "release-5-2" ''
    grep -qF 'github:ojuny-project/ojuny-login-splash/v1.2.3' ${releaseFlake}/flake/flake.nix
    touch $out
  '';

  # INVENTORY: release.5.3
  light-nix-release-5-3 = evaluateReleaseFlake "builtins.attrNames self.packages.${system}" ''["default","ojuny-login-splash"]'';

  # INVENTORY: release.5.4
  light-nix-release-5-4 = test "release-5-4" ''
    tar tzf ${releaseFlake}/ojuny-login-splash-flake.tar.gz > entries
    printf '%s\n' flake.nix > expected
    diff -u expected entries
    touch $out
  '';

  # INVENTORY: release.5.5
  light-nix-release-5-5 = evaluateReleaseFlake "toString self.packages.${system}.default" (
    builtins.toJSON "${package}"
  );

  # INVENTORY: release.8.1
  light-nix-release-8-1 = test "release-8-1" ''
    test -d ${fixtureBinary}/libexec/ojuny-login-splash/dat
    touch $out
  '';

  # INVENTORY: release.8.2
  light-nix-release-8-2 = test "release-8-2" ''
    test -f ${fixtureBinary}/libexec/ojuny-login-splash/dat/nix/store/aaaa-app-startup
    grep -qF '/nix/store/bbbb-app/bin/ojuny-login-splash' ${fixtureBinary}/libexec/ojuny-login-splash/dat/nix/store/aaaa-app-startup
    touch $out
  '';

  # INVENTORY: release.8.3
  light-nix-release-8-3 =
    assert lib.hasInfix "binary: could not find the bundled application path" (
      builtins.readFile ../../nix/binary.nix
    );
    assert builtins.pathExists "${fixtureNoStartupFile}";
    pass "release-8-3";

  # INVENTORY: release.8.4
  light-nix-release-8-4 = test "release-8-4" ''
    test -f ${fixtureBinary}/share/applications/probe.txt
    test -r ${fixtureBinary}/share/applications/probe.txt
    touch $out
  '';

  # INVENTORY: release.8.5
  light-nix-release-8-5 = test "release-8-5" ''
    wrapper=${fixtureBinary}/bin/ojuny-login-splash
    grep -qF 'cd "${fixtureBinary}/libexec/ojuny-login-splash/dat"' "$wrapper"
    grep -qF '. ../env' "$wrapper"
    grep -qF 'exec ../run "$@"' "$wrapper"
    touch $out
  '';

  # INVENTORY: release.8.6
  light-nix-release-8-6 = test "release-8-6" ''
    test -x ${fixtureBinary}/bin/ojuny-login-splash
    ! grep -qF -- '--extract' ${fixtureBinary}/bin/ojuny-login-splash
    touch $out
  '';

  # INVENTORY: release.8.7
  light-nix-release-8-7 = test "release-8-7" ''
    test -f ${fixtureBinaryPostInstall}/postinstall-marker
    touch $out
  '';

  # INVENTORY: release.8.8
  light-nix-release-8-8 =
    assert fixtureBinary.src.name == "ojuny-login-splash.bin";
    pass "release-8-8";

  # INVENTORY: release.8.9
  light-nix-release-8-9 =
    assert lib.any (type: type.shortName == "binaryNativeCode") fixtureBinary.meta.sourceProvenance;
    pass "release-8-9";

  # INVENTORY: release.9.1
  light-nix-release-9-1 =
    assert lib.hasPrefix "/nix/store/" fixtureBinary.drvPath;
    pass "release-9-1";

  # INVENTORY: release.9.2
  light-nix-release-9-2 =
    assert !(builtins.tryEval ((self.lib.mkBinary { system = "aarch64-linux"; }).drvPath)).success;
    pass "release-9-2";

  # INVENTORY: release.9.3
  light-nix-release-9-3 =
    assert lib.hasInfix "binary-url.json records a" (builtins.readFile ../../nix/binary.nix);
    assert lib.hasInfix "info.system" (builtins.readFile ../../nix/binary.nix);
    pass "release-9-3";

  # INVENTORY: release.9.4
  light-nix-release-9-4 =
    assert fixtureBinary.meta.platforms == [ system ];
    pass "release-9-4";

  # INVENTORY: release.10.1
  light-nix-release-10-1 =
    assert
      builtins.attrNames binaryInfo == [
        "latest"
        "releases"
        "repo"
        "system"
      ];
    pass "release-10-1";

  # INVENTORY: release.10.2
  light-nix-release-10-2 =
    assert binaryInfo.releases ? ${binaryInfo.latest};
    pass "release-10-2";

  # INVENTORY: release.10.3
  light-nix-release-10-3 =
    assert lib.all (release: release ? tag && release ? version && release ? packages) (
      builtins.attrValues binaryInfo.releases
    );
    pass "release-10-3";

  # INVENTORY: release.10.4
  light-nix-release-10-4 =
    let
      packages = lib.concatMap (release: builtins.attrValues release.packages) (
        builtins.attrValues binaryInfo.releases
      );
    in
    assert lib.all (
      package: package ? file && package ? url && package ? hash && lib.hasSuffix package.file package.url
    ) packages;
    pass "release-10-4";

  # INVENTORY: release.10.5
  light-nix-release-10-5 =
    let
      hashes = lib.concatMap (
        release: map (package: package.hash) (builtins.attrValues release.packages)
      ) (builtins.attrValues binaryInfo.releases);
    in
    assert lib.all (hash: lib.hasPrefix "sha256-" hash && builtins.stringLength hash == 51) hashes;
    pass "release-10-5";

  # INVENTORY: release.10.6
  light-nix-release-10-6 = test "release-10-6" ''
    jq empty ${source}/binary-url.json
    [ "$(tail -c1 ${source}/binary-url.json | od -An -tx1 | tr -d ' \n')" = 0a ]
    touch $out
  '';

  # INVENTORY: release.10.7
  light-nix-release-10-7 =
    assert lib.hasPrefix "/nix/store/" (self.lib.mkBinary { system = "x86_64-linux"; }).drvPath;
    pass "release-10-7";
}
// lib.optionalAttrs (system == "x86_64-linux") {
  # INVENTORY: flake.4.1
  light-nix-flake-4-1 =
    assert self.packages.x86_64-linux ? ojuny-login-splash-binary;
    assert lib.hasPrefix "/nix/store/" self.packages.x86_64-linux.ojuny-login-splash-binary.drvPath;
    pass "flake-4-1";

  # INVENTORY: flake.4.6
  light-nix-flake-4-6 = test "flake-4-6" ''
    test -x ${self.packages.x86_64-linux.ojuny-login-splash-binary}/bin/ojuny-login-splash
    touch $out
  '';
}
