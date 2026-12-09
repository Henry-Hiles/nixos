{ pkgs, inputs, ... }:
{
  services.caddy.virtualHosts = {
    "app.federated.nexus".extraConfig = ''
      root ${
        pkgs.cinny.override {
          conf = {
            defaultHomeserver = 0;
            homeserverList = [ "federated.nexus" ];
            allowCustomHomeservers = false;

            disableAccountSwitcher = true;

            featuredCommunities = {
              spaces = { };
              rooms = { };
              servers = [
                "matrixrooms.info"
                "mozilla.org"
                "matrix.org"
              ];
            };

            settingsDefaults = {
              themeRemoteDarkFullUrl = "https://raw.githubusercontent.com/SableClient/themes/main/themes/cinny-dark.sable.css";
              themeCatalogOnboardingDone = true;
              themeRemoteCatalogEnabled = true;

              renderPersonaColors = false;
              renderGlobalNameColors = false;
              renderUserCards = "none";
              renderRoomColors = false;
              renderRoomFonts = false;

              hour24Clock = true;
            };
          };
          cinny-unwrapped = inputs.sable-next.packages.${pkgs.stdenv.hostPlatform.system}.default;
        }
      }
      try_files {path} {path}/ /index.html
      file_server
    '';
  };
}
