require "zlib"

module Game
  module PersonalTemplates
    REGISTERS = %i[direction family].freeze
    SLOTS = %i[capsules serie chattometre rang absence carte agent capsules_precedentes jours].freeze
    MAX_SLOTS = 2
    MAX_WORDS = 28
    AGENT_NUMBERS = 1000..9999
    KEY_PREFIX = "communications.personal".freeze
    SLOT_PATTERN = /%\{(\w+)\}/

    Template = Data.define(:situation, :register, :mechanism, :text)

    def self.call(situation, facts, locale:, player: nil, now: Time.current)
      return [] unless facts

      slots = slots_of(facts, locale:, player:, now:)
      REGISTERS.flat_map do |register|
        library(situation, register, locale:).filter_map do |mechanism, raw|
          needed = slots_in(raw)
          next unless needed.all? { slots[it] }

          Template.new(situation:, register:, mechanism:, text: raw.gsub(SLOT_PATTERN) { slots.fetch($1.to_sym) })
        end
      end
    end

    def self.library(situation, register, locale:)
      entries = I18n.t("#{KEY_PREFIX}.templates.#{situation}.#{register}", locale:, default: {})
      entries.is_a?(Hash) ? entries.transform_keys(&:to_s) : {}
    end

    def self.known?(situation, register, mechanism)
      PlayerSituation::PRECEDENCE.include?(situation) && REGISTERS.include?(register) &&
        I18n.available_locales.any? { library(situation, register, locale: it).key?(mechanism) }
    end

    def self.slots_in(text) = text.scan(SLOT_PATTERN).flatten.uniq.map(&:to_sym)

    def self.violations(text)
      slots = slots_in(text)
      [ (:digit if text.match?(/\d/)),
        (:unknown_slot unless (slots - SLOTS).empty?),
        (:too_many_slots if slots.size > MAX_SLOTS),
        (:too_long if text.split.size > MAX_WORDS) ].compact
    end

    def self.slots_of(facts, locale:, player:, now:)
      translate = ->(key, **values) { I18n.t("#{KEY_PREFIX}.slots.#{key}", locale:, **values) }
      streak = facts.broken_streak || facts.daily_bonus_streak
      {
        capsules: translate.(:capsules, count: facts.capsules_this_week),
        capsules_precedentes: translate.(:capsules, count: facts.capsules_last_week),
        serie: (translate.(:days, count: streak) if streak.positive?),
        jours: translate.(:days, count: facts.account_age_days),
        absence: (translate.(:days, count: facts.days_since_last_seen) if facts.days_since_last_seen),
        chattometre: (signed(facts.index) if facts.index),
        rang: (translate.(:rank, count: facts.rank, ordinal: ordinal(facts.rank, locale:), total: facts.ranked_count) if facts.rank && facts.ranked_count),
        carte: facts.very_rare_card&.title,
        agent: (translate.(:agent, number: agent_number(player, now)) if player)
      }
    end

    def self.ordinal(number, locale:)
      category = if number % 10 == 1 && number % 100 != 11 then :one
      elsif number % 10 == 2 && number % 100 != 12 then :two
      elsif number % 10 == 3 && number % 100 != 13 then :few
      else :other
      end
      I18n.t("#{KEY_PREFIX}.slots.ordinals.#{category}", locale:, rank: number)
    end

    def self.signed(number) = number.positive? ? "+#{number}" : number.to_s

    def self.agent_number(player, now)
      AGENT_NUMBERS.begin + (Zlib.crc32("#{player.id}:#{WeeklyGoal.week_start(now)}") % AGENT_NUMBERS.size)
    end

    private_class_method :slots_of, :ordinal, :signed, :agent_number
  end
end
