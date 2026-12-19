{
  description = "A CLI todo tool that reads and writes markdown files";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
      git-hooks,
    }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      mkPkgs =
        system:
        import nixpkgs {
          inherit system;
          overlays = [ rust-overlay.overlays.default ];
        };

      # installed into .git/hooks by the dev shell
      mkPreCommitCheck =
        system:
        git-hooks.lib.${system}.run {
          src = ./.;
          hooks = {
            commitizen.enable = true;
          };
        };

      # shared between shell and build output
      mkToolchain =
        pkgs:
        pkgs.rust-bin.stable.latest.default.override {
          extensions = [
            "rust-src"
            "rust-analyzer"
            "clippy"
            "rustfmt"
          ];
        };

      mkPackage =
        pkgs:
        let
          manifest = (lib.importTOML ./Cargo.toml).package;
          toolchain = mkToolchain pkgs;
        in
        pkgs.rustPlatform.buildRustPackage {
          pname = manifest.name;
          version = manifest.version;

          src = ./.;
          cargoLock.lockFile = ./Cargo.lock;

          rustc = toolchain;
          cargo = toolchain;

          nativeBuildInputs = [ pkgs.pkg-config ];

          meta = {
            description = manifest.description;
            license = lib.licenses.gpl3Only;
            mainProgram = "todo";
          };
        };

      mkDevShell =
        system:
        let
          pkgs = mkPkgs system;
          toolchain = mkToolchain pkgs;
          preCommitCheck = mkPreCommitCheck system;
        in
        pkgs.mkShell {
          packages = [
            toolchain
            pkgs.pkg-config
            pkgs.git
          ]
          ++ preCommitCheck.enabledPackages;

          env.RUST_SRC_PATH = "${toolchain}/lib/rustlib/src/rust/library";

          shellHook = ''
            echo "using rust $(rustc --version)"
            ${preCommitCheck.shellHook}
          '';
        };
    in
    {
      packages = lib.genAttrs systems (system: {
        default = mkPackage (mkPkgs system);
      });

      devShells = lib.genAttrs systems (system: {
        default = mkDevShell system;
      });

      apps = lib.genAttrs systems (system: {
        default = {
          type = "app";
          program = lib.getExe self.packages.${system}.default;
        };
      });

      formatter = lib.genAttrs systems (system: (mkPkgs system).nixfmt);

      checks = lib.genAttrs systems (system: {
        default = self.packages.${system}.default;
      });
    };
}
