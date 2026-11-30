{ inputs, ... }:
{
  imports = [ inputs.nixphone.nixosModules.sdm845-oneplus-fajita ];

  boot.kernelPatches = [
    {
      # Display off with IPA initialised hangs the next APPS power collapse
      # once MM1 has no sleep vote
      name = "sdm845-mm1-keepalive-sleep";
      patch = ./0001-interconnect-qcom-sdm845-Keep-MM1-voted-in-the-sleep.patch;
    }
  ];
}
