# frozen_string_literal: true

class DiscourseDiscordConnectorLinkCode < ActiveRecord::Base
  self.table_name = "discourse_discord_connector_link_codes"

  # "discourse": created by a logged-in forum user, consumed in Discord.
  # "discord":   created by the Discord bot for a Discord user, consumed on the forum.
  ORIGINS = %w[discourse discord].freeze

  validates :code, presence: true, uniqueness: true
  validates :origin, inclusion: { in: ORIGINS }
  validates :expires_at, presence: true
  validates :user_id, presence: true, if: -> { origin == "discourse" }
  validates :discord_user_id, presence: true, if: -> { origin == "discord" }
  validates :discord_username, presence: true, if: -> { origin == "discord" }

  scope :unconsumed, -> { where(consumed_at: nil) }
  scope :unexpired, -> { where("expires_at > ?", Time.zone.now) }

  def consumed?
    consumed_at.present?
  end

  def expired?
    expires_at <= Time.zone.now
  end

  def usable?
    !consumed? && !expired?
  end
end
