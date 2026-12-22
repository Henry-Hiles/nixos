{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.programs.mango;
  inherit (config.quad) nord;
  path = "/etc/mango/config.toml";
  format = pkgs.formats.toml { };

  color = hex: "0x${hex}ff";

  configFile = pkgs.runCommand "mango-config.toml" { } ''
    cp ${format.generate "config.toml" cfg.settings} $out
    ${lib.getExe cfg.package} -c $out -p
  '';

  session = pkgs.writeShellScript "mango-session" ''
    systemctl --user reset-failed
    ${lib.getExe cfg.package} -c ${path}

    systemctl --user stop mango-session.target 'session-*.service'
    systemctl --user unset-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP MANGO_INSTANCE_SIGNATURE
  '';

  # (Re)starts the programs that run alongside the compositor. Run at login, and on Super+Ctrl+R
  # so they pick up rebuilt versions and config. Each runs as a systemd user unit named
  # session-<name>, which is stopped (waiting for it to exit, since single-instance apps would
  # otherwise hand off to the old one) and started again. Logs: journalctl --user -u session-<name>
  session-programs = pkgs.writeShellApplication {
    name = "session-programs";
    runtimeInputs = [ pkgs.dbus ];
    text = ''
      # Give the units this session's environment (display, desktop name, etc.)
      dbus-update-activation-environment --systemd --all

      ${lib.concatLines (
        lib.mapAttrsToList (name: command: ''
          systemctl --user stop session-${name} 2>/dev/null || true
          systemd-run --user --unit=session-${name} --collect --quiet -- sh -c ${lib.escapeShellArg "exec ${command}"}
        '') config.quad.sessionPrograms
      )}
    '';
  };
in
{
  options = {
    programs.mango.settings = lib.mkOption {
      inherit (format) type;
      default = { };
      description = "Mango's config, written to ${path}. See https://mangowm.github.io/docs/configuration/toml";
    };

    quad.sessionPrograms = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Commands started at login and restarted on Super+Ctrl+R, as systemd user units named session-<name>.";
    };
  };

  config = {
    security.soteria.enable = true;

    xdg.portal = {
      config.mango = {
        "org.freedesktop.impl.portal.FileChooser" = [ "gnome" ]; # Nautilus
        "org.freedesktop.impl.portal.AppChooser" = [ "gnome" ];
      };

      wlr.settings.screencast = {
        chooser_type = "dmenu";
        chooser_cmd = "/run/current-system/sw/bin/walker --dmenu --placeholder 'Share a screen or window'";
      };
    };

    quad = {
      session = "${session}";
      sessionPrograms.wallpaper = "${lib.getExe pkgs.swaybg} -i ${../../../background.jpg} -m fill";
    };

    environment = {
      etc."mango/config.toml".source = configFile;
      # Called by name (rather than by store path), so Super+Ctrl+R after a rebuild runs the new version
      systemPackages = [ session-programs ];
    };

    # Stands in for the compositor in the systemd session, so graphical-session.target units start
    systemd.user.targets.mango-session = {
      description = "Mango session";
      bindsTo = [ "graphical-session.target" ];
      before = [ "graphical-session.target" ];
      wants = [ "graphical-session-pre.target" ];
      after = [ "graphical-session-pre.target" ];
    };

    programs.mango = {
      enable = true;

      package = pkgs.mango.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          # Scroll binds fire once per wheel notch rather than being throttled by time
          ./mango-scroll-notches.patch
        ];
      });

      settings = {
        global = {
          exec_once = [ "session-programs; systemctl --user start mango-session.target" ];

          sloppy_focus = 1;
          # Super+drag a tiled window onto another to insert it above/below/beside it (off by default)
          drag_tile_to_tile = 1;
          # Drop zones on all four sides of a window, not just the two along its longer axis
          dwindle_drop_simple_split = 0;
          gap_inner_horizontal = 10;
          gap_inner_vertical = 10;
          gap_outer_horizontal = 10;
          gap_outer_vertical = 10;

          border_px = 4;
          border_radius = 12;
          blur = 0;
          focus_color = color nord.nord8;
          border_color = color nord.nord3;
          root_color = color nord.nord0;
          # Where a dragged window will go, see-through
          drop_color = "0x${nord.nord8}55";

          trackpad_natural_scrolling = 1;
          trackpad_click_method = 2; # clickfinger

          cursor_theme = "GoogleDot-Blue";
          cursor_size = 24;
        };

        bind.default = {
          # Resize the focused window's split
          "SUPER+Down" = "resizewin,+0,+50";
          "SUPER+Up" = "resizewin,+0,-50";
          "SUPER+Left" = "resizewin,-50,+0";
          "SUPER+Right" = "resizewin,+50,+0";

          # Not repeated while held
          norepeat = {
            "ALT+Tab" = "focusstack,next";
            "SUPER+q" = "killclient";
            "SUPER+f" = "togglefullscreen";
            "SUPER+CTRL+q" = "quit";

            Print = "spawn_shell,${lib.getExe pkgs.grim} -g \"$(${lib.getExe pkgs.slurp})\" - | gradia";
            "SUPER+t" = "spawn,ptyxis --new-window";
            "SUPER+e" = "spawn,nautilus";
            "SUPER+c" = "spawn,codium";
            "SUPER+b" = "spawn,librewolf";

            conflict."SUPER+CTRL+r" = [
              "spawn,session-programs"
              "reload_config"
            ];
          }
          // lib.genAttrs' (lib.range 1 9) (
            i: lib.nameValuePair "SUPER+${toString i}" "view,${toString i},0"
          );
        };

        mousebind.default = {
          "SUPER+btn_left" = "moveresize,curmove";
          "SUPER+btn_right" = "moveresize,curresize";
        };

        # Scrolling down goes to the next tag
        axisbind.default = {
          "SUPER+DOWN" = "viewtoright,0";
          "SUPER+UP" = "viewtoleft,0";
        };

        gesturebind.default = {
          "none+left+3" = "viewtoright,0";
          "none+right+3" = "viewtoleft,0";
        };

        rule = {
          tag_rule = map (id: {
            inherit id;
            layout_name = "dwindle";
            # Mango hides empty tags from ext-workspace clients (the panel); show all 9
            no_hide = 1;
          }) (lib.range 1 9);

          window_rule = [
            {
              app_id = ".*";
              is_floating = 0;
            }
          ];

          monitor_rule = [
            {
              name = "^HDMI-A-1$";
              x = 0;
              y = 0;
            }
            {
              name = "^DP-3$";
              x = 1920;
              y = 0;
            }
          ];
        };
      };
    };
  };
}
