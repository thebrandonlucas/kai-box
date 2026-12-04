# A customer's Kai box. `aion customer new` copies this directory into the
# customer's own repository and writes the aion/ files: the customer's slug,
# the keys that may log in as root, the Operators who can read the secrets
# and the tailnet's MagicDNS suffix. Everything else is this file, the kai-box
# modules it names, boxes/box.nix, the customer's own projects and routes,
# and Litonfile.roc with the liton.setup.json it evaluates to.
#
# After install the box is reached only over the customer's tailnet, as
# root@<slug>-box, so `kai machine switch box` applies a change.
app [kaifile] {
	machine: "https://github.com/thebrandonlucas/kai/releases/download/v0.0.13/machine-2i4asMSMGmUHdfaADoxSsYyDwyKvpm6hfGdrp1DqhVc.tar.zst",
	pf: platform "https://github.com/thebrandonlucas/kai/releases/download/v0.0.13/6T3kaftw9oSnAgw4KkodsGVhroQvVb2LZnxRZCqsWKek.tar.zst",
	std: "https://github.com/thebrandonlucas/kai/releases/download/v0.0.13/std-H7SpbnSTMkdUqJjSYVqXiKRqQUmefutvMTC81Rv2ZYjo.tar.zst",
}

import pf.Kaifile
import std.Config
import std.Std
import machine.Machine

import "aion/name" as name : Str
import "aion/root-keys" as root_keys : Str
import "aion/operators" as operators : Str
import "aion/tailnet" as tailnet : Str

lines = |text| text.split_on("\n").map(Str.trim).keep_if(|line| !line.is_empty())

box = "${name.trim()}-box"

# The box's name on the customer's tailnet. Caddy serves Liton, the staff's
# rooms, at its root and the projects under paths of it (boxes/box.nix).
site = "${box}.${tailnet.trim()}"

project : List(Config.Setting)
project = [
	Name(name.trim()),
	# The box's nixpkgs, held at 89570f2 because kai's kexec installer
	# doesn't evaluate on current nixos-unstable (nixos-images#453). Drop
	# this line, then `kai update default`, once kai releases its fix
	# (branch machine/installer-nixpkgs).
	Packages("default", From(NixPackages("github:NixOS/nixpkgs/89570f24e97e614aa34aa9ab1c927b6578a43775"))),
	Input("kai-box", "github:thebrandonlucas/kai-box"),
	# A newer nixpkgs for Claude Code alone (boxes/paseo.nix), whose models
	# the box's own nixpkgs is too old to offer.
	Input("claude", "github:NixOS/nixpkgs/nixos-unstable"),
	# Liton's module at the commit of master liton-build.nix packs.
	Input("liton", "github:thebrandonlucas/liton/f8895f0a7c16393d656ed8f95eb327811fe1cc2b"),
]

kaifile = Kaifile.new([
	Std.plugin(project),
	Machine.plugin(
		project,
		[
			Machine(
				"box",
				[
					System("x86_64-linux"),
					StateVersion("26.05"),
					HostName(box),
					Host("root@${box}"),
					User("root", [SshKeys(lines(root_keys))]),
					Ssh,
					Disk(SingleDisk("/dev/vda")),
					Operators(lines(operators)),
					Secrets([
						Secret("tailscale-authkey", []),
						Secret("root-password-hash", []),
						Secret("restic-env", []),
						Secret("restic-password", []),
						# Healthchecks is optional: declaring these two turns its pings
						# on (kai-box's healthchecks.nix; ONBOARDING.md, Later).
						# Secret("healthchecks-url", []),
						# Secret("healthchecks-ping-key", []),
						# The Anthropic key Paseo's agents use, for room agents.
						Secret("anthropic-api-key", []),
						# PASEO_PASSWORD=…, which Liton reaches Paseo with.
						Secret("paseo-env", []),
					]),
					Services([Caddy([Site(site, ReverseProxy("127.0.0.1:8095"))])]),
					InputModules("liton", ["nix/module.nix"]),
					InputModules(
						"kai-box",
						[
							"profiles/vultr.nix",
							"tailnet.nix",
							"backup.nix",
							"status.nix",
							"routes.nix",
							"projects.nix",
							"liton.nix",
						],
					),
					Modules(["revision.nix", "boxes/box.nix", "boxes/paseo.nix"]),
				],
			),
		],
	),
])
