# Who each secrets/<host>/ folder is encrypted to: that host, plus admin (who edits them).
# For now everything still goes to the old SSH key; swap in age1pq1... keys
# (`age-keygen -pq`), then run `agenix -r` to re-encrypt.
let
  ssh = import ./keys.nix;
in
{
  admin = ssh;
  hosts = {
    quadraticserver = ssh;
    quadraticpc = ssh;
    quadtop = ssh;
    quadphone = ssh;
  };
}
