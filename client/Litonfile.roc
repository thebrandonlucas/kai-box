## This customer's Liton, in the Sky theme: four decks. Rooms, where staff
## and their agents talk; Inbox, where staff approve the agents' replies
## that need it; Tickets, the office's own work, which staff write, work
## on, or Start an agent on; and Feedback, where staff report problems with
## Liton itself. Liton's examples/litonfile-kai-box, with the starting rooms
## and an admin role added: the office manager's, who invites and removes
## staff in Settings → People. Staff's UI is locked.
##
## Feedback is a Board of the box's Feedback project (prefix FB), which the
## box starts with. It reaches whoever builds the box's Liton without the
## box contacting them: their Liton subscribes to it holding the role
## `vendor`, which keeps it to Feedback's tickets. `aion customer feedback`
## hands it over, with a token `kai-box-vendor-token` makes on the box
## (kai-box's liton.nix).
##
## Room agents, added in Settings → People, hold the role `agent` there
## unless picked otherwise, which here uses the box's tickets as well as
## its rooms, as the agent itself: "file that as a ticket" files it, and
## staff's "is there a ticket for that?" finds it.
##
## liton.setup.json beside it is what this evaluates to, which the box's
## services.liton reads. The owner is not here: the daemon makes the owner
## at its first start, who signs in with `liton pair` on the box and is an
## admin of each room below. Liton publishes its setup package with no
## release yet, so this is evaluated in a checkout of Liton (the commit the box runs), where
## the import below resolves:
##
##   cp Litonfile.roc $LITON/examples/litonfile-kai-box/
##   (cd $LITON && liton setup examples/litonfile-kai-box)
##   cp $LITON/liton.setup.json .
app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	setup: "../../setup/main.roc",
}

import pf.Stdout
import setup.Default
import setup.Setup

# The office's own tickets, which staff write and work on, or Start an
# agent on: liton's Board, named for what it holds.
tickets : Setup.Preset
tickets = { ..Default.board, name: "Tickets" }

# The box's Feedback project, a Board showing it alone.
feedback : Setup.Preset
feedback = {
	name: "Feedback",
	snapshot: {
		..Default.board.snapshot,
		grid: Default.with_tiles(Default.board.snapshot.grid, |tile| { ..tile, panes: tile.panes.map(|pane| if (pane.widget == "board") { ..pane, options: [{ key: "scope", value: "Feedback" }] } else pane) }),
	},
}

setup : Setup.Declared
setup = {
	..Setup.empty,
	presets: [Default.rooms, Default.inbox, tickets, feedback],
	default_preset: Default.rooms.name,
	themes: [Default.sky],
	default_theme: Default.sky.name,
	deck: [Default.rooms.name, Default.inbox.name, tickets.name, feedback.name],
	# The Inbox shows staff the agents' replies they approve.
	transformers: ["attention"],
	roles: [
		{ name: "admin", capabilities: ["rooms.v1", "voice.v1", "attention.v1", "people.v1", "tickets.v1", "chat.v1", "workspaces.v1"], presets: [Default.rooms.name, Default.inbox.name, tickets.name, feedback.name], locked: Bool.False, projects: [] },
		{ name: "staff", capabilities: ["rooms.v1", "voice.v1", "attention.v1", "tickets.v1", "chat.v1", "workspaces.v1"], presets: [Default.rooms.name, Default.inbox.name, tickets.name, feedback.name], locked: Bool.True, projects: [] },
		{ name: "agent", capabilities: ["rooms.v1", "tickets.v1"], presets: [], locked: Bool.True, projects: [] },
		{ name: "vendor", capabilities: ["tickets.v1"], presets: [], locked: Bool.True, projects: ["Feedback"] },
	],
	# The rooms the box starts with, created at start unless it has them.
	# Both are open: anyone whose role uses rooms joins them.
	rooms: [
		{ name: "general", about: "Everyone at the office", kind: Channel, private: Bool.False, open: Bool.True },
		{ name: "office", about: "Running the office", kind: Channel, private: Bool.False, open: Bool.True },
	],
	projects: [{ name: "Feedback", prefix: "FB" }],
}

main! = |_arguments| Stdout.line!(Setup.to_json(setup))

expect setup.presets.map(|preset| preset.name) == ["Rooms", "Inbox", "Tickets", "Feedback"] and setup.deck == ["Rooms", "Inbox", "Tickets", "Feedback"] and setup.transformers == ["attention"] and setup.roles.map(|role| (role.name, role.projects)) == [("admin", []), ("staff", []), ("agent", []), ("vendor", ["Feedback"])] and setup.roles.keep_if(|role| role.name == "agent").map(|role| role.capabilities) == [["rooms.v1", "tickets.v1"]] and setup.rooms.map(|room| room.name) == ["general", "office"] and setup.projects == [{ name: "Feedback", prefix: "FB" }]
