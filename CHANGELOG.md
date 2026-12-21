# Changelog

## 0.2.0 — core account linking (server + Discord bot)

- Licence moved to GPL-3.0-or-later.
- Discourse plugin: `plugin.rb` metadata, routes, `:user_destroyed` cleanup, bot
  start hook.
- Tables: `discourse_discord_connector_links` (unique user_id, unique
  discord_user_id) and `discourse_discord_connector_link_codes` (unique code,
  origin discourse|discord, expiry, consumed_at).
- `DiscourseDiscordConnector::Code`: 8-char unambiguous codes, `ABCD-EFGH`
  display format, lenient normalisation.
- `DiscourseDiscordConnector::Linker`: issue codes from either side, consume in
  a transaction, one-time claim, conflict checks (`user_already_linked`,
  `discord_already_linked`), unlink and lookup helpers.
- Controller: `/discourse-discord-connector/me`, `/codes`, `/codes/consume`,
  `/bot/codes`, `/bot/links` (bot endpoints admin API key only, CSRF/XHR skips).
- Discord bot (`discordrb`, in-process): `/link [code]`, `/unlink`,
  `/linkstatus`; errors answered in plain language.
- Settings + English locale for all settings.
- Pure-Ruby minitest for the code helper; CI now has Ruby files so
  `codeql-ruby.yml` fires; `validate.sh` runs the minitest when Ruby exists.

## 0.1.0 — scaffolding

- Repository created with README, CI validation, secret scanning, CodeQL and
  dependency review.
