# frozen_string_literal: true

require "discordrb"

module DiscourseDiscordConnector
  # Discord bot that runs inside the Discourse process (construction-kit style).
  # Slash commands: /link [code] /unlink /linkstatus
  class Bot
    class << self
      attr_reader :instance

      def start!
        return @instance if @instance
        bot = new
        bot.start!
        @instance = bot
      end

      def stop!
        @instance&.stop!
        @instance = nil
      end
    end

    ERROR_TEXT = {
      code_invalid: "That code is not valid. Check it and try again.",
      code_used: "That code has already been used. Get a fresh code.",
      code_expired: "That code has expired. Get a fresh code.",
      user_already_linked:
        "That forum account is already linked to a Discord account. Unlink it first.",
      discord_already_linked:
        "This Discord account is already linked to another forum account. Run `/unlink` first.",
      discord_mismatch: "That code belongs to a different Discord user.",
      discord_id_required: "Discord user id missing.",
      discord_username_required: "Discord username missing.",
      login_required: "You need to be logged in on the forum for that.",
      code_generation_failed: "Could not create a code just now. Try again in a moment.",
    }.freeze

    def initialize
      @client = Discordrb::Bot.new(token: SiteSetting.discourse_discord_connector_bot_token)
      register_commands
    end

    def start!
      Thread.new do
        begin
          @client.run
        rescue StandardError => e
          Rails.logger.error(
            "[discourse-discord-connector] bot stopped: #{e.class}: #{e.message}",
          )
        end
      end
    end

    def stop!
      @client.stop
    rescue StandardError
      nil
    end

    private

    def register_commands
      @client.register_application_command(
        :link,
        "Link your Discord account to the forum",
      ) do |cmd|
        cmd.string(
          :code,
          "Code from the forum. Leave empty to get a code to enter on the forum.",
          required: false,
        )
      end

      @client.application_command(:link) { |event| handle_link(event) }

      @client.register_application_command(
        :unlink,
        "Remove the link between this Discord account and the forum",
      )
      @client.application_command(:unlink) { |event| handle_unlink(event) }

      @client.register_application_command(
        :linkstatus,
        "Show which forum account is linked to this Discord account",
      )
      @client.application_command(:linkstatus) { |event| handle_status(event) }
    end

    def handle_link(event)
      discord_id, discord_name = identity(event)
      code = option(event, "code").to_s.strip

      if code.empty?
        record =
          Linker.issue_from_discord(
            discord_user_id: discord_id,
            discord_username: discord_name,
          )
        reply(
          event,
          "Your linking code is **#{Code.format(record.code)}**.\n" \
            "Enter it on the forum (it expires in #{ttl_label(record)}).",
        )
      else
        link =
          Linker.consume_from_discord(
            code: code,
            discord_user_id: discord_id,
            discord_username: discord_name,
          )
        reply(event, "Linked this Discord account to forum user **@#{link.user&.username}**.")
      end
    rescue Linker::Error => e
      reply(event, ERROR_TEXT.fetch(e.code, "Something went wrong: #{e.message}"))
    end

    def handle_unlink(event)
      discord_id, = identity(event)
      removed = Linker.unlink_discord!(discord_id).size
      reply(
        event,
        removed.positive? ? "Unlinked. This Discord account is no longer connected to the forum." :
          "This Discord account is not linked to any forum account.",
      )
    rescue Linker::Error => e
      reply(event, ERROR_TEXT.fetch(e.code, "Something went wrong: #{e.message}"))
    end

    def handle_status(event)
      discord_id, = identity(event)
      link = Linker.link_for_discord(discord_id)
      if link
        reply(event, "Linked to forum user **@#{link.user&.username}** since #{link.created_at.strftime("%Y-%m-%d")}.")
      else
        reply(event, "Not linked. Use `/link` to get a code, or `/link <code>` with a code from the forum.")
      end
    end

    def identity(event)
      user = event.user
      name =
        user.respond_to?(:username) ? user.username.to_s : user.name.to_s
      [user.id.to_s, name]
    end

    def option(event, key)
      options = event.options
      return options[key] if options.respond_to?(:key?) && options.key?(key)
      return options[key.to_sym] if options.respond_to?(:key?) && options.key?(key.to_sym)

      nil
    rescue StandardError
      nil
    end

    def reply(event, content)
      event.respond(content: content, ephemeral: true)
    rescue StandardError
      nil
    end

    def ttl_label(record)
      minutes = ((record.expires_at - Time.zone.now) / 60).round
      minutes <= 1 ? "1 minute" : "#{minutes} minutes"
    end
  end
end
