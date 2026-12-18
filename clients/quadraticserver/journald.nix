{
  services.journald.settings.Journal = {
    SystemMaxUse = "500M";
    MaxRetentionSec = "7day";
    MaxFileSec = "1day";
  };
}
