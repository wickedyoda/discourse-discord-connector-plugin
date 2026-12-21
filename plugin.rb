# frozen_string_literal: true

# name: discourse-discord-connector
# about: Links Discourse accounts with Discord accounts (from either side) and runs an in-process Discord bot.
# version: 0.2.0
# authors: wickedyoda
# url: https://github.com/wickedyoda/discourse-discord-connector-plugin
# required_version: 3.2.0
# license: GPL-3.0-or-later

enabled_site_setting :discourse_discord_connector_enabled

require_relative "lib/discourse_discord_connector/code"
require_relative "lib/discourse_discord_connector/linker"

after_initialize do
  Discourse::Application.routes.append do
    scope path: "discourse-discord-connector", defaults: { format: :json } do
      get "me" => "discourse_discord_connector_links#me"
      delete "me" => "discourse_discord_connector_links#destroy"
      post "codes" => "discourse_discord_connector_links#create_code"
      post "codes/consume" => "discourse_discord_connector_links#consume_code"
      post "bot/codes" => "discourse_discord_connector_links#bot_create_code"
      get "bot/links" => "discourse_discord_connector_links#bot_lookup"
      post "bot/links" => "discourse_discord_connector_links#bot_create_link"
      delete "bot/links" => "discourse_discord_connector_links#bot_destroy_link"
    end
  end

  on(:user_destroyed) do |user|
    DiscourseDiscordConnectorLink.where(user_id: user.id).delete_all
    DiscourseDiscordConnectorLinkCode.where(user_id: user.id).delete_all
  end

  if SiteSetting.discourse_discord_connector_enabled &&
       SiteSetting.discourse_discord_connector_bot_token.present?
    begin
      require_relative "lib/discourse_discord_connector/bot"
      DiscourseDiscordConnector::Bot.start!
    rescue StandardError, LoadError => e
      Rails.logger.error(
        "[discourse-discord-connector] bot not started: #{e.class}: #{e.message}",
      )
    end
  end
end
