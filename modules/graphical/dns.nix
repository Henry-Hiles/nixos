{
  services.dnsproxy = {
    enable = true;
    flags = [
      "--cache"
      "--cache-size=64000000"
      "--cache-optimistic"
    ];
    settings = {
      upstream = [ "https://dns.quad9.net/dns-query" ];
      listen-addrs = [ "127.0.0.1" ];
      bootstrap = [ "1.1.1.1" ];
    };
  };
}
