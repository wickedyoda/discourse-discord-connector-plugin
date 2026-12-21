# frozen_string_literal: true

module DiscourseDiscordConnector
  # All account-linking rules live here: issuing codes (from either side),
  # consuming them, unlink, lookup. Controllers and the bot both call this.
  class Linker
    class Error < StandardError
      STATUS = {
        code_invalid: 404,
        code_used: 410,
        code_expired: 410,
        discord_id_required: 400,
        discord_username_required: 400,
        login_required: 403,
        user_already_linked: 409,
        discord_already_linked: 409,
        discord_mismatch: 422,
        code_generation_failed: 503,
      }.freeze

      attr_reader :code

      def initialize(code, message = nil)
        @code = code
        super(message || code.to_s.tr("_", " "))
      end

      def http_status
        STATUS.fetch(code, 422)
      end
    end

    class << self
      def ttl
        minutes = SiteSetting.discourse_discord_connector_code_ttl_minutes.to_i
        (minutes.positive? ? minutes : 10).minutes
      end

      # Forum -> Discord: a logged-in forum user gets a code to type in Discord.
      def issue_from_discourse(user)
        raise Error.new(:login_required) if user.nil?

        DiscourseDiscordConnectorLinkCode.create!(
          code: unique_code,
          origin: "discourse",
          user_id: user.id,
          expires_at: Time.zone.now + ttl,
        )
      end

      # Discord -> forum: the bot gives a Discord user a code to type on the forum.
      def issue_from_discord(discord_user_id:, discord_username:)
        id = discord_user_id.to_s.strip
        name = discord_username.to_s.strip
        raise Error.new(:discord_id_required) if id.empty?
        raise Error.new(:discord_username_required) if name.empty?

        DiscourseDiscordConnectorLinkCode.create!(
          code: unique_code,
          origin: "discord",
          discord_user_id: id,
          discord_username: name,
          expires_at: Time.zone.now + ttl,
        )
      end

      def consume_from_discourse(user:, code:)
        consume!(code: code, user: user)
      end

      def consume_from_discord(code:, discord_user_id:, discord_username:)
        consume!(code: code, discord_user_id: discord_user_id, discord_username: discord_username)
      end

      def consume!(code:, user: nil, discord_user_id: nil, discord_username: nil)
        record = find_code(code)
        assert_usable(record)

        if record.origin == "discourse"
          d_id = discord_user_id.to_s.strip
          d_name = discord_username.to_s.strip
          raise Error.new(:discord_id_required) if d_id.empty?
          raise Error.new(:discord_username_required) if d_name.empty?

          target_user = User.find_by(id: record.user_id)
          raise Error.new(:code_invalid) if target_user.nil?
        else
          raise Error.new(:login_required) if user.nil?

          target_user = user
          d_id = record.discord_user_id.to_s
          d_name = record.discord_username.to_s
          if discord_user_id.present? && discord_user_id.to_s != d_id
            raise Error.new(:discord_mismatch)
          end
        end

        if DiscourseDiscordConnectorLink.exists?(user_id: target_user.id)
          raise Error.new(:user_already_linked)
        end
        if DiscourseDiscordConnectorLink.exists?(discord_user_id: d_id)
          raise Error.new(:discord_already_linked)
        end

        link = nil
        ActiveRecord::Base.transaction do
          claimed =
            DiscourseDiscordConnectorLinkCode
              .where(id: record.id, consumed_at: nil)
              .update_all(consumed_at: Time.zone.now)
          raise Error.new(:code_used) if claimed.zero?

          link =
            DiscourseDiscordConnectorLink.create!(
              user_id: target_user.id,
              discord_user_id: d_id,
              discord_username: d_name,
              linked_via: record.origin,
            )
        end
        link
      rescue ActiveRecord::RecordNotUnique
        raise Error.new(:user_already_linked)
      end

      def unlink_user!(user)
        DiscourseDiscordConnectorLink.where(user_id: user.id).destroy_all
      end

      def unlink_discord!(discord_user_id)
        id = discord_user_id.to_s.strip
        raise Error.new(:discord_id_required) if id.empty?

        DiscourseDiscordConnectorLink.where(discord_user_id: id).destroy_all
      end

      def link_for_user(user)
        DiscourseDiscordConnectorLink.find_by(user_id: user.id)
      end

      def link_for_discord(discord_user_id)
        id = discord_user_id.to_s.strip
        return nil if id.empty?

        DiscourseDiscordConnectorLink.find_by(discord_user_id: id)
      end

      private

      def find_code(code)
        normalized = Code.normalize(code)
        raise Error.new(:code_invalid) if normalized.empty?

        record = DiscourseDiscordConnectorLinkCode.find_by(code: normalized)
        raise Error.new(:code_invalid) if record.nil?

        record
      end

      def assert_usable(record)
        raise Error.new(:code_used) if record.consumed?
        raise Error.new(:code_expired) if record.expired?
      end

      def unique_code
        10.times do
          candidate = Code.generate
          return candidate unless DiscourseDiscordConnectorLinkCode.exists?(code: candidate)
        end
        raise Error.new(:code_generation_failed)
      end
    end
  end
end
