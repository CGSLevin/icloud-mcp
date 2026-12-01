# Hosting this fork

This fork runs the server for one owner on a hosted machine: Docker, a Cloudflare Tunnel, and Claude (claude.ai) as the only
client, connected at `https://<your-host>/mcp`. It starts locked down. Nothing was removed from the code: every switch below is
an ordinary setting, so you can widen it later in `.env` without a code change.

## The hosted defaults

The Docker image sets these, and `.env.example` repeats them. A value in your `.env` wins over the image.

| Setting | Hosted value | What it means |
| --- | --- | --- |
| `READ_ONLY` | `true` | No sending, drafts, moving, deleting, or calendar or contact changes. Write tools are not offered at all. |
| `ALLOW_SEND` | `false` | No send tools, even when read-only is later turned off. |
| `SEND_REQUIRES_APPROVAL` | `true` | If sending is ever turned on, every message waits for your approval first. Keep it `true`. |
| `ALLOW_CALENDAR_INVITES` | `false` | Calendar changes never email guests (invitations would bypass the approval step). |
| `DASHBOARD_SETTINGS` | `off` | The dashboard cannot change settings. Only `.env` decides, so a dashboard sign-in can never turn read-only or sending back on. |
| `OWNER_PASSWORD_LOGIN` | `false` | The dashboard takes passkeys only, from your first passkey on (see below). |
| `OAUTH_ALLOWED_REDIRECT_HOSTS` | `claude.ai,claude.com` | Only Claude can be connected. Browser requests to `/mcp` from other clients' sites are refused too. |

Leave `ADMIN_PORT`, `BRIDGE_TOKEN` and the Mac-helper switches (`ENABLE_REMINDERS`, `ENABLE_NOTES`, `ENABLE_DRIVE`, `ENABLE_MAPS`,
`ENABLE_IMESSAGE`, `ENABLE_HEALTH`, `SHORTCUTS_ALLOW`) unset. `docker-compose.yml` publishes no Mac-helper port.

To change a setting: edit `.env`, then run `docker compose up -d` so the container restarts with it.

## Sign-in, in this order

1. **A long random owner password.** `./configure.sh` generates one if you press Enter at the prompt. Keep it in your password
   manager. It is not your Apple password.
2. **Sign in to the dashboard once** at `https://<your-host>/dashboard` with that password.
3. **Add a passkey** under Security (Face ID or Touch ID). Add a second one on another device as a spare.
4. **Password sign-in to the dashboard is now off.** `OWNER_PASSWORD_LOGIN=false` is already set, and it takes effect when the first
   passkey exists. Until then the password still works, so it cannot lock you out. The last passkey cannot be removed while
   password sign-in is off.

The owner password still guards one page: `/login`, where you approve a new app (for example when you first add the connector in
Claude). Approving a queued message follows the dashboard's rule, so it needs a passkey.

If you lose every passkey: set `OWNER_PASSWORD_LOGIN=true` in `.env`, run `docker compose up -d`, sign in with the password and add
a new passkey.

## Widening it later, one step at a time

### Step 1: read-only (the default)

Claude can search and read mail, calendar and contacts. Nothing can be changed or sent.

### Step 2: drafts, nothing sent

```
READ_ONLY=false
ALLOW_SEND=false
```

The server then offers `mail_save_draft` and `mail_update_draft`, which put drafts in your iCloud Drafts folder (they sync to your
devices), and no send tool at all: `mail_send_message`, `mail_reply_to_message`, `mail_forward_message` and `mail_send_draft` do
not exist. You read each draft and send it yourself from Mail.

`READ_ONLY=false` also turns on the other write tools: marking, moving and deleting mail (deleted mail goes to Trash), folders,
bulk actions, unsubscribing, and calendar and contact changes. To allow drafts and nothing else, also set `TOOLS` to the read tools
plus the two draft tools:

```
TOOLS=mail_list_folders,mail_search_messages,mail_list_awaiting_reply,mail_find_correspondent,mail_get_message,mail_get_messages,mail_list_changes,mail_get_thread,mail_list_senders,mail_extract_bookings,mail_get_attachment,mail_save_draft,mail_update_draft,calendar_list_calendars,calendar_list_events,calendar_find_free_time,calendar_get_event,contacts_search_contacts,contacts_get_contact,contacts_list_birthdays,contacts_list_groups,contacts_get_group,icloud_get_time,icloud_check_health
```

These names come from the v0.13.0 source. If any of them is wrong, or names a tool these settings do not offer, the server refuses
to start and lists the real names, so a typo cannot quietly let more through.

### Step 3: sending, each message approved by you

```
READ_ONLY=false
ALLOW_SEND=true
SEND_REQUIRES_APPROVAL=true
```

The send tools exist again, but they only queue a message. Nothing leaves until you open the dashboard's Approvals page, sign in
with your passkey, read the exact message and press Approve. Unapproved messages expire after 24 hours (`OUTBOX_TTL_SECONDS`).
`SEND_ALLOWLIST` can also limit who may receive mail at all.

With sending on, `mail_save_draft` is replaced by `mail_send_message` with `draft=true`. If you use the `TOOLS` line from step 2,
swap `mail_save_draft` for `mail_send_message,mail_reply_to_message,mail_forward_message,mail_send_draft`.

In Claude, also set the send tools to ask before each use in the connector's tool permissions, so Claude asks you in the chat
before it queues anything. Never set `SEND_REQUIRES_APPROVAL=false` on a hosted server, and leave `ALLOW_CALENDAR_INVITES=false`.

## Pinned versions

Rebuilds are reproducible: nothing floats to "latest".

- **Python base image:** `Dockerfile`, by tag and digest. Update both together.
- **cloudflared:** `docker-compose.yml`, by release and digest (amd64 and arm64). Update both together.
- **Python packages:** `requirements-docker.txt`, every package at an exact version with its hashes, installed with
  `--require-hashes`. The header of that file has the command that regenerates it. It skips releases younger than about a week on
  purpose.

GitHub's Dependabot does not run on a fork unless you turn it on in the repository settings.

## What this fork removed

- The Mac-helper bridge port (8001) from `docker-compose.yml`, and the image no longer binds the bridge to every interface. To use
  the helper with Docker anyway, set `BRIDGE_HOST=0.0.0.0` and publish the port yourself on a private LAN or VPN address only.
- `.github/workflows/pr-agent.yml`, which sent pull-request diffs to NVIDIA's AI service for review.
- `.github/workflows/publish.yml`, which published releases to PyPI and the MCP Registry.

## Optional, not done here

- Cloudflare Access on `/dashboard` and `/login` only. Only your browser visits those. Claude's servers use `/mcp`, `/token`,
  `/register`, `/revoke` and `/.well-known/...`, which must stay open. Test that connecting from Claude still works afterwards.
- `TOOLS` to trim even the read tools, and `MAIL_MAX_AGE_DAYS` to limit how far back searches reach.
- A startup check that refuses to run if a write tool is registered while `READ_ONLY=true`.
