# frozen_string_literal: true

require "securerandom"

module DiscourseDiscordConnector
  # One-time linking codes: 8 characters from an unambiguous alphabet, shown as
  # "ABCD-EFGH" and accepted however the user types them ("abcd efgh" works).
  module Code
    ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    LENGTH = 8

    module_function

    def generate(length = LENGTH)
      Array
        .new(length) { ALPHABET[SecureRandom.random_number(ALPHABET.length)] }
        .join
    end

    def normalize(input)
      input.to_s.upcase.delete("^A-Z0-9")
    end

    def format(input)
      text = normalize(input)
      return text if text.length <= 4
      "#{text[0, 4]}-#{text[4..]}"
    end

    def valid_format?(input)
      normalized = normalize(input)
      normalized.length == LENGTH &&
        normalized.each_char.all? { |char| ALPHABET.include?(char) }
    end
  end
end
