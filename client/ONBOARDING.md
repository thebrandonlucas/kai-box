# Onboarding

Work through this in the customer's repository. kai refuses to build the box
while a secret it declares is missing, so nothing is billed before steps 1
to 5 are done. The Kaifile declares six, each set in one of them:

| Secret | Step |
|---|---|
| `tailscale-authkey` | 1. Tailnet |
| `root-password-hash` | 2. Console password |
| `anthropic-api-key` | 3. AI key |
| `paseo-env` | 4. Agents' password |
| `restic-env`, `restic-password` | 5. Backups |

Healthchecks' two, `healthchecks-url` and `healthchecks-ping-key`, are
optional and declared only once you set it up, under [Later](#later).

First lock the repository's inputs: `kai secret set` needs the lock
file, so run this before any of the steps below.

```sh
kai update
```

The commands read each secret with `read -rs`, which neither echoes it nor
keeps it in the shell's history: paste it at the prompt and press Enter.
`kai secret set` encrypts it to `secrets/box/<name>.age`, which is
committed; `unset` drops it from the shell afterwards.

- [ ] **1. Tailnet.** The customer creates a Tailscale tailnet and invites
  you as an Admin. In its access controls add

  ```json
  "tagOwners": {
    "tag:kai-box": ["autogroup:admin"],
    "tag:<operator-tag>": ["autogroup:admin"]
  },
  "grants": [
    { "src": ["autogroup:admin", "tag:<operator-tag>"], "dst": ["tag:kai-box"], "ip": ["*"] },
    { "src": ["autogroup:member"], "dst": ["tag:kai-box"], "ip": ["tcp:80", "tcp:443"] }
  ]
  ```

  `tag:<operator-tag>` is the tag your own device joins the tailnet with,
  such as `tag:dev`. A tagged device belongs to its tag, not to you, so it
  is not in `autogroup:admin` even though you are: without the tag in the
  first grant your device cannot reach the box. Tailscale refuses a policy
  naming a tag `tagOwners` does not declare, hence its entry there. Leave it
  out if your device is not tagged.

  The second grant lets the customer's staff reach the box's web services,
  and nothing else on it. Under DNS, turn on MagicDNS and **HTTPS
  Certificates**: Caddy serves Liton and the projects at
  `https://<slug>-box.<tailnet>/` with a certificate from Tailscale.

  Under Settings → Keys, generate an auth key: **pre-approved, tagged
  `tag:kai-box`, not ephemeral, not reusable.** Tagged devices have key
  expiry off. Write the tailnet's MagicDNS suffix (such as `tail1234.ts.net`)
  to `aion/tailnet`, then:

  ```sh
  read -rsp 'Tailscale auth key: ' AUTH_KEY; echo
  printf %s "$AUTH_KEY" | kai secret set box tailscale-authkey
  unset AUTH_KEY
  ```

  The key is single-use: installing again needs a new one.

- [ ] **2. Console password**, for Vultr's web console when the tailnet is
  down. Make it in your password manager and keep it there; `mkpasswd`
  asks for it without echoing it, and the box keeps only its hash.

  ```sh
  mkpasswd -m yescrypt | kai secret set box root-password-hash
  ```

- [ ] **3. AI key**, which the box's room agents answer with (Claude Code,
  run by Paseo, `boxes/paseo.nix`). Either the customer's own Anthropic
  Console org (they add you as a developer, create a `kai-box` workspace
  with a spend limit and issue its key), or a key from your org's
  workspace for this customer, with a cap. Then:

  ```sh
  read -rsp 'Anthropic API key: ' ANTHROPIC_API_KEY; echo
  printf %s "$ANTHROPIC_API_KEY" | kai secret set box anthropic-api-key
  unset ANTHROPIC_API_KEY
  ```

- [ ] **4. Agents' password.** Liton reaches Paseo, on 127.0.0.1, with a
  password both read from `paseo-env`. No one types it, so make a random
  one:

  ```sh
  printf 'PASEO_PASSWORD=%s\n' "$(head -c 32 /dev/urandom | base64 | tr -d '\n/+=')" \
    | kai secret set box paseo-env
  ```

