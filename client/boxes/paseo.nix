# Paseo, which runs the agents Liton's room agents answer with: Claude
# Code, with the box's Anthropic key, in the workspaces under
# /var/lib/paseo/workspaces. It listens on 127.0.0.1 alone, for Liton, and
# shares a password with it (the paseo-env secret, PASEO_PASSWORD=…).
{ config, lib, pkgs, inputs, ... }:
let
  # Paseo and Claude Code from the claude input's newer nixpkgs, for
  # current models: Paseo lists a Claude model only when its manifest knows
  # it and Claude Code is new enough to run it (Opus 5.6: Paseo 0.22 and
  # Claude Code 2.1.354). `kai update claude` moves both.
  unstable = import inputs.claude {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfreePredicate = package: lib.getName package == "claude-code";
  };
  inherit (unstable) paseo claude-code;
  home = "/var/lib/paseo";
in
{
  users.users.paseo = {
    isSystemUser = true;
    group = "paseo";
    inherit home;
  };
  users.groups.paseo = { };

  # The workspaces and Paseo's sessions are backed up with the rest of
  # /var/lib; kai-box-restore stops Paseo while it puts them back.
  kaiBox.backup.services.paseo = [ home ];

  # The office's workspace, the folder its agents read.
  systemd.tmpfiles.rules = [
    "d ${home} 0750 paseo paseo -"
    "d ${home}/workspaces 0750 paseo paseo -"
    "d ${home}/workspaces/office 0750 paseo paseo -"
  ];

  systemd.services.paseo = {
    description = "Paseo, which runs the room agents' sessions";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [
      claude-code
      pkgs.git
      pkgs.bash
      pkgs.coreutils
      # Paseo runs `ps --ppid` when a session's turn ends, and crashes, with
      # every session's turn, when it can't.
      pkgs.procps
    ];
    environment = {
      PASEO_HOME = home;
      PASEO_LISTEN = "127.0.0.1:6767";
      HOME = home;
      # Room agents speak in text: no speech models to download.
      PASEO_DICTATION_ENABLED = "false";
      PASEO_VOICE_MODE_ENABLED = "false";
    };
    # The key is root's file; systemd hands it to the service alone.
    script = ''
      ANTHROPIC_API_KEY="$(< "$CREDENTIALS_DIRECTORY/anthropic-api-key")"
      export ANTHROPIC_API_KEY
      exec ${paseo}/bin/paseo-server --no-relay
    '';
    serviceConfig = {
      User = "paseo";
      Group = "paseo";
      EnvironmentFile = "/run/secrets/paseo-env";
      LoadCredential = "anthropic-api-key:/run/secrets/anthropic-api-key";
      WorkingDirectory = home;
      Restart = "on-failure";
      RestartSec = 5;
      KillSignal = "SIGTERM";
      TimeoutStopSec = 15;
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ReadWritePaths = [ home ];
      PrivateTmp = true;
    };
  };

  # The office's workspace as a git repository, so Start on a ticket can
  # make each agent a worktree and branch of its own there.
  systemd.services.paseo-office-repo = {
    description = "Make the office's workspace a git repository";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-tmpfiles-setup.service" ];
    before = [ "paseo.service" ];
    path = [ pkgs.git ];
    environment = {
      HOME = home;
      GIT_AUTHOR_NAME = "Office";
      GIT_AUTHOR_EMAIL = "office@localhost";
      GIT_COMMITTER_NAME = "Office";
      GIT_COMMITTER_EMAIL = "office@localhost";
    };
    script = ''
      cd ${home}/workspaces/office
      if [ ! -e .git ]; then
        git init -q -b main
        git commit -q --allow-empty -m "Start the office's workspace"
      fi
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "paseo";
      Group = "paseo";
    };
  };

  # Liton reaches it with the same password.
  services.liton.environmentFile = "/run/secrets/paseo-env";
  systemd.services.liton = {
    after = [ "paseo.service" ];
    wants = [ "paseo.service" ];
  };
}
