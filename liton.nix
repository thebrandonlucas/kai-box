# Runs Liton, the rooms the customer's staff talk in, with their agents,
# at the root of the box's site: https://acme-box.tail1234.ts.net/. The
# Kaifile takes Liton's module from its flake and gives the site to it:
#
#   Input("liton", "github:thebrandonlucas/liton/<rev>"),
#   ...
#   Services([Caddy([Site(site, ReverseProxy("127.0.0.1:8095"))])]),
#   InputModules("liton", ["nix/module.nix"]),
#   InputModules("kai-box", [..., "liton.nix"]),
#
# and boxes/box.nix names the customer's setup, which its Litonfile.roc
# evaluates to, and the name passkeys are for:
#
#   kaiBox.liton.setupFile = ../liton.setup.json;
#   services.liton.rpId = config.kaiBox.routes.site;
#
# The daemon listens on 127.0.0.1 alone, so only Caddy, on the tailnet,
# reaches it; it answers the site's name and requires a paired device.
# Liton 0.2 and later make the owner, an operator who can't be removed,
# at the daemon's first start, and ignore kaiBox.liton.owner, which only
# Liton 0.1 reads: there it is the operator's key, added to the setup here.
#
# Liton keeps its rooms, people and devices in /var/lib/liton/liton.db.
# Before each backup it is dumped, consistently, to /data/backup/liton.sql,
# which the restore test requires and kai-box-restore rebuilds the
# database from; kai-box-status gives liton's state.
#
# Root's shell has LITON_DB and LITON_URL set, so `liton pair` writes a
# pairing code into the daemon's database and prints a link on the site.
#
# `kai-box-vendor-token` prints a new token of the role `vendor`, which
# keeps it to the box's Feedback tickets, for the builders' Liton to
# follow them with, as `aion customer feedback` does: it signs root's
# `liton` in as the owner if it isn't, makes an agent invite and redeems
# it on the box. Each run makes a new vendor, so run it once per handover.
{ config, lib, pkgs, ... }:
let
  cfg = config.kaiBox.liton;
  liton = config.services.liton;
  site = config.kaiBox.routes.site;
  database = "/var/lib/liton/liton.db";
  setup = lib.importJSON cfg.setupFile // { inherit (cfg) owner; };
  vendorToken = pkgs.writeShellApplication {
    name = "kai-box-vendor-token";
    runtimeInputs = [ liton.package pkgs.curl pkgs.jq ];
    text = ''
      # The daemon itself, which answers its loopback name too.
      export LITON_URL=http://${liton.host}:${toString liton.port} LITON_DB=${database}
      invite() { liton invite --agent --role vendor "Builders' liton" 2>/dev/null | head -n 1; }
      link=$(invite) || link=""
      if [[ $link != *"#invite="* ]]; then
        # Root's CLI isn't signed in, or its token is from an earlier box.
        liton login "$(liton pair | head -n 1)" >/dev/null
        link=$(invite)
      fi
      jq -n --arg secret "''${link##*#invite=}" '{secret: $secret, token: true}' \
        | curl -sSf -X POST -H 'Content-Type: application/json' --data @- "$LITON_URL/liton/v1/invite" \
        | jq -er .token
    '';
  };
in
{
  options.kaiBox.liton = {
    setupFile = lib.mkOption {
      type = lib.types.path;
      description = "The customer's liton.setup.json, which `liton setup` makes from their Litonfile.roc.";
    };
    owner = lib.mkOption {
      type = lib.types.strMatching "([0-9a-f]{64})?";
      default = "";
      description = "The owner's Nostr public key, 64 hex digits, or none.";
    };
  };

  config = {
    assertions = [
      {
        assertion = site != null;
        message = "liton.nix serves Liton at kaiBox.routes.site, which boxes/box.nix sets";
      }
      {
        assertion = liton.host == "127.0.0.1" && liton.port == 8095;
        message = "the Kaifile's Site proxies to 127.0.0.1:8095, where services.liton must listen";
      }
    ];

    services.liton = {
      enable = true;
      allowedHosts = lib.optional (site != null) site;
      auth = "required";
      setupFile = pkgs.writeText "liton.setup.json" (builtins.toJSON setup);
      # Rooms are the relay's alone, without the mock's scripted ones.
      extraEnvironment.LITON_MOCK = "off";
    };
    # The daemon exits 143 on SIGTERM, which would make every stop, a
    # switch's restart included, a failure. Liton's module should say so.
    systemd.services.liton.serviceConfig.SuccessExitStatus = [ 143 ];

    environment.variables = {
      LITON_DB = database;
    } // lib.optionalAttrs (site != null) { LITON_URL = "https://${site}"; };
    environment.systemPackages = [ pkgs.sqlite vendorToken ];

    kaiBox.backup.dumps."liton.sql" = "${pkgs.sqlite}/bin/sqlite3 -readonly ${database} .dump";
    # Its state directory is a DynamicUser's, under /var/lib/private.
    kaiBox.backup.services.liton = [ "/var/lib/private/liton" ];
    kaiBox.backup.loads."liton.sql" = "rm -f ${database} ${database}-wal ${database}-shm && ${pkgs.sqlite}/bin/sqlite3 ${database} && chown --reference=/var/lib/private/liton ${database}";
    kaiBox.status.services = [ "liton" ];
    environment.etc."kai/status.d/liton.json".text = builtins.toJSON {
      version = liton.package.version;
      inherit (cfg) owner;
      roles = map (role: role.name) setup.roles;
    };
  };
}
