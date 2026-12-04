{
  description = "Minimal Ojuny login splash for mango";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      eachSystem =
        function: nixpkgs.lib.genAttrs systems (system: function nixpkgs.legacyPackages.${system});

      binaryInfo =
        if builtins.pathExists ./binary-url.json then
          builtins.fromJSON (builtins.readFile ./binary-url.json)
        else
          null;

      mkBinary =
        {
          system,
          tag ? (
            if binaryInfo == null then
              throw "ojuny-login-splash: binary-url.json is missing"
            else
              binaryInfo.latest
          ),
          package ? "ojuny-login-splash",
        }:
        let
          release =
            if binaryInfo == null then
              throw "ojuny-login-splash: binary-url.json is missing"
            else
              binaryInfo.releases.${tag}
                or (throw "ojuny-login-splash: release '${tag}' is not recorded in binary-url.json");
          packageInfo =
            release.packages.${package}
              or (throw "ojuny-login-splash: package '${package}' is not recorded in release '${tag}'");
          pkgs = import nixpkgs { inherit system; };
        in
        pkgs.callPackage ./nix/binary.nix {
          name = package;
          program = packageInfo.program or package;
          inherit (packageInfo) file;
          info = {
            inherit (binaryInfo) repo system;
            inherit (release) tag version;
            inherit (packageInfo) url hash;
          };
        };
    in
    {
      packages = eachSystem (
        pkgs:
        {
          assets = pkgs.callPackage ./nix/assets.nix { };
          default = pkgs.callPackage ./nix/package.nix {
            assets = pkgs.callPackage ./nix/assets.nix { };
          };
        }
        //
          nixpkgs.lib.optionalAttrs
            (
              binaryInfo != null
              && binaryInfo.system == pkgs.stdenv.hostPlatform.system
              && binaryInfo.latest != ""
            )
            {
              ojuny-login-splash-binary = mkBinary {
                system = pkgs.stdenv.hostPlatform.system;
              };
            }
      );

      devShells = eachSystem (pkgs: {
        default = pkgs.callPackage ./nix/devshell.nix { };
      });

      checks = eachSystem (
        pkgs:
        {
          unit = pkgs.callPackage ./nix/checks.nix { };
          default = pkgs.runCommand "check-default" { } ''
            echo ${self.checks.${pkgs.stdenv.hostPlatform.system}.unit} >/dev/null
            touch $out
          '';
        }
        // import ./tests/light-nix/checks.nix {
          inherit pkgs binaryInfo;
          lib = pkgs.lib;
          inherit self nixpkgs;
        }
      );

      apps = eachSystem (pkgs: {
        default = {
          type = "app";
          program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/ojuny-login-splash";
          meta = {
            description = "Run the Ojuny login splash";
          };
        };
        ci = {
          type = "app";
          program = "${
            pkgs.writeShellApplication {
              name = "ci";
              runtimeInputs = [ pkgs.nix ];
              text = ''
                exec nix flake check "$@"
              '';
            }
          }/bin/ci";
          meta = {
            description = "Run nix flake check";
          };
        };
      });

      homeManagerModules.default = import ./nix/module.nix self;
      nixosModules.default = import ./nix/nixos.nix self;
      nixosModules.ojuny-login-splash = import ./nix/nixos.nix self;
    }
    // {
      hydraJobs = {
        x86_64-linux =
          let
            lib = nixpkgs.lib;
            pkgs = nixpkgs.legacyPackages.x86_64-linux;
            packageOutputs = lib.filterAttrs (_: lib.isDerivation) (self.packages.x86_64-linux or { });
            systemOutputs = lib.filterAttrs (
              _: configuration: (configuration.pkgs.stdenv.hostPlatform.system or null) == "x86_64-linux"
            ) (self.nixosConfigurations or { });
            entries =
              lib.mapAttrsToList (name: package: {
                name = "package-${name}";
                path = package;
              }) packageOutputs
              ++ lib.mapAttrsToList (name: configuration: {
                name = "system-${name}";
                path = configuration.config.system.build.toplevel;
              }) systemOutputs;
          in
          packageOutputs
          // lib.mapAttrs' (
            name: configuration: lib.nameValuePair "system-${name}" configuration.config.system.build.toplevel
          ) systemOutputs
          // {
            full = pkgs.linkFarm "ojuny-login-splash-full" entries;
            checks = self.checks.x86_64-linux;
          };
        aarch64-linux = self.checks.aarch64-linux;
      };
      lib.mkBinary = mkBinary;
    };
}
