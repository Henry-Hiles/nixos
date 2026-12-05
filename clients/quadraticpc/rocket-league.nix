{ pkgs, ... }:
let
  # Proton loads EasyAntiCheat's Linux library from here, Rocket League has EAC on
  eac-runtime = pkgs.stdenvNoCC.mkDerivation {
    pname = "eac-runtime";
    version = "20240114";
    src = pkgs.fetchzip {
      url = "https://github.com/lutris/buildbot/releases/download/2022.06.23/eac_runtime-20240114.tar.xz";
      hash = "sha256-e8QzC7pxx890j4jIdtqai+ugq4JmvCgJ171phXyZcxo=";
    };
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    autoPatchelfIgnoreMissingDeps = [ "*" ];
    installPhase = "cp -r . $out";
  };

  rocket-league = pkgs.writeShellApplication {
    name = "rocket-league";
    runtimeInputs = with pkgs; [
      legendary-gl
      umu-launcher
    ];
    text = ''
      export WINEPREFIX="$HOME/.prefixes/Rocket League"
      export GAMEID=umu-252950
      export STORE=egs
      export PROTONPATH=${pkgs.proton-ge-bin.steamcompattool}
      export PROTON_EAC_RUNTIME=${eac-runtime}

      # An update check failing (e.g. no network yet) shouldn't stop the launch, legendary will report the real problem
      legendary update Sugar -y || true

      # gamescope comes from the system wrapper, which carries programs.gamescope.args
      exec legendary launch Sugar --no-wine --wrapper "gamescope -- umu-run" "$@"
    '';
  };
in
{
  environment.systemPackages = [
    rocket-league
    (pkgs.makeDesktopItem {
      name = "rocket-league";
      desktopName = "Rocket League";
      exec = "rocket-league";
      icon = pkgs.fetchurl {
        url = "https://user-images.githubusercontent.com/36706276/203341314-eaaa0659-9b79-4f40-8b4a-9bc1f2b17e45.png";
        name = "rocket-league.png";
        hash = "sha256-a3rynUBLOQfF5gq1mjmJRC4NWXwcuduOl7Rqvkf2Kik=";
      };
      categories = [ "Game" ];
    })
  ];
}
