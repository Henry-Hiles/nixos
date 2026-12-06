{ config, lib, ... }:
let
  nord = {
    # Polar Night
    nord0 = "2e3440";
    nord1 = "3b4252";
    nord2 = "434c5e";
    nord3 = "4c566a";
    # Snow Storm
    nord4 = "d8dee9";
    nord5 = "e5e9f0";
    nord6 = "eceff4";
    # Frost
    nord7 = "8fbcbb";
    nord8 = "88c0d0";
    nord9 = "81a1c1";
    nord10 = "5e81ac";
    # Aurora
    nord11 = "bf616a";
    nord12 = "d08770";
    nord13 = "ebcb8b";
    nord14 = "a3be8c";
    nord15 = "b48ead";
  };
in
{
  options.quad = {
    nord = lib.mkOption {
      description = "The Nord palette (hex, without #), for things with no upstream Nord theme.";
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      default = nord;
    };

    fillNord = lib.mkOption {
      description = "Replaces each @nordN@ in a string with that colour.";
      type = lib.types.functionTo lib.types.str;
      readOnly = true;
      default =
        let
          names = builtins.attrNames nord;
        in
        builtins.replaceStrings (map (name: "@${name}@") names) (map (name: nord.${name}) names);
    };

    # Mixes two hex colours, t of the way from a to b
    mixColors = lib.mkOption {
      type = lib.types.functionTo (lib.types.functionTo (lib.types.functionTo lib.types.str));
      readOnly = true;
      default =
        a: b: t:
        lib.concatMapStrings (
          i:
          let
            channel = color: lib.fromHexString (builtins.substring i 2 color);
            value = channel a + (channel b - channel a) * t;
          in
          lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString (builtins.floor (value + 0.5))))
        ) [ 0 2 4 ];
    };
  };

  config.console.colors = with config.quad.nord; [
    nord0
    nord11
    nord14
    nord13
    nord9
    nord15
    nord8
    nord5
    nord3
    nord11
    nord14
    nord13
    nord9
    nord15
    nord8
    nord7
  ];
}
