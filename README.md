# discourse-discord-connector-plugin

A **Discourse plugin** plus a **Discord bot** that connects a Discord account to
a Discourse account — and back — on a self-hosted forum. Either side can start
the link; either side can end it; the link lives once, in Discourse.

Licence: **GPL-3.0-or-later**.

> **Status: 0.2.0 — core account linking (server side + bot).** Frontend UI for
> the forum user page and role sync are next.

## What it does

- **Link from the forum** — a logged-in forum user generates a one-time code
  (`POST /discourse-discord-connector/codes`) and types it into Discord with
  `/link <code>`.
- **Link from Discord** — a Discord user runs `/link` with no code, gets a
  one-time code from the bot, and enters it on the forum.
- **Unlink from either side** — forum user endpoint or `/unlink` in Discord.
- **One-to-one by construction** — one forum user per Discord account and one
  Discord account per forum user, enforced by unique indexes and re-checked in
  transactions (a code can be used exactly once).
- Codes are 8 characters from an unambiguous alphabet (`ABCD-EFGH`), valid for
  10 minutes by default (setting), stored uppercase and matched however the
  user types them.

## Layout

| Path | Purpose |
| --- | --- |
| `plugin.rb` | Plugin metadata, routes, user-cleanup hook, bot start |
| `lib/discourse_discord_connector/code.rb` | Code generation/normalisation (`ABCD-EFGH`) |
| `lib/discourse_discord_connector/linker.rb` | All linking rules: issue, consume, unlink, lookup |
| `lib/discourse_discord_connector/bot.rb` | discordrb bot: `/link`, `/unlink`, `/linkstatus` |
| `app/models/discourse_discord_connector_link.rb` | The mapping (`user_id` ⇄ `discord_user_id`) |
| `app/models/discourse_discord_connector_link_code.rb` | One-time codes (`origin`: discourse \| discord) |
| `app/controllers/discourse_discord_connector_links_controller.rb` | JSON endpoints |
| `config/settings.yml` | Site settings |
| `db/migrate/*` | Tables + unique indexes |
| `tests/code_test.rb` | Pure-Ruby minitest for the code helpers |

## HTTP API (all JSON, prefix `/discourse-discord-connector`)

Forum user endpoints (require a logged-in session or user API key):

| Method | Path | Body | Result |
| --- | --- | --- | --- |
| GET | `/me` | — | `{ linked, user, discord, linked_via, linked_at }` |
| POST | `/codes` | — | `{ code: "ABCD-EFGH", expires_at, expires_in_seconds }` |
| POST | `/codes/consume` | `code` | Link the current user to the Discord user who owns the code |
| DELETE | `/me` | — | `204` |

Discord bot endpoints (require an **admin** API key: `Api-Key` + `Api-Username`):

| Method | Path | Body | Result |
| --- | --- | --- | --- |
| POST | `/bot/codes` | `discord_user_id`, `discord_username` | `{ code, expires_at, expires_in_seconds }` |
| POST | `/bot/links` | `code`, `discord_user_id`, `discord_username` | `{ linked: true, user, discord, … }` |
| GET | `/bot/links?discord_user_id=` | — | `{ linked, user, discord, … }` |
| DELETE | `/bot/links` | `discord_user_id` | `{ removed: N }` |

Errors: `422`/`409`/`410`/`404` with `{ error: "<symbol>", message: "…" }` —
`code_invalid`, `code_used`, `code_expired`, `user_already_linked`,
`discord_already_linked`, `discord_mismatch`, `discord_id_required`.

## Discord bot

Runs inside the Discourse process (construction-kit style) when the plugin is
enabled and a bot token is set; failures are logged and never block boot.

- `/link` — no code: issues a code to enter on the forum
- `/link <code>` — consumes a forum-issued code, links your Discord account
- `/unlink` — removes the link
- `/linkstatus` — shows the linked forum username

## Site settings

| Setting | Default | Notes |
| --- | --- | --- |
| `discourse_discord_connector_enabled` | `false` | Master switch |
| `discourse_discord_connector_bot_token` | empty | Secret; bot runs only when set |
| `discourse_discord_connector_code_ttl_minutes` | `10` | 1–60 |
| `discourse_discord_connector_linked_role_id` | empty | Reserved for role sync |

## Install (on the forum server)

```sh
cd /var/www/discourse/plugins
git clone https://github.com/wickedyoda/discourse-discord-connector-plugin.git
cd /var/www/discourse && su discourse -c 'bundle exec rake db:migrate'
# then rebuild the app so plugin code is loaded:
/var/discourse/launcher rebuild app
```

## Development

Every PR runs validation (`.github/workflows/`): repository checks + shellcheck
+ `ruby -c` + minitest (`ruby tests/code_test.rb`), actionlint, gitleaks,
zizmor, CodeQL (actions; ruby once `.rb` exists), dependency review.

```sh
ruby tests/code_test.rb
```
