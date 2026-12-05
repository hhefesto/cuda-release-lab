# The lab's binary cache, pluggable. Every backend answers at the same
# address, http://cache:5000, and every path it serves is signed by the same
# key, lab-cache-1, so the client, the builders, the monitor's probe and the
# drills do not change when the backend does: infra/topology.nix's
# `cache.backend` picks one, and `checks.cache-<backend>` proves each one
# with the same three-VM test (nix/cache-test.nix).
#
#   s3        Garage (S3) holds the NARs; nginx serves the bucket's website.
#             The shape of cache.nixos.org (S3 behind a CDN): the store is
#             objects, the server holds no key, the signature is made once,
#             at upload. The lab's default.
#   files     a directory of signed files and a static server: the shape of
#             cache.hhefesto.dev (signed on olimpo, served by nginx on xty)
#   harmonia  the cache host's own Nix store over HTTP, signed as it serves:
#             the simplest, but the key lives on the serving host
#
# The interface each backend gives the lab:
#   module    the cache VM's NixOS config
#   put       `lab-cache-put OUT FROM`: OUT and its closure, from the binary
#             cache FROM, into this cache, signed
#   units     the units serving :5000 (the cache-down drill stops them)
#   ready     the units to wait for at boot
#   ram       the cache VM's memory, MiB
{
  pkgs,
  lib,
  keys,
}:
let
  # every backend first takes the paths into the cache VM's store (the
  # builders sign nothing: --no-check-sigs; the lab's gates decided already)
  put =
    to:
    pkgs.writeShellApplication {
      name = "lab-cache-put";
      runtimeInputs = [
        pkgs.nix
        pkgs.coreutils
      ];
      text = ''
        out=$1; from=$2
        nix --extra-experimental-features nix-command copy --no-check-sigs --from "$from" "$out"
        ${to}
        echo "lab-cache-put: $out in the cache"
      '';
    };
  signed = "secret-key=${keys}/cache.secret&compression=zstd";
  # opening a binary cache writes its nix-cache-info: the cache answers
  # before its first path (the monitor probes nix-cache-info from boot)
  open = store: "nix --extra-experimental-features nix-command store info --store '${store}'";
  s3Store = "s3://lab?endpoint=127.0.0.1:3900&scheme=http&region=garage";
  s3Env = "AWS_ACCESS_KEY_ID=${s3.key} AWS_SECRET_ACCESS_KEY=${s3.secret}";

  # Garage's S3 credentials: the lab's own, inside a VM with no route out
  s3 = {
    key = "GK" + lib.strings.replicate 6 "1ab0"; # GK and 24 hex digits
    secret = lib.strings.replicate 16 "1ab0"; # 64 hex digits
    rpc = lib.strings.replicate 16 "0ba1";
  };
in
{
  s3 = {
    ram = 1536;
    units = [ "garage.service" ];
    ready = [
      "lab-garage-init.service"
      "nginx.service"
    ];
    put = put ''
      ${s3Env} nix --extra-experimental-features nix-command copy --to "${s3Store}&${signed}" "$out"
    '';
    module = {
      virtualisation.diskSize = 4096; # Garage wants 1 GiB free
      services.garage = {
        enable = true;
        package = pkgs.garage_2;
        settings = {
          replication_factor = 1;
          rpc_bind_addr = "127.0.0.1:3901";
          rpc_public_addr = "127.0.0.1:3901";
          rpc_secret = s3.rpc;
          s3_api = {
            s3_region = "garage";
            api_bind_addr = "127.0.0.1:3900";
          };
          s3_web = {
            bind_addr = "127.0.0.1:3902";
            root_domain = ".web.garage";
          };
        };
      };
      # one node, one bucket, one key; the bucket served as a website
      systemd.services.lab-garage-init = {
        after = [ "garage.service" ];
        requires = [ "garage.service" ];
        wantedBy = [ "multi-user.target" ];
        path = [
          pkgs.garage_2
          pkgs.gawk
          pkgs.coreutils
          pkgs.nix
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          until garage status >/dev/null 2>&1; do sleep 1; done
          if ! garage bucket info lab >/dev/null 2>&1; then
            id=$(garage status | tail -n1 | awk '{print $1}')
            garage layout assign -c 1G -z lab "$id"
            garage layout apply --version 1
            garage key import ${s3.key} ${s3.secret} --yes
            garage bucket create lab
            garage bucket allow --read --write --owner lab --key ${s3.key}
            garage bucket website --allow lab
          fi
          ${s3Env} ${open s3Store}
        '';
      };
      services.nginx.enable = true;
      services.nginx.virtualHosts.lab-cache = {
        listen = [
          {
            addr = "0.0.0.0";
            port = 5000;
          }
        ];
        locations."/".extraConfig = ''
          proxy_pass http://127.0.0.1:3902;
          proxy_set_header Host lab.web.garage;
        '';
      };
    };
  };

  files = {
    ram = 1024;
    units = [ "lab-cache-files.service" ];
    ready = [ "lab-cache-files.service" ];
    put = put ''
      nix --extra-experimental-features nix-command copy \
        --to "file:///var/lib/lab-cache?${signed}" "$out"
    '';
    module = {
      systemd.services.lab-cache-files = {
        wantedBy = [ "multi-user.target" ];
        path = [ pkgs.nix ];
        preStart = "mkdir -p /var/lib/lab-cache; ${open "file:///var/lib/lab-cache"}";
        serviceConfig.ExecStart = "${lib.getExe pkgs.darkhttpd} /var/lib/lab-cache --port 5000 --no-listing";
      };
    };
  };

  harmonia = {
    ram = 1024;
    units = [
      "harmonia.socket"
      "harmonia.service"
    ];
    ready = [ "harmonia.socket" ];
    put = put "";
    module = {
      services.harmonia.cache = {
        enable = true;
        signKeyPaths = [ "${keys}/cache.secret" ];
      };
    };
  };
}
