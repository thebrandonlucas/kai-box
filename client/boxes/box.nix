# This customer's own part of the box: its Liton setup, its projects, each
# in its own container, and any other Caddy routes. kai-box's modules hold
# the rest; Paseo, which Liton's room agents answer with, is boxes/paseo.nix.
{ config, lib, pkgs, ... }:
{
  # The box's name on the tailnet, the Site the Kaifile gives Caddy.
  kaiBox.routes.site = "${config.networking.hostName}.${lib.trim (builtins.readFile ../aion/tailnet)}";

  # Liton at the site's root (see kai-box's liton.nix): the setup
  # Litonfile.roc evaluates to. Liton makes the owner itself, who signs
  # in with a passkey from `liton pair`, so kaiBox.liton.owner stays unset.
  kaiBox.liton.setupFile = ../liton.setup.json;
  # The name passkeys are bound to, the site's. Changing it means making
  # every passkey again: `liton pair`, then `liton people relink --all`.
  services.liton.rpId = config.kaiBox.routes.site;
  # While prototyping, a build of liton's master rather than a release
  # (../liton-build.nix, written by liton-box).
  services.liton.package = pkgs.callPackage ../pkgs/liton.nix { };

  # Each project, served at https://<site>/<name>/ when it has a port
  # (see kai-box's projects.nix), such as
  #
  #   kaiBox.projects.crm = {
  #     memory = 2048;
  #     cpus = 2;
  #     address = "10.77.0.2";
  #     egress = "none";
  #     port = 8080;
  #     config = { pkgs, ... }: {
  #       systemd.services.crm = {
  #         wantedBy = [ "multi-user.target" ];
  #         serviceConfig.ExecStart = "${pkgs.crm}/bin/crm --data /data --port 8080";
  #       };
  #     };
  #   };
  kaiBox.projects = { };

  # Anything else under a path of the site, such as
  #   kaiBox.routes.paths."/files" = "localhost:8081";
  kaiBox.routes.paths = { };

  # Caddy takes the tailnet name's certificate from tailscaled, named
  # rather than left to Caddy, which asks Let's Encrypt instead, and fails,
  # once any other site names its own certificate source.
  services.caddy.virtualHosts.${config.kaiBox.routes.site}.extraConfig = lib.mkBefore ''
    tls {
    	get_certificate tailscale
    }
  '';
}
