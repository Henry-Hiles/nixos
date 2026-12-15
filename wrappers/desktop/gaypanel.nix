{
  inputs,
  pkgs,
  lib,
  ...
}:
let
  bar = pkgs.writeText "top.blp" ''
    using Gtk 4.0;

    $ShellPanel panel {
      anchor-direction: top;
      monitor: "all";

      CenterBox {
        margin-start: 4;
        margin-end: 4;
        margin-top: 4;
        margin-bottom: 4;

        [start]
        $WorkspacesWidget {
          show-labels: false;
        }

        [center]
        $ClockWidget {
          styles [
            "pill",
            "flat",
          ]

          format: "%b %d  %H:%M";
        }

        [end]
        Box {
          spacing: 4;

          $MprisWidget {
            styles [
              "pill",
              "flat",
            ]
          }
          Button {
            styles [
              "widget",
              "pill",
              "flat",
            ]

            icon-name: "notification-symbolic";
            action-name: "app.command.run";
            action-target: "'${lib.getExe' pkgs.swaynotificationcenter "swaync-client"} --toggle-panel --skip-wait'";
          }

          $SystemControlsWidget {
            styles [
              "pill",
              "flat",
            ]
          }
        }
      }
    }
  '';

  style = pkgs.writeText "style.css" ''
    .widget:not(menubutton), .widget button {
      min-height: 24px;
      padding: 2px 12px;
    }

    panel {
      background: alpha(var(--window-bg-color), 0.5);
    }

    .workspaces button {
      min-width: 8px;
      min-height: 8px;
      padding: 0;
      border-radius: 99px;
      background: alpha(var(--window-fg-color), 0.4);
      transition: min-width 0.2s ease, background 0.2s ease;
    }

    .workspaces button.selected {
      min-width: 32px;
      background: var(--window-fg-color);
    }

    .workspaces button label {
      font-size: 0;
    }
  '';
in
{
  wrappers.gaypanel = {
    basePackage =
      inputs.gaypanel.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
        (old: {
          # Upstream's package lacks the deps of its PipeWire sound backend (libspa-sys)
          buildInputs = old.buildInputs ++ [ pkgs.pipewire ];
          nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.rustPlatform.bindgenHook ];
          # Set volume/mute through the device's Route like wpctl/pipewire-pulse, not the
          # node's Props, which bypasses the hardware mixer and drifts from other controls.
          # The audio backend lives in the sysmon git dependency, so patch its vendored copy
          postPatch = (old.postPatch or "") + ''
            patch -d "$cargoDepsCopy/sysmon-0.1.0" -p1 < ${./gaypanel-route-volume.patch}
          '';
        });

    prependFlags = [
      "--config"
      # Copied rather than linked, since gaypanel ignores symlinks in bars/
      "${pkgs.runCommand "gaypanel-config" { } ''
        mkdir -p $out/bars
        cp ${bar} $out/bars/top.blp
        cp ${style} $out/style.css
      ''}"
    ];
  };
}
