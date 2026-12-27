{
  modulesPath,
  lib,
  pkgs,
  config,
  inputs,
  system,
  ...
}: let
  einExporters = inputs.self.nixosConfigurations.ein.config.services.prometheus.exporters;
in {
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    (modulesPath + "/profiles/qemu-guest.nix")
    ./disk-config.nix
    ./hardware-configuration.nix

    ../../modules/tailscale.nix

    ../../modules/immich.nix
    ../../modules/vaultwarden.nix
    ../../modules/fail2ban.nix
    ../../modules/grafana.nix
    ../../modules/panoptes.nix
  ];
  nix = {
    package = lib.mkDefault pkgs.nix;
    settings = {
      experimental-features = ["nix-command" "flakes"];
      warn-dirty = false;
    };
  };

  services.prometheus.scrapeConfigs = [
    {
      job_name = "ein-node";
      static_configs = [
        {
          targets = ["ein:${toString einExporters.node.port}"];
        }
      ];
    }
    {
      job_name = "ein-gpu";
      static_configs = [
        {
          targets = ["ein:${toString einExporters.nvidia-gpu.port}"];
        }
      ];
    }
  ];

  virtualisation.podman = {
    enable = true;
    # Create the default bridge network for podman
    defaultNetwork.settings.dns_enabled = true;
  };

  programs.bash.shellAliases = {
    docker = "podman";
  };

  boot.loader.grub = {
    # no need to set devices, disko will add all devices that have a EF02 partition to the list already
    # devices = [ ];
    efiSupport = true;
    efiInstallAsRemovable = true;
  };
  services.openssh.enable = true;
  sops.defaultSopsFile = ./secrets.yaml;

  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
  };
  networking.nftables = {
    enable = true;

    # tables."game-server-nat" = {
    #   family = "ip";
    #
    #   content = ''
    #     chain postrouting {
    #       type nat hook postrouting priority srcnat; policy accept;
    #
    #       oifname "tailscale0" ip daddr 100.86.131.46 udp dport 7135 masquerade
    #     }
    #   '';
    # };
  };
  # networking.nat = {
  #   enable = true;
  #
  #   externalInterface = "enp1s0";
  #   # internalInterfaces = [ "tailscale0" ];
  #   forwardPorts = [
  #     {
  #       sourcePort = 7135;
  #       destination = "100.86.131.46:7135";
  #       proto = "udp";
  #     }
  #   ];
  # };

  environment.systemPackages = map lib.lowPrio [
    pkgs.curl
    pkgs.gitMinimal
    pkgs.nss.tools # needed for caddy self signed certs?
  ];

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKKUWJ2oqT2pcU1LR8iOG03FXh8rBsUg8yNfEi13yofq alan@gamer-think"
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQDV4FQ1An54LmVlMoNbAEKaOouVd2Jgd31lp0fiod5R56noBA8v8kQoFZALtmqMB1iLvEtReeclmSxfuwJMpqf3xZQQ/5dsGaFHsPFSA0AdlJmEnSDdzWXHDzFvGRWLhULggQAjN+Gw1SMe4nzrcxfxk5gbxtRXz4oI0lTDCcL743qWh1LxUV1gJgcpPD/mLwx51GAp4KeDIuLcTlW9D7RzVc1SGeI13VOKjHkY7AiiBsY+3oEJpmvnAop0vMdLdoIddIWYD1uVW9U9VN/rIexQyrC0phJqZCQjdYaFLgTfSor5THdEK0TMlNOd6NZ/zm66fMpTKav94XDPonNb+LGwISgjh2Stpworqq9TpslotVmKAKg33GnlTOhGMy63Fx/+xu7FCl8nzEMG6QtAsTk6KnoQzK0gYckyreRDD/+A6tH8CQ5C5h/gt3w0VX0dBVOprO15w6QTrK4xoPqyLLXoJBtvGEnpRmINGkZXaaAlwRTN6PsLqzOxefBW9shDFm0= alan@zwei-pc"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKFjnvlqRH066Bw9uTYqg6DL7GF6EOi8fwJAdvLCo+A8"
  ];

  services.alanp-web = {
    enable = true;
    listenHost = "127.0.1.1";
    port = 8080;
  };

  # services.heardle = {
  #   enable = false;
  #   listenHost = "127.0.1.2";
  #   databaseUrl = "postgres://heardle/heardle?host=/run/postgresql/";
  #   port = 8081;
  # };
  #
  # services.postgresql.enable = false;
  # services.postgresql.ensureDatabases = ["postgres" "heardle"];
  # services.postgresql.ensureUsers = [
  #   {
  #     name = "heardle";
  #     ensureDBOwnership = true;
  #   }
  # ];
  # services.postgresql.identMap = lib.mkForce ''
  #   heardle-users heardle heardle
  #   heardle-users root heardle
  # '';
  #
  # services.postgresql.authentication = ''
  #   local heardle all peer map=heardle-users
  # '';

  services.postgresql.identMap = ''
    postgres  postgres  postgres   # baseline (keep so the postgres OS user still works)
    postgres  root      postgres   # allow OS root to be the postgres superuser
  '';

  services.caddy = {
    enable = true;
    # cloudflare covers us ssl-wise, we just need self signed certs
    # globalConfig = ''
    #   local_certs
    #   skip_install_trust
    # '';
    # https://alanp.me/projects/positivity-practice
    virtualHosts."alanp.me".extraConfig = ''

      handle_path /projects/positivity-practice/* {
        basic_auth {
          db $2a$14$FrLG8.q4juuxF5ChdDAzQuQ.YUtwEaPnB8GC.XvSV8gQFyXefxdby
        }
        root ${inputs.rena-stage.packages.${system}.default.override {
        baseUrl = "/projects/positivity-practice/";
      }}
        file_server
      }

      reverse_proxy http://${config.services.alanp-web.listenHost}:${toString config.services.alanp-web.port}
    '';
    virtualHosts."heardle.alanp.me".extraConfig = ''
      reverse_proxy http://${config.services.heardle.listenHost}:${toString config.services.heardle.port}
    '';
    virtualHosts."buzz.alanp.me".extraConfig = ''
      reverse_proxy http://127.0.0.1:1111
    '';
  };

  networking = {
    hostName = "zephyr";
    firewall.allowedTCPPorts = [80 443 22];
  };

  system.stateVersion = "24.05";
}
