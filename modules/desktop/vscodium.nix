{
  config,
  lib,
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    (vscode-with-extensions.override {
      vscode = vscodium;
      vscodeExtensions =
        with vscode-extensions;
        [
          mkhl.direnv
          dart-code.flutter
          dart-code.dart-code
          jnoortheen.nix-ide
          unifiedjs.vscode-mdx
          timonwong.shellcheck
          usernamehw.errorlens
          ritwickdey.liveserver
          dbaeumer.vscode-eslint
          esbenp.prettier-vscode
          oderwat.indent-rainbow
          rust-lang.rust-analyzer
          # Hash mismatch
          # astro-build.astro-vscode
          tamasfe.even-better-toml
          pkief.material-icon-theme
          vscode-extensions.golang.go
          streetsidesoftware.code-spell-checker
          arcticicestudio.nord-visual-studio-code
        ]
        ++ vscode-utils.extensionsFromVscodeMarketplace [
          {
            name = "arb-editor";
            publisher = "google";
            version = "0.2.1";
            sha256 = "sha256-uHdQeW9ZXYg6+VnD6cb5CU10/xV5hCtxt5K+j0qb7as=";
          }
          {
            publisher = "theqtcompany";
            name = "qt-core";
            version = "1.16.0";
            hash = "sha256-6NBWsK7ljx7Ie3xvOrjBClyvwQP1UltCna1jQHJST5U=";
          }
          {
            publisher = "theqtcompany";
            name = "qt-qml";
            version = "1.16.0";
            hash = "sha256-QWjUSbBtHIdxYZyRBDn64HXhvSwhgzm7DjDaed6lNds=";
          }
        ];
    })
  ];

  users.users.quadradical.maid.file.xdg_config = {
    "VSCodium/User/settings.json".text = builtins.toJSON {
      "arb-editor.suppressedWarnings" = [ "missing_metadata_for_key" ];
      "dart.debugExternalPackageLibraries" = true;
      "dart.debugSdkLibraries" = true;
      "redhat.telemetry.enabled" = false;
      "editor.guides.bracketPairs" = "active";
      "window.dialogStyle" = "custom";
      "prettier.htmlWhitespaceSensitivity" = "strict";
      "editor.inlineSuggest.enabled" = true;
      "window.titleBarStyle" = "custom";
      "editor.fontLigatures" = true;
      "editor.formatOnSave" = true;
      "editor.defaultFormatter" = "esbenp.prettier-vscode";
      "prettier.tabWidth" = 4;
      "workbench.startupEditor" = "none";
      "diffEditor.renderSideBySide" = false;
      "explorer.confirmDelete" = false;
      "workbench.sideBar.location" = "right";
      "git.enableSmartCommit" = true;
      "git.openRepositoryInParentFolders" = "never";
      "explorer.confirmDragAndDrop" = false;
      "js/ts.updateImportsOnFileMove.enabled" = "always";
      "editor.insertSpaces" = false;
      "prettier.semi" = false;
      "js/ts.format.semicolons" = "remove";
      "window.menuBarVisibility" = "compact";
      "git.confirmSync" = false;
      "editor.detectIndentation" = false;
      "errorLens.enabledDiagnosticLevels" = [ "error" ];
      "git.mergeEditor" = true;
      "terminal.integrated.shellIntegration.enabled" = false;
      "workbench.iconTheme" = "material-icon-theme";
      "editor.wordWrap" = "on";
      "[astro]" = {
        "editor.defaultFormatter" = "astro-build.astro-vscode";
      };
      "editor.minimap.enabled" = false;
      "diffEditor.ignoreTrimWhitespace" = false;
      "editor.unicodeHighlight.nonBasicASCII" = false;
      "dart.checkForSdkUpdates" = false;
      "editor.codeActionsOnSave" = {
        "source.fixAll" = "explicit";
      };
      "editor.bracketPairColorization.enabled" = true;
      "explorer.fileNesting.enabled" = true;
      "explorer.fileNesting.expand" = false;
      "window.zoomLevel" = 1;
      "[nix]" = {
        "editor.formatOnSave" = true;
        "editor.defaultFormatter" = "jnoortheen.nix-ide";
      };
      "nix.enableLanguageServer" = true;
      "nix.serverPath" = lib.meta.getExe pkgs.nil;
      "nix.serverSettings" = {
        "nil" = {
          "formatting" = {
            "command" = [ (lib.getExe pkgs.nixfmt) ];
          };
        };
      };
      "indentRainbow.ignoreErrorLanguages" = [ "*" ];
      "dart.runPubGetOnPubspecChanges" = "never";
      "workbench.colorTheme" = "Nord";
      # Nord's comments are barely readable, especially over diff backgrounds
      "editor.tokenColorCustomizations"."[Nord]".comments = "#${
        config.quad.mixColors config.quad.nord.nord3 config.quad.nord.nord4 0.45
      }";
      "qt-qml.qmlls.customExePath" = "${pkgs.qt6.qtdeclarative}/bin/qmlls";
      "qt-qml.doNotAskForQmllsDownload" = true;
    };

    "VSCodium/User/keybindings.json".text = builtins.toJSON [
      {
        key = "ctrl+s";
        command = "workbench.action.files.saveAll";
      }
      {
        key = "ctrl+s";
        command = "-workbench.action.files.save";
      }
    ];
  };
}
