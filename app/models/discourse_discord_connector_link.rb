# frozen_string_literal: true

class DiscourseDiscordConnectorLink < ActiveRecord::Base
  self.table_name = "discourse_discord_connector_links"

  LINKED_VIA = %w[discourse discord].freeze

  belongs_to :user, class_name: "User"

  validates :user_id, presence: true, uniqueness: true
  validates :discord_user_id, presence: true, uniqueness: true
  validates :discord_username, presence: true
  validates :linked_via, inclusion: { in: LINKED_VIA }
end
