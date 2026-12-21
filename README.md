# discourse-discord-connector-plugin

A **Discourse plugin** plus a **Discord bot** that connects a Discord account to
a Discourse account — and back — on a self-hosted forum. Users can link their
Discord identity to their forum identity from either side, and the link is
stored once, in Discourse.

> **Status: scaffolding.** Repository protection and CI are live. The plugin and
> bot code land after the design is approved (see the design note in `docs/`).

## What it will do

- Link a Discourse user ⇄ Discord user (from the forum, or from Discord).
- Keep the mapping in Discourse (source of truth) and expose it to the bot.
- Build on Discourse core's built-in Discord OAuth login
  (`provider_name: "discord"`), so no extra OAuth dance is required from users.
- Extensible: role/group sync and announcements are add-ons on top of the link.

## Architecture reference

The approach follows the
[Discord Bot Construction Kit](https://meta.discourse.org/t/discord-bot-construction-kit/122530)
(`merefield/discourse-discord-bot`): the Discord bot runs inside the Discourse
plugin process (Ruby, `discordrb`) and reads/writes Discourse through its own
models and jobs, so one deployment runs both halves. Trade-off: a single
`./launcher rebuild app` deploys everything, but the bot's lifetime is tied to
the app container.

## Planned layout

| Path | Purpose |
| --- | --- |
| `plugin.rb` | Discourse plugin entry point (name, version, settings, hooks) |
| `app/` | controllers, jobs, serializers |
| `config/settings.yml` | site settings (Discord client id/secret, bot token, guild id) |
| `lib/` | Discord bot process and linking service |
| `assets/` | admin + user UI (connect / disconnect buttons, status) |
| `spec/` | plugin specs (request + service) |
| `docs/` | design notes |
| `.github/` | CI: validation, secret scan, workflow scan, CodeQL, dependency review |

## Configuration the deployer will provide (later)

| Setting | Where it comes from |
| --- | --- |
| Discord OAuth client id / secret | Discord Developer Portal → your app → OAuth2 |
| Bot token | Discord Developer Portal → your app → Bot |
| Guild (server) id | Discord, with Developer Mode on |
| Linked role id (optional) | Role granted on linking or on membership sync |

## Development

Every PR runs validation. See `.github/workflows/`:

- **Lint and security** — repository checks, shell syntax, actionlint, gitleaks,
  zizmor
- **CodeQL** — `actions` and `ruby` analysis, alerting into code scanning
- **Dependency review** — blocks PRs that introduce high-severity vulnerable
  dependencies
- **Dependabot** — weekly bumps for actions and bundler

Locally:

```sh
sh .github/scripts/validate.sh
```
