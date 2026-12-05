{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    wrapper-manager.url = "git+https://codeberg.org/viperML/wrapper-manager";
    flake-parts.url = "github:hercules-ci/flake-parts";
    nix-maid.url = "git+https://codeberg.org/viperML/nix-maid";
    gadgetfs = {
      url = "github:sorki/nixos-gadgetfs-proto";
      flake = false;
    };
    app-grid = {
      url = "git+https://git.federated.nexus/Henry-Hiles/app-grid";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    quadshell = {
      url = "git+https://git.federated.nexus/Henry-Hiles/quadshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    niri-mobile = {
      url = "github:Henry-Hiles/niri/quad/mobile";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Drop after next stevia release is in nixpkgs
    stevia = {
      url = "git+https://gitlab.gnome.org/World/Phosh/stevia";
      flake = false;
    };
    libfprint-goodixqsee = {
      url = "git+https://gitlab.freedesktop.org/Henry-Hiles/libfprint?ref=goodixqsee";
      flake = false;
    };
    qseecom-supplicant = {
      url = "git+https://git.federated.nexus/Henry-Hiles/qseecom-supplicant";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixphone = {
      url = "git+https://codeberg.org/nixphone/nixphone?ref=quad/nexus";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    continuwuity = {
      url = "git+https://forgejo.ellis.link/Henry-Hiles/continuwuity?ref=quad/feat/better-relations";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    steam-arm64-nix = {
      url = "github:Daaboulex/steam-arm64-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    run0-sudo-shim = {
      url = "github:lordgrimmauld/run0-sudo-shim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sable = {
      url = "github:sableclient/sable";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sable-next = {
      url = "git+https://git.sable.moe/SableClient/sable-next?ref=v26.12.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    matrixoidc = {
      url = "git+https://git.federated.nexus/Henry-Hiles/matrixoidc?ref=kanidm";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nexus = {
      url = "git+https://git.federated.nexus/Nexus/nexus";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    cozybot = {
      url = "git+https://git.federated.nexus/Henry-Hiles/cozybot";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nexusbot = {
      url = "git+https://git.federated.nexus/federated-nexus/nexusbot";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    degoog = {
      url = "github:degoog-org/degoog";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    fht-compositor = {
      url = "github:nferhat/fht-compositor";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        rust-overlay.follows = "";
      };
    };
    gaypanel = {
      url = "git+https://codeberg.org/pastthepixels/gaypanel";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    firefox-gnome-theme = {
      url = "github:rafaelmardojai/firefox-gnome-theme";
      flake = false;
    };
    # TODO: remove once https://github.com/NixOS/nixpkgs/pull/548367 is merged
    lk-jwt-service-module = {
      url = "file+https://raw.githubusercontent.com/j0hax/nixpkgs/lk-jwt-service-restructure/nixos/modules/services/matrix/lk-jwt-service.nix";
      flake = false;
    };
  };

  outputs =
    inputs:
    let
      lib = inputs.nixpkgs.lib;
      dirUtils = {
        opt = lib.optionals;
        dirFiles = type: dir: lib.filter (lib.hasSuffix type) (lib.filesystem.listFilesRecursive dir);
      };
      system =
        info:
        lib.nixosSystem {
          inherit (info) system;
          specialArgs = {
            inherit inputs dirUtils;
            inherit (info) type;
          };

          modules =
            let
              clientPath = ./clients/${info.hostname};
            in
            with dirUtils;
            [
              ./wrappers/default.nix
              { networking.hostName = info.hostname; }
            ]
            ++ dirFiles ".nix" ./modules/common
            ++ dirFiles ".nix" ./modules/${info.type}
            ++ opt (builtins.pathExists clientPath) (dirFiles ".nix" clientPath)
            ++ opt info.graphical (dirFiles ".nix" ./modules/graphical);
        };
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "aarch64-linux"
        "x86_64-linux"
      ];

      perSystem =
        { pkgs, ... }:
        {
          apps.image = {
            type = "app";
            program = pkgs.writeShellApplication {
              name = "image";
              runtimeInputs = with pkgs; [ nix-output-monitor ];
              text = "nom build .#nixosConfigurations.\"$1\".config.system.build.image";
            };
          };
        };

      flake.nixosConfigurations =
        builtins.mapAttrs
          (
            name: value:
            system (
              {
                system = "x86_64-linux";
                graphical = true;
                hostname = name;
              }
              // value
            )
          )
          {

            quadraticpc.type = "desktop";
            quadtop.type = "desktop";
            quadphone = {
              type = "mobile";
              system = "aarch64-linux";
            };
            quadraticserver = {
              type = "server";
              graphical = false;
            };
          };
    };
}
