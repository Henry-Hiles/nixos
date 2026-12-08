{ pkgs, ... }:
{
  # Recipients come from the secret's folder: secrets/<host>/x.age goes to
  # admin + <host>, as listed in secrets/recipients.nix.
  wrappers.agenix.basePackage = pkgs.writeShellApplication {
    name = "agenix";
    runtimeInputs = with pkgs; [
      age
      jq
      diffutils
      git
    ];
    text = ''
      usage() {
        echo "usage: agenix [-e] secrets/<host>/<name>.age edit or create a secret (or set it from stdin, if piped)"
        echo "       agenix -r [secrets dir]               re-encrypt every secret to its current recipients"
        echo "identity: \$AGE_IDENTITY, else ~/.config/age/admin.txt, else ~/.ssh/id_ed25519"
        exit 1
      }

      identity=''${AGE_IDENTITY:-$HOME/.config/age/admin.txt}
      [[ -f $identity ]] || identity=$HOME/.ssh/id_ed25519

      work=$(mktemp -d -p "''${XDG_RUNTIME_DIR:-/tmp}")
      trap 'rm -rf "$work"' EXIT

      recipients() {
        local dir host
        dir=$(cd "$(dirname "$1")" && pwd)
        host=$(basename "$dir")
        nix-instantiate --eval --strict --json \
          -E "let r = import $dir/../recipients.nix; in r.admin ++ r.hosts.\"$host\"" | jq -r '.[]'
      }

      encrypt() { # plaintext target
        recipients "$2" > "$work/recipients"
        age -e -a -R "$work/recipients" -o "$2.new" "$1"
        mv "$2.new" "$2"
      }

      edit() {
        local plain=$work/plain
        recipients "$1" > /dev/null # fail before editing if the folder has no host entry
        if [[ -f $1 ]]; then
          age -d -i "$identity" -o "$plain" "$1"
          cp "$plain" "$work/before"
        fi
        if [[ -t 0 ]]; then
          local editor
          read -ra editor <<< "''${EDITOR:-vi}" # allow e.g. "codium --wait"
          "''${editor[@]}" "$plain"
        else
          # Piped in, e.g. a generated key: never written anywhere unencrypted but $work
          cat > "$plain"
        fi
        [[ -f $plain ]] || { echo "nothing written, $1 unchanged"; return; }
        if [[ -f $work/before ]] && cmp -s "$plain" "$work/before"; then
          echo "unchanged, not re-encrypting"
          return
        fi
        encrypt "$plain" "$1"
      }

      rekey() {
        local dir=''${1:-$(git rev-parse --show-toplevel)/secrets} f
        while IFS= read -r -d "" f; do
          echo "re-encrypting $f"
          age -d -i "$identity" -o "$work/plain" "$f"
          encrypt "$work/plain" "$f"
          rm "$work/plain"
        done < <(find "$dir" -mindepth 2 -name '*.age' -print0)
      }

      case ''${1:-} in
        -e) [[ $# -eq 2 ]] || usage; edit "$2" ;;
        -r) rekey "''${2:-}" ;;
        *.age) [[ $# -eq 1 ]] || usage; edit "$1" ;;
        *) usage ;;
      esac
    '';
  };
}
