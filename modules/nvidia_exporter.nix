{config, ...}: {
  services.prometheus.exporters.nvidia-gpu = {
    enable = true;
    port = 9835;
  };
  services.prometheus.scrapeConfigs = [
    {
      job_name = "nvidia-gpu";
      static_configs = [
        {
          targets = ["127.0.0.1:${toString config.services.prometheus.exporters.nvidia-gpu.port}"];
        }
      ];
    }
  ];
}
