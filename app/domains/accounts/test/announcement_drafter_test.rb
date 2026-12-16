require "test_helper"
require "support/claude_writer_stubs"

# Claude drafts an announcement in both languages from the facts of a game event, and from nothing else.
class Accounts::AnnouncementDrafterTest < ActiveSupport::TestCase
  include ClaudeWriterStubs

  FACTS = { event: "season_published", season_number: 2, cards: 12_434, themes: [ "Roguelikes", "Cozy" ], record: { sets: 41, complete: true } }.freeze
  DRAFT = { "french" => "La Direction annonce la saison 2.", "english" => "The Direction announces season 2." }.freeze

  def draft(answer, facts = FACTS, **options)
    with_claude(answer, **options) { Accounts::AnnouncementDrafter.draft(facts) }
  end

  def with_claude(answer, **options)
    fake = FakeClaude.new(answer.is_a?(Hash) ? answer.to_json : answer, **options)
    stub_singleton(Accounts::AnnouncementDrafter, :client, -> { fake }) { yield fake }
  end

  setup { with_anthropic_key }

  test "a valid answer is the French and English drafts, cleaned" do
    texts = draft(DRAFT.merge("french" => "  La Direction  annonce\nla saison 2. "))

    assert_equal({ french: "La Direction annonce la saison 2.", english: "The Direction announces season 2." }, texts)
  end

  test "the request asks for the drafts as JSON from the facts alone, in the Brotherhood's voice" do
    with_claude(DRAFT) do |claude|
      Accounts::AnnouncementDrafter.draft(FACTS)
      request = claude.requests.sole

      assert_equal :json_schema, request.dig(:output_config, :format_, :type)
      assert_equal %w[french english], request.dig(:output_config, :format_, :schema, :required)
      assert_equal "Event facts:\n#{JSON.generate(FACTS.deep_stringify_keys)}", request[:messages].sole[:content]
      brief = request.dig(:system_, 0, :text)
      assert_match "Great Brotherhood of Gameblers", brief
      assert_match "never \"tu\"", brief
      assert_match "at most #{Accounts::ExceptionalCommunication::TEXT_LENGTH} characters", brief
    end
  end

  test "the model is Haiku unless the configuration names another" do
    settings_was = Rails.configuration.x.anthropic.to_h
    env_was = ENV.delete("ANTHROPIC_ANNOUNCEMENT_MODEL")
    load Rails.root.join("config/initializers/anthropic.rb")
    with_anthropic_key
    default = Rails.configuration.x.anthropic.announcement_model
    Rails.configuration.x.anthropic.announcement_model = "claude-opus-5-5"
    with_claude(DRAFT) do |claude|
      Accounts::AnnouncementDrafter.draft(FACTS)

      assert_equal "claude-haiku-5-5", default
      assert_equal [ "claude-opus-5-5" ], claude.requests.map { it[:model] }
    end
  ensure
    env_was ? ENV["ANTHROPIC_ANNOUNCEMENT_MODEL"] = env_was : ENV.delete("ANTHROPIC_ANNOUNCEMENT_MODEL")
    settings_was.each { |name, value| Rails.configuration.x.anthropic[name] = value }
  end

  test "nothing without a key, and the API is never called" do
    without_anthropic_key
    with_claude(DRAFT) do |claude|
      assert_nil Accounts::AnnouncementDrafter.draft(FACTS)
      assert_empty claude.requests
    end
  end

  test "nothing on a refusal, a cut answer, broken JSON, a wrong shape or an API error" do
    assert_nil draft(DRAFT, stop_reason: :refusal)
    assert_nil draft(DRAFT, stop_reason: :max_tokens)
    assert_nil draft("{\"french\":")
    assert_nil draft("[]")
    assert_nil draft({ "french" => "Bonjour" })
    assert_nil draft({ "french" => 3, "english" => "4" })
    error = Anthropic::Errors::APIConnectionError.new(url: URI("https://api.anthropic.com"))
    assert_nil draft(error)
  end

  test "nothing when a text is empty or longer than an exceptional communication allows" do
    limit = Accounts::ExceptionalCommunication::TEXT_LENGTH

    assert_nil draft(DRAFT.merge("english" => " "))
    assert_nil draft(DRAFT.merge("french" => "a" * (limit + 1)))
    assert_equal "a" * limit, draft(DRAFT.merge("french" => "a" * limit))[:french]
  end

  test "facts that point at a player are refused before anything is sent" do
    with_claude(DRAFT) do |claude|
      [
        { event: "record", player_name: "ana" },
        { event: "record", winner: "ana" },
        { event: "record", details: { steam_id: "x" } },
        { event: "record", contact: "ana@example.com" },
        { event: "record", handle: "@ana" },
        { event: "record", who: "01234567-89ab-cdef-0123-456789abcdef" },
        { event: "record", who: "76561198000000000" },
        { event: "record", who: "AbCdEfGhIjKlMnOpQrStUvWx" },
        { event: "record", at: Time.current },
        { event: "record", ratio: Float::NAN },
        { event: "record", nested: [ [ [ [ 1 ] ] ] ] },
        { event: "record", text: "caf\xE9".dup.force_encoding("UTF-8") },
        { event: "record", "Season Id" => 2 },
        {}
      ].each { assert_nil Accounts::AnnouncementDrafter.draft(it), it.inspect }

      assert_empty claude.requests
    end
  end

  test "keys naming a player, in any of the forbidden words, are rejected" do
    %w[players steamid username captain nickname handle].each do |word|
      assert_raises(Accounts::AnnouncementFacts::Rejected, word) { Accounts::AnnouncementFacts.new(word => 3) }
      assert_raises(Accounts::AnnouncementFacts::Rejected, word) { Accounts::AnnouncementFacts.new(top_of: { "squad_#{word}" => 3 }) }
    end
  end

  test "the facts reject over-deep, over-long and non-hash input" do
    assert_raises(Accounts::AnnouncementFacts::Rejected) { Accounts::AnnouncementFacts.new(a: { b: { c: { d: 1 } } }) }
    assert_raises(Accounts::AnnouncementFacts::Rejected) { Accounts::AnnouncementFacts.new(text: "a b " * 100) }
    assert_raises(Accounts::AnnouncementFacts::Rejected) { Accounts::AnnouncementFacts.new("facts") }
    assert_equal "squad_war_ended_in_victory", JSON.parse(Accounts::AnnouncementFacts.new(event: "squad_war_ended_in_victory").to_json)["event"]
    assert_equal "{\"cards\":3,\"themes\":[\"Cozy\"]}", Accounts::AnnouncementFacts.new(cards: 3, themes: [ " Cozy " ]).to_json
  end
end
