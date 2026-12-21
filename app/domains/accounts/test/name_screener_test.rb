require "test_helper"
require "support/claude_writer_stubs"

# Claude's verdict on a squad name: only the exact words ok and suspicious count, everything else is no verdict.
class Accounts::NameScreenerTest < ActiveSupport::TestCase
  include ClaudeWriterStubs

  test "ok and suspicious are the only verdicts, and the name reaches Claude as quoted data" do
    with_name_screening("ok") do |claude|
      assert_equal :ok, Accounts::NameScreener.screen("Les Veilleurs")
      request = claude.requests.sole
      assert_equal Accounts::NameScreener::MODEL, request[:model]
      assert_equal "\"Les Veilleurs\"", request[:messages].sole[:content]
    end
    with_name_screening("suspicious\n") { assert_equal :suspicious, Accounts::NameScreener.screen("x") }
  end

  test "any other answer is no verdict" do
    [ "Ok, fine.", "OK", "", "I cannot say" ].each do |answer|
      with_name_screening(answer) { assert_nil Accounts::NameScreener.screen("Les Veilleurs"), answer.inspect }
    end
    with_name_screening("ok", stop_reason: :max_tokens) { assert_nil Accounts::NameScreener.screen("Les Veilleurs") }
  end

  test "an API failure, a timeout or a missing key is no verdict" do
    with_name_screening(Anthropic::Errors::APITimeoutError.new(url: URI("https://api.anthropic.com"))) { assert_nil Accounts::NameScreener.screen("Les Veilleurs") }
    with_name_screening("ok") do |claude|
      without_anthropic_key
      assert_nil Accounts::NameScreener.screen("Les Veilleurs")
      assert_empty claude.requests
    end
  end

  test "the operation fails when there is no verdict" do
    with_name_screening("suspicious") { assert_equal :suspicious, Accounts::ScreenName.new.call(name: "x").value! }
    with_name_screening("maybe") { assert_equal :screening_unavailable, Accounts::ScreenName.new.call(name: "x").failure }
  end
end
