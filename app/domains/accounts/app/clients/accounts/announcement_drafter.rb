require "anthropic"

module Accounts
  class AnnouncementDrafter
    MAX_TOKENS = 2_000
    TIMEOUT = 40

    SCHEMA = {
      type: "object", additionalProperties: false, required: %w[french english],
      properties: { french: { type: "string" }, english: { type: "string" } }
    }.freeze

    def self.draft(facts)
      return unless available?

      answer = ask(AnnouncementFacts.new(facts).to_json)
      return unless answer && answer.values_at("french", "english").all?(String)

      texts = { french: clean(answer["french"]), english: clean(answer["english"]) }
      return texts if texts.values.all? { ExceptionalCommunication.valid_text?(it) }

      Rails.logger.warn("Claude's announcement draft does not fit the text limit")
      nil
    rescue AnnouncementFacts::Rejected => error
      Rails.logger.warn("Claude was not asked for an announcement: #{error.message}")
      nil
    end

    def self.available?
      api_key.present?
    end

    def self.model
      Rails.configuration.x.anthropic.announcement_model
    end

    def self.ask(facts_json)
      message = client.messages.create(
        model:, max_tokens: MAX_TOKENS, output_config: { format_: { type: :json_schema, schema: SCHEMA } },
        system_: [ { type: :text, text: brief } ], messages: [ { role: :user, content: "Event facts:\n#{facts_json}" } ]
      )
      return unless message.stop_reason == :end_turn

      text = message.content.find { it.type == :text }&.text
      parsed = text && JSON.parse(text)
      parsed if parsed.is_a?(Hash)
    rescue Anthropic::Errors::Error, JSON::ParserError => error
      Rails.logger.warn("Claude could not draft the announcement: #{error.class}: #{error.message}")
      nil
    end

    def self.clean(text)
      ExceptionalCommunication.clean(text)
    end

    def self.client
      Anthropic::Client.new(api_key:, timeout: TIMEOUT, max_retries: 1)
    end

    def self.api_key
      Rails.configuration.x.anthropic.api_key
    end

    def self.brief
      <<~BRIEF
        You write announcements for Gameble, a free web trading card game where every card is a Steam game. Players belong to the Great Brotherhood of Gameblers (French: La Grande Confrérie des Gameblers), and the Brotherhood's Direction announces what happens in the game.
        You get the facts of one game event as JSON. Use only those facts, never invent a figure, a date or a feature, and never name a person: the facts hold no player data.
        Write one announcement in French and the same announcement in English, each at most #{ExceptionalCommunication::TEXT_LENGTH} characters, in plain text with no markdown, no emoji and no hashtag.
        The Direction's voice:
        - An exaggerated satire of corporate culture: institutional, falsely benevolent, professional language, management jargon and promises of prosperity. Every decision is presented as a benefit to members, even when it serves the Brotherhood.
        - Absurd but always serious: it never jokes on purpose and states the most ridiculous things with perfect professionalism. The humour comes from the gap between the Brotherhood's real interests and its official justifications.
        - It celebrates perseverance and merit, even when chance decides everything.
        - Short, readable, natural text. Subtle irony over explicit jokes. No long history, dialogue or characters, no mascot, no storyline.
        - In French always use "vous", never "tu". Never address a member by name, rank or form of address such as "Confrère" or "Capitaine", in either language.
        - Never name a real company; never use terms, slogans or elements from other games or fictional universes; never say that players are shareholders; never mention a tax or a fee.
        - The facts must stay clear: a member reading it learns what happened. Write each language natively, keeping the humour and the intent rather than translating word for word.
      BRIEF
    end

    private_class_method :ask, :clean, :client, :api_key, :brief
  end
end
