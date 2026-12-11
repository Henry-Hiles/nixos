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
              renderProfileColors = false;
              renderRoomColors = false;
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
