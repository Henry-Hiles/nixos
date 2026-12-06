{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # Templates are rendered with mustache at build time, so it must be the builder's (the phone is cross compiled)
  base16 = inputs.base16.lib {
    pkgs = pkgs.buildPackages;
    inherit lib;
  };
in
{
  options.quad = {
    scheme = lib.mkOption {
      description = "base16 scheme that everything themed is generated from.";
      type = lib.types.path;
      default = "${inputs.tinted-schemes}/base16/nord.yaml";
    };

    colors = lib.mkOption {
      description = ''
        The scheme as base16.nix scheme attrs: base00 … base0F (hex without #), baseXX-dec-r etc.,
        and callable with { template = ./x.mustache; } to render a template.
      '';
      type = lib.types.raw;
      readOnly = true;
      default = base16.mkSchemeAttrs config.quad.scheme;
    };

    ansi = lib.mkOption {
      description = "The 16 terminal colours (hex without #), base16's standard mapping.";
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = with config.quad.colors; [
        base00
        base08
        base0B
        base0A
        base0D
        base0E
        base0C
        base05
        base03
        base08
        base0B
        base0A
        base0D
        base0E
        base0C
        base07
      ];
    };
  };

  config.console.colors = config.quad.ansi;
}
