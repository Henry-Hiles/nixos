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
in
{
  # Launch through legendary directly rather than Heroic: Heroic, cold-started by a launch request, decided on --offline
  # before its first connectivity check finished, so the game got an empty Epic exchange code and sat on the title screen
  games.rocket-league = {
    desktopName = "Rocket League";
    icon = pkgs.fetchurl {
      url = "https://user-images.githubusercontent.com/36706276/203341314-eaaa0659-9b79-4f40-8b4a-9bc1f2b17e45.png";
      name = "rocket-league.png";
      hash = "sha256-a3rynUBLOQfF5gq1mjmJRC4NWXwcuduOl7Rqvkf2Kik=";
    };
    prefix = "$HOME/.prefixes/Rocket League";
    gameId = "umu-252950";
    env = {
      STORE = "egs";
      PROTON_EAC_RUNTIME = "${eac-runtime}";
    };
    runtimeInputs = [ pkgs.legendary-gl ];
    update = ''
      if legendary list-installed --check-updates 2>/dev/null | grep "Update available" >/dev/null; then
        announce
        legendary update Sugar -y 2>&1 | tee /dev/stderr | percent >&3
      fi
    '';
    launch = ''exec legendary launch Sugar --no-wine --wrapper "gamescope -- umu-run" "$@"'';
  };
}
