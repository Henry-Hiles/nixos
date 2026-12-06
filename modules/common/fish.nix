{ pkgs, ... }:
{
  programs.fish = {
    enable = true;
    # programs.direnv hooks itself into fish
    interactiveShellInit = ''
      set -g fish_greeting
      neofetch
    '';
  };

  environment.shells = [ pkgs.fish ];
  users.defaultUserShell = pkgs.fish;
}
