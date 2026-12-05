# Running the lab: what directo's production taught (~/src/enc's
# xty-observability.nix and xty-dashboards.nix, directo's ops/backup), on the
# lab's own VMs. Nothing here leaves olimpo.
#
#   every VM   node_exporter, with a textfile directory for what the lab's
#              tools report (the channel on cache, the backups on backup)
#   monitor    Prometheus (every VM's exporter, blackbox probes of redist,
#              forge, the cache and the channel, the alert rules below),
#              Alertmanager (one null receiver: the alerts are read from its
#              API, as on xty), Grafana (one provisioned dashboard); and the
#              backups' mirror, a restic repository reached over sftp
#   backup     restic: `crl backup` nightly (the pull, the snapshot, the
#              restore drill, the copy to the mirror, the metrics)
#
# The alerts' names are read back by nix/facts.nix, and spec/Ops.bend's
# Runbook rule checks each has its section in docs/RUNBOOK.md.
{
  pkgs,
  lib,
  topology,
  crl,
  keys,
}:
let
  t = topology;
  vmNames = lib.attrNames t.vms;
  textDir = "/var/lib/node-text";
  hours = t.slo.backupMaxAgeHours;

  # every file under a directory, by its sha256, sorted: what the restore
  # drill compares (spec/Ops.bend, drill)
  fingerprint = pkgs.writeShellApplication {
    name = "lab-fingerprint";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.findutils
    ];
    text = ''
      cd "$1" && find . -type f -print0 | sort -z | xargs -0 -r sha256sum
    '';
  };

  # the probes: what the users of the lab see (blackbox, from monitor)
  probes = {
    redist = {
      module = "http_2xx";
      target = "http://redist/index.txt";
    };
    channel = {
      module = "http_2xx";
      target = "http://cache/channel/current";
    };
    cache = {
      module = "http_2xx";
      target = "http://cache:5000/nix-cache-info";
    };
    forge = {
      module = "tcp_connect";
      target = "forge:9418";
    };
  };

  alert =
    name: expr: for: severity: summary:
    {
      alert = name;
      inherit expr;
      labels.severity = severity;
      annotations = {
        inherit summary;
        runbook = "docs/RUNBOOK.md#${lib.toLower name}";
      };
    }
    // lib.optionalAttrs (for != null) { inherit for; };

  probeDown =
    p: name: what:
    alert name ''probe_success{probe="${p}"} == 0'' t.slo.probeFor "critical"
      "${what} (${probes.${p}.target}) fails its probe";

  rules = {
    groups = [
      {
        name = "lab-slo";
        interval = "5s";
        rules = [
          {
            record = "lab:probe_success:ratio_rate5m";
            expr = "avg_over_time(probe_success[5m])";
          }
          # the channel is what every client reads: 99.5% over 30 days
          # (docs/SLO.md); 14.4x burns 2% of the budget in an hour
          (alert "LabChannelFastBurn"
            ''(1 - avg_over_time(probe_success{probe="channel"}[5m])) > (14.4 * 0.005) and (1 - avg_over_time(probe_success{probe="channel"}[1h])) > (14.4 * 0.005)''
            null
            "critical"
            "the channel burns its error budget 14.4 times too fast"
          )
          (probeDown "cache" "LabCacheDown" "the binary cache")
          (probeDown "channel" "LabChannelDown" "the channel")
          (probeDown "redist" "LabRedistDown" "the redist mirror")
          (probeDown "forge" "LabForgeDown" "the forge")
          (alert "LabVmDown" ''up{job="node"} == 0'' "1m" "critical" "a VM's node_exporter does not answer")
          (alert "LabDiskFull"
            ''node_filesystem_avail_bytes{fstype=~"ext4|xfs"} / node_filesystem_size_bytes{fstype=~"ext4|xfs"} < 0.10''
            "5m"
            "warning"
            "a VM's disk is over 90% full"
          )
          (alert "LabBackupStale"
            ''time() - lab_backup_last_success_timestamp_seconds{copy="primary"} > ${toString hours} * 3600''
            null
            "critical"
            "the primary backup is older than ${toString hours} h"
          )
          (alert "LabMirrorStale"
            ''time() - lab_backup_last_success_timestamp_seconds{copy="mirror"} > ${toString hours} * 3600''
            null
            "warning"
            "the mirror is older than ${toString hours} h"
          )
          (alert "LabBackupMissing" ''absent(lab_backup_last_success_timestamp_seconds{copy="primary"})''
            "${toString hours}h"
            "critical"
            "no backup has reported in ${toString hours} h"
          )
          (alert "LabBackupDrillFailed" "lab_backup_drill_ok == 0" null "critical"
            "the last restore drill did not give back every file of live"
          )
          # always firing: the path Prometheus -> Alertmanager works
          (alert "Watchdog" "vector(1)" null "none" "always firing: alerting works")
        ];
      }
    ];
  };

  # the alerts' names, for nix/facts.nix
  alertNames = lib.concatMap (
    g: lib.concatMap (r: lib.optional (r ? alert) r.alert) g.rules
  ) rules.groups;

  # the "lab" dashboard: provisioned, read from the store
  panel = id: title: type: pos: unit: targets: {
    inherit id title type;
    gridPos = pos;
    datasource = {
      type = "prometheus";
      uid = "prometheus";
    };
    fieldConfig.defaults.unit = unit;
    targets = lib.imap0 (i: q: {
      refId = lib.elemAt [ "A" "B" "C" "D" ] i;
      datasource = {
        type = "prometheus";
        uid = "prometheus";
      };
      expr = q.expr;
      legendFormat = q.legend or "";
    }) targets;
  };
  at = x: y: w: h: {
    inherit
      x
      y
      w
      h
      ;
  };
  dashboard = {
    uid = "lab";
    title = "cuda-release-lab";
    tags = [ "lab" ];
    timezone = "utc";
    refresh = "10s";
    time = {
      from = "now-1h";
      to = "now";
    };
    schemaVersion = 39;
    panels = [
      (panel 1 "VMs up" "stat" (at 0 0 4 4) "none" [ { expr = ''count(up{job="node"} == 1)''; } ])
      (panel 2 "Channel" "stat" (at 4 0 6 4) "none" [
        {
          expr = "lab_channel_info";
          legend = "CUDA {{release}}";
        }
      ])
      (panel 3 "Backup age" "stat" (at 10 0 8 4) "h" [
        {
          expr = "(time() - lab_backup_last_success_timestamp_seconds) / 3600";
          legend = "{{copy}}";
        }
      ])
      (panel 4 "Restore drill" "stat" (at 18 0 6 4) "bool_yes_no" [ { expr = "lab_backup_drill_ok"; } ])
      (panel 5 "Probes" "timeseries" (at 0 4 12 8) "percentunit" [
        {
          expr = "probe_success";
          legend = "{{probe}}";
        }
      ])
      (panel 6 "Memory used" "timeseries" (at 12 4 12 8) "percentunit" [
        {
          expr = "1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes";
          legend = "{{vm}}";
        }
      ])
      (panel 7 "Alerts firing" "table" (at 0 12 24 6) "none" [
        { expr = ''ALERTS{alertstate="firing"}''; }
      ])
    ];
  };

  # every VM
  exporter = {
    services.prometheus.exporters.node = {
      enable = true;
      enabledCollectors = [ "textfile" ];
      extraFlags = [ "--collector.textfile.directory=${textDir}" ];
    };
    systemd.tmpfiles.rules = [ "d ${textDir} 0755 root root -" ];
    environment.systemPackages = [ fingerprint ];
  };

  # a VM the backup pulls from: root over ssh with the lab's key
  pulled = {
    services.openssh.enable = true;
    users.users.root.openssh.authorizedKeys.keyFiles = [ "${keys}/ci.pub" ];
  };

  sources = lib.concatLists (lib.mapAttrsToList (n: v: map (d: "${n}:${d}") (v.state or [ ])) t.vms);
  mirrorHost = lib.head (lib.attrNames (lib.filterAttrs (n: v: (v.backup or "") == "mirror") t.vms));
  backupConf = ''
    repo /var/lib/restic
    password ${pkgs.writeText "restic-password" "the lab's own, not a secret"}
    stage /var/lib/lab-backup/stage
    drill /var/lib/lab-backup/drill
    sources ${toString sources}
    mirror sftp:root@${mirrorHost}:/var/lib/restic-mirror
    metrics ${textDir}/backup.prom
  '';

  monitor = {
    imports = [ pulled ];
    services.prometheus = {
      enable = true;
      globalConfig = {
        scrape_interval = "5s";
        evaluation_interval = "5s";
      };
      retentionTime = "15d";
      extraFlags = [ "--storage.tsdb.retention.size=256MB" ];
      rules = [ (builtins.toJSON rules) ];
      alertmanagers = [ { static_configs = [ { targets = [ "localhost:9093" ]; } ]; } ];
      scrapeConfigs = [
        {
          job_name = "node";
          static_configs = map (n: {
            targets = [ "${n}:9100" ];
            labels.vm = n;
          }) vmNames;
        }
        {
          job_name = "blackbox";
          metrics_path = "/probe";
          static_configs = lib.mapAttrsToList (n: p: {
            targets = [ p.target ];
            labels = {
              probe = n;
              module = p.module;
            };
          }) probes;
          relabel_configs = [
            {
              source_labels = [ "__address__" ];
              target_label = "__param_target";
            }
            {
              source_labels = [ "module" ];
              target_label = "__param_module";
            }
            {
              target_label = "__address__";
              replacement = "localhost:9115";
            }
          ];
        }
      ];
      exporters.blackbox = {
        enable = true;
        configFile = pkgs.writeText "blackbox.yml" (
          builtins.toJSON {
            modules = {
              http_2xx = {
                prober = "http";
                timeout = "3s";
                http.preferred_ip_protocol = "ip4";
              };
              tcp_connect = {
                prober = "tcp";
                timeout = "3s";
                tcp.preferred_ip_protocol = "ip4";
              };
            };
          }
        );
      };
      alertmanager = {
        enable = true;
        extraFlags = [ "--cluster.listen-address=" ];
        configuration = {
          route = {
            receiver = "null";
            group_by = [ "alertname" ];
            group_wait = "5s";
            group_interval = "10s";
            repeat_interval = "4h";
          };
          receivers = [ { name = "null"; } ];
        };
      };
    };
    services.grafana = {
      enable = true;
      settings = {
        server = {
          http_addr = "0.0.0.0";
          http_port = 3000;
        };
        # the lab's own: nothing it guards leaves olimpo
        security.secret_key = "lab-grafana-not-a-secret";
        "auth.anonymous" = {
          enabled = true;
          org_role = "Viewer";
        };
        analytics.reporting_enabled = false;
        "update_checker".enabled = false;
      };
      provision = {
        enable = true;
        datasources.settings.datasources = [
          {
            name = "Prometheus";
            uid = "prometheus";
            type = "prometheus";
            url = "http://localhost:9090";
            isDefault = true;
          }
        ];
        dashboards.settings.providers = [
          {
            name = "lab";
            options.path = pkgs.writeTextDir "lab.json" (builtins.toJSON dashboard);
          }
        ];
      };
    };
    systemd.tmpfiles.rules = [ "d /var/lib/restic-mirror 0700 root root -" ];
    environment.systemPackages = [
      pkgs.curl
      pkgs.jq
      (pkgs.writeShellApplication {
        name = "lab-alerts";
        runtimeInputs = [
          pkgs.curl
          pkgs.jq
        ];
        # the alerts Alertmanager holds now: name, state, since, summary
        text = ''
          curl -sf localhost:9093/api/v2/alerts \
            | jq -r 'sort_by(.labels.alertname)[] | "\(.labels.alertname)  \(.status.state)  since \(.startsAt[11:19])  \(.annotations.summary)"'
        '';
      })
      (pkgs.writeShellApplication {
        name = "lab-query";
        runtimeInputs = [
          pkgs.curl
          pkgs.jq
        ];
        # a PromQL query, one line per series: its labels and value
        text = ''
          curl -sf localhost:9090/api/v1/query --data-urlencode "query=$1" \
            | jq -r '.data.result[] | "\(.metric | del(.__name__, .job, .instance) | to_entries | map("\(.key)=\(.value)") | join(" "))  \(.value[1])"'
        '';
      })
    ];
  };

  backup = {
    environment.systemPackages = [
      crl
      pkgs.restic
      pkgs.openssh
    ];
    environment.etc."lab/backup.conf".text = backupConf;
    programs.ssh.extraConfig = ''
      StrictHostKeyChecking no
      UserKnownHostsFile /dev/null
      LogLevel ERROR
    '';
    system.activationScripts.lab-backup-key = ''
      mkdir -p /root/.ssh /var/lib/lab-backup
      install -m 600 ${keys}/ci /root/.ssh/id_ed25519
    '';
    # nightly, as directo's on olimpo; the lab's test runs it by hand
    systemd.services.lab-backup = {
      description = "the lab's backup, its restore drill and the copy to the mirror";
      path = [
        crl
        pkgs.restic
        pkgs.openssh
        pkgs.coreutils
        fingerprint
      ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${crl}/bin/crl backup /etc/lab/backup.conf";
      };
    };
    systemd.timers.lab-backup = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 02:15:00";
        Persistent = true;
      };
    };
  };
in
{
  inherit
    exporter
    pulled
    monitor
    backup
    rules
    alertNames
    probes
    dashboard
    backupConf
    textDir
    ;
}
