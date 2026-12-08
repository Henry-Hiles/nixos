{ config, lib, ... }:
let
  signingKey = config.age.secrets."nixSigningKey.age".path or null;
in
{
  nix.settings = {
    secret-key-files = lib.mkIf (signingKey != null) [ signingKey ];
    extra-trusted-public-keys = [
      "quadraticpc-1:MPQNcR8xqfdDolk/NpU7G0QyiMUZlz6DiY4gL4Dc42k="
      "quadtop-1:RTxJNcckcG492VIWbi9UmnZ7IbF1qVHEuANC2KxEaJE="
    ];
  };
}
