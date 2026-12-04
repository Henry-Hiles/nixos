{
  # Snapshot saves to XDG_PICTURES_DIR/XDG_VIDEOS_DIR and refuses to take a
  # picture without them. Same as on the desktops, unused ones point at home.
  users.users.quadradical.maid.file.xdg_config."user-dirs.dirs".text = ''
    XDG_DESKTOP_DIR="$HOME/"
    XDG_DOWNLOAD_DIR="$HOME/Downloads"
    XDG_DOCUMENTS_DIR="$HOME/Documents"
    XDG_MUSIC_DIR="$HOME/Music"
    XDG_PICTURES_DIR="$HOME/Pictures"
    XDG_VIDEOS_DIR="$HOME/Videos"
    XDG_PROJECTS_DIR="$HOME/Projects"
  '';
}
