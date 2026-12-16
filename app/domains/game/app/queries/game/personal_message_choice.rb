require "zlib"

module Game
  # Picks the personal message of a window: a template whose mechanism the player has not seen for a week.
  module PersonalMessageChoice
    WINDOW = 1.day
    NO_REPEAT = 7.days

    Mechanism = Data.define(:situation, :register, :mechanism)

    def self.window_start(now)
      Time.at(now.to_i / WINDOW.to_i * WINDOW.to_i).utc
    end

    def self.call(player:, facts:, window_start:, locale:, seen: PersonalMessageHistory.call(player, from: window_start - NO_REPEAT, before: window_start))
      situation = PlayerSituation.call(facts) or return
      templates = PersonalTemplates.call(situation, facts, locale:, player:, now: window_start).sort_by { [ it.register, it.mechanism ] }
      return if templates.empty?

      fresh = templates.reject { seen.key?(mechanism_of(it)) }
      fresh.empty? ? templates.min_by { seen.fetch(mechanism_of(it)) } : fresh[seed(player, window_start, situation) % fresh.size]
    end

    def self.mechanism_of(template) = Mechanism.new(template.situation, template.register, template.mechanism)

    def self.seed(player, window_start, situation) = Zlib.crc32("#{player.id}:#{window_start.to_i}:#{situation}")

    private_class_method :mechanism_of, :seed
  end
end