- [ ] **5. Backups.** In Backblaze B2 (not Vultr, so one provider's outage
  or a closed account can't take the backups with the box), make a private
  bucket for this customer and an application key that can read and write
  only that bucket. Then write the repository and the key:

  ```sh
  B2_S3_ENDPOINT=s3.us-east-005.backblazeb2.com   # the bucket's S3 endpoint
  BUCKET=<bucket>
  read -rp 'B2 key ID: ' KEY_ID
  read -rsp 'B2 application key: ' APPLICATION_KEY; echo
  printf '%s\n' \
    "RESTIC_REPOSITORY=s3:https://$B2_S3_ENDPOINT/$BUCKET/<slug>" \
    "AWS_ACCESS_KEY_ID=$KEY_ID" \
    "AWS_SECRET_ACCESS_KEY=$APPLICATION_KEY" \
    | kai secret set box restic-env
  unset APPLICATION_KEY
  ```

  Then the restic password, which encrypts the backups. Make it in your
  password manager (32 random characters) and keep it there: without it no
  backup can be restored, and the box's copy goes with the box.

  ```sh
  read -rsp 'restic password: ' RESTIC_PASSWORD; echo
  printf %s "$RESTIC_PASSWORD" | kai secret set box restic-password
  unset RESTIC_PASSWORD
  ```

  The box backs up `/var/lib` and `/data` every night at about 03:00,
  keeping 7 daily, 5 weekly and 12 monthly snapshots, and restores the
  latest snapshot once a month to test it.

- [ ] **6. SMS (only if the box sends texts).** A2P 10DLC through the SMS
  provider, under the customer's own brand (a subaccount) so it can leave
  with them. Brand registration needs their legal name, EIN, address and a
  website with a privacy policy and SMS terms. Campaign registration needs the
  use case (such as appointment reminders), sample messages and the opt-in
  flow. Allow 1–3 weeks. The provider's token is a secret declared in the
  Kaifile's `Secrets` and set as in step 3.

- [ ] **7. Install.** The box runs a build of Liton's master
  (`liton-build.nix`), which nothing fetches: its archive must be in your
  Nix store, by the hash there, before the build. Check that it is:

  ```sh
  nix-build --no-out-link -A src -E '(import <nixpkgs> { }).callPackage ./pkgs/liton.nix { }'
  ```

  If it fails fetching `liton.invalid`, the archive has left the store:
  pack a new build with `liton-box` (written for one box; point it at this
  repository), which adds it to the store and writes `liton-build.nix`
  and the Kaifile's `Input("liton", ...)` for it. Then:

  ```sh
  aion customer machine new <slug> box
  git add -A && git commit -m "Install the box"
  ```

  Then check that the box is on the tailnet, and that `ssh root@<slug>-box
  kai-box-status` shows no problems. A join that failed or timed out has
  usually consumed the single-use auth key: generate a new one and set it
  as in step 1 before installing again.

- [ ] **8. Liton.** The staff's rooms are at the site's root,
  `https://<slug>-box.<tailnet>/`, for devices on the tailnet alone. The
  decks and roles are `Litonfile.roc`'s: Rooms, Inbox, Tickets and
  Feedback; `admin` (the office manager, who invites and removes staff),
  `staff`, `agent` for room agents, and `vendor` for the
  builders' Liton. Change it in a Liton checkout at the commit the box
  runs, as its header says, and commit the `liton.setup.json` it gives.
  Staff and admins dictate with the mic in each composer: the box
  transcribes it itself (`liton-speech`), so audio never leaves it.

  Sign in first, as the owner, an operator no one can remove, whom Liton
  makes at its first start. On the box, `liton pair` prints the owner's
  code and a link on the site, good for 10 minutes:

  ```sh
  ssh root@<slug>-box liton pair
  ```

  Open the link on your device: it asks your name and makes your passkey,
  for the box's name (`services.liton.rpId`, in boxes/box.nix). Liton
  makes you an admin of each of the setup's rooms.

  Invite the office manager in Settings → People: their name, the `admin`
  role and the rooms they sign into. Send them the link it shows; it works
  once, within 7 days. They invite the staff the same way, as `staff`, or
  you do.

  Each person opens their link, and later `https://<slug>-box.<tailnet>/`,
  on a device signed in to the customer's tailnet with the Tailscale app;
  their phone can add it to the home screen. Anywhere else the name does
  not resolve.

  The setup's rooms (`#general` and `#office`) are made at the daemon's
  start; open ones anyone with a rooms role joins.

- [ ] **9. Room agents.** In Settings → People, **Add agent**: name it
  (such as Bob), pick its rooms, the `office` workspace, Claude and its
  model, and its instructions. Its role, `agent`, answers in its rooms
  and files and works the office's tickets when asked, Feedback's
  included. Mention it in a room (`@Bob …`) and it answers in the thread. On
  its page pick who approves its replies first, if anyone; they wait in
  that role's Inbox.

- [ ] **10. Feedback.** Staff report problems with Liton itself in the
  Feedback deck, the box's Feedback project, or ask a room agent to file
  it there. `aion customer up` hands it to your own Liton when aion's
  `liton` credential file names it (see aion's README); otherwise, or to
  hand it over again:

  ```sh
  aion customer feedback <slug>
  ```

  Your Liton then lists the box under Settings → Hosts, its feedback on
  the Customer feedback Board, and tells the box's tickets which of yours
  tracks each, and how it goes. The `vendor` role it holds keeps it to
  Feedback's tickets. By hand: `ssh root@<slug>-box kai-box-vendor-token`
  prints a token to add the box with under Settings → Hosts.

## Later

- [ ] **Status, with Healthchecks.** Optional: without it the box runs,
  backs up and restore-tests as ever, and `kai-box-status` on it prints its
  status, but nothing alerts you when a backup fails or the box goes
  quiet. With it the box pings your Healthchecks: its status every 15
  minutes, each backup and each monthly restore test. Its checks are
  created on their first ping, named `<slug>-box-status`,
  `<slug>-box-backup-b2` and `<slug>-box-restore-test-b2`, in the project
  whose ping key the box holds.

  In the Kaifile, uncomment the two `healthchecks-*` secrets, which turns
  the pings on (kai-box's `healthchecks.nix`). Then give the box
  Healthchecks' ping URL and the project's ping key (Project Settings →
  Ping key), and switch. On healthchecks.io the ping URL is
  `https://hc-ping.com`; a Healthchecks of your own has its own, such as
  `https://hc.example.com/ping`, without a trailing slash.

  ```sh
  printf %s https://hc-ping.com | kai secret set box healthchecks-url
  read -rsp 'Healthchecks ping key: ' PING_KEY; echo
  printf %s "$PING_KEY" | kai secret set box healthchecks-ping-key
  unset PING_KEY
  git add -A && git commit -m "Report to Healthchecks" && kai machine switch box
  ```

  After the first pings arrive, set each check's period: status 15 minutes
  with 15 minutes' grace, backup 1 day with 6 hours', and restore test
  `0 0 1 * *` (cron) with 1 day's. The status ping's body is the box's
  status as JSON, which Healthchecks keeps.
