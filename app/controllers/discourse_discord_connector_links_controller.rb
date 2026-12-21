# frozen_string_literal: true

class DiscourseDiscordConnectorLinksController < ::ApplicationController
  requires_plugin "discourse-discord-connector"

  # ApplicationController already does this; stated again here so static
  # analysis of the plugin on its own sees forgery protection explicitly.
  protect_from_forgery with: :exception

  # Discourse exempts API-key requests from XHR and CSRF checks in
  # ApplicationController#check_xhr / #handle_unverified_request, so the bot
  # endpoints need no skips here.

  before_action :ensure_logged_in, except: %i[bot_create_code bot_lookup bot_create_link bot_destroy_link]
  before_action :ensure_bot_access, only: %i[bot_create_code bot_lookup bot_create_link bot_destroy_link]

  rescue_from DiscourseDiscordConnector::Linker::Error do |error|
    render json: { error: error.code, message: error.message }, status: error.http_status
  end

  # --- forum user endpoints -------------------------------------------------

  def me
    render json: link_json(DiscourseDiscordConnector::Linker.link_for_user(current_user))
  end

  def create_code
    record = DiscourseDiscordConnector::Linker.issue_from_discourse(current_user)
    render json: {
             code: DiscourseDiscordConnector::Code.format(record.code),
             expires_at: record.expires_at,
             expires_in_seconds: (record.expires_at - Time.zone.now).to_i,
           }
  end

  def consume_code
    link =
      DiscourseDiscordConnector::Linker.consume_from_discourse(
        user: current_user,
        code: params[:code].to_s,
      )
    render json: link_json(link)
  end

  def destroy
    DiscourseDiscordConnector::Linker.unlink_user!(current_user)
    head :no_content
  end

  # --- Discord bot endpoints (admin API key) --------------------------------

  def bot_create_code
    record =
      DiscourseDiscordConnector::Linker.issue_from_discord(
        discord_user_id: params[:discord_user_id].to_s,
        discord_username: params[:discord_username].to_s,
      )
    render json: {
             code: DiscourseDiscordConnector::Code.format(record.code),
             expires_at: record.expires_at,
             expires_in_seconds: (record.expires_at - Time.zone.now).to_i,
           }
  end

  def bot_lookup
    link = DiscourseDiscordConnector::Linker.link_for_discord(params[:discord_user_id].to_s)
    render json: link_json(link)
  end

  def bot_create_link
    link =
      DiscourseDiscordConnector::Linker.consume_from_discord(
        code: params[:code].to_s,
        discord_user_id: params[:discord_user_id].to_s,
        discord_username: params[:discord_username].to_s,
      )
    render json: link_json(link)
  end

  def bot_destroy_link
    removed =
      DiscourseDiscordConnector::Linker.unlink_discord!(params[:discord_user_id].to_s).size
    render json: { removed: removed }
  end

  private

  def ensure_bot_access
    raise Discourse::InvalidAccess unless current_user&.admin?
  end

  def link_json(link)
    if link.nil?
      return { linked: false, discord: nil, user: nil }
    end

    {
      linked: true,
      user: {
        id: link.user_id,
        username: link.user&.username,
      },
      discord: {
        id: link.discord_user_id,
        username: link.discord_username,
      },
      linked_via: link.linked_via,
      linked_at: link.created_at,
    }
  end
end
