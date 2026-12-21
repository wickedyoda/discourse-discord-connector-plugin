# frozen_string_literal: true

require "minitest/autorun"
require_relative "../lib/discourse_discord_connector/code"

class DiscourseDiscordConnectorCodeTest < Minitest::Test
  Code = DiscourseDiscordConnector::Code

  def test_generate_length_and_alphabet
    200.times do
      code = Code.generate
      assert_equal 8, code.length
      code.each_char { |c| assert_includes Code::ALPHABET, c }
    end
  end

  def test_generated_codes_are_mostly_unique
    codes = Array.new(500) { Code.generate }
    assert codes.uniq.length > 495, "expected near-unique codes, got #{codes.uniq.length}/500"
  end

  def test_alphabet_avoids_ambiguous_characters
    %w[0 O 1 I].each { |c| refute_includes Code::ALPHABET, c }
  end

  def test_normalize_accepts_lowercase_and_separators
    assert_equal "ABCDEFGH", Code.normalize("abcd-efgh")
    assert_equal "ABCDEFGH", Code.normalize(" abcd efgh ")
    assert_equal "", Code.normalize("---")
    assert_equal "", Code.normalize(nil)
  end

  def test_format_dashes_after_four
    assert_equal "ABCD-EFGH", Code.format("abcdefgh")
    assert_equal "ABCD", Code.format("abcd")
  end

  def test_valid_format
    assert Code.valid_format?("ABCD-EFGH")
    assert Code.valid_format?("abcdefgh")
    refute Code.valid_format?("ABCD-EFG")   # too short
    refute Code.valid_format?("ABCD-EFGHJ") # too long
    refute Code.valid_format?("ABCD-EFG0")  # ambiguous 0 not in alphabet
    refute Code.valid_format?("ABCD-EFGI")  # ambiguous I not in alphabet
    refute Code.valid_format?("")
  end
end
