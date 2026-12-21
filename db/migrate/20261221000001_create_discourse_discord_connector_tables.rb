# frozen_string_literal: true

class CreateDiscourseDiscordConnectorTables < ActiveRecord::Migration[7.0]
  def change
    create_table :discourse_discord_connector_links do |t|
      t.integer :user_id, null: false
      t.string :discord_user_id, null: false
      t.string :discord_username, null: false
      t.string :linked_via, null: false, default: "discord"
      t.timestamps
    end

    add_index :discourse_discord_connector_links,
              :user_id,
              unique: true,
              name: "idx_ddc_links_user_id"
    add_index :discourse_discord_connector_links,
              :discord_user_id,
              unique: true,
              name: "idx_ddc_links_discord_user_id"
    add_index :discourse_discord_connector_links,
              :discord_username,
              name: "idx_ddc_links_discord_username"

    create_table :discourse_discord_connector_link_codes do |t|
      t.string :code, null: false
      t.string :origin, null: false
      t.integer :user_id
      t.string :discord_user_id
      t.string :discord_username
      t.datetime :expires_at, null: false
      t.datetime :consumed_at
      t.timestamps
    end

    add_index :discourse_discord_connector_link_codes,
              :code,
              unique: true,
              name: "idx_ddc_codes_code"
    add_index :discourse_discord_connector_link_codes,
              :expires_at,
              name: "idx_ddc_codes_expires_at"
  end
end
