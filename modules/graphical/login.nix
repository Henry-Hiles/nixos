{
  config,
  lib,
  ...
}:
{
  options.quad.session = lib.mkOption {
    type = lib.types.str;
    description = "Command for the graphical session. greetd logs straight into it, and the session is expected to lock itself.";
  };

  config = {
    services.greetd = {
      enable = true;
      restart = true;

      settings.default_session = {
        command = config.quad.session;
        user = "quadradical";
      };
    };
    security.pam.services.greetd.rules.session.session-class = {
      order = config.security.pam.services.greetd.rules.session.login.order - 100;
      control = "required";
      modulePath = "${config.security.pam.package}/lib/security/pam_env.so";
      args = [
        "conffile=${builtins.toFile "session-class.conf" "XDG_SESSION_CLASS OVERRIDE=user\n"}"
        "readenv=0"
      ];
    };
  };
}
