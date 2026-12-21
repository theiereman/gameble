module Catalog
  class CardSeason < ApplicationRecord
    self.table_name = "catalog_card_seasons"
    SEASON_DATA = %w[prestige_score prestige_score_version rating review_count rarity number main_theme duel_attack duel_defence].freeze
    REVIEW_COUNTS = 1..2_147_483_647

    attr_readonly :card_id, :season_id

    belongs_to :card, class_name: "Catalog::Card", inverse_of: :card_seasons
    belongs_to :season, class_name: "Catalog::Season", inverse_of: :card_seasons
    has_many :set_memberships, class_name: "Catalog::SetMembership", inverse_of: :card_season, dependent: nil

    enum :rarity, Rarity::TIERS.invert, prefix: true, validate: { allow_nil: true }

    scope :facts, -> { select(:id, :card_id, :season_id, :rarity, :number) }
    scope :rated, -> { where.not(rarity: nil) }
    scope :of_cards, ->(card_ids) { where(card_id: card_ids) }
    scope :with_season_number, -> { joins(:season).select("catalog_seasons.number AS season_number") }
    scope :of_published_seasons, -> { joins(:season).where(catalog_seasons: { status: "published" }) }
    scope :left_joined_by_card, ->(sql, as:) { joins("LEFT JOIN (#{sql}) #{as} ON #{as}.card_id = #{table_name}.card_id") }
    scope :with_slug, -> { joins(:card).select("catalog_cards.slug AS slug") }
    scope :of_slugs, ->(slugs) { joins(:card).where(catalog_cards: { slug: slugs }) }
    scope :of_season_numbers, ->(numbers) { joins(:season).where(catalog_seasons: { number: numbers }) }
    scope :matching_text, lambda { |locale, text|
      key = SearchKey.of(text)
      next none if key.empty?

      where(card_id: CardText.in_locale(locale).naming(key).select(:card_id))
        .or(where(card_id: Card.published_by(key).select(:id)))
    }
    scope :of_season, ->(season_id) { where(season_id:) }

    validates :prestige_score, numericality: true
    validates :rating, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
    validates :number, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :review_count, numericality: { only_integer: true, in: REVIEW_COUNTS }, allow_nil: true
    validate :season_data_frozen_once_published
    before_destroy :refuse_destroy_once_published

    def self.write_duel_values(values, now)
      values.group_by { |_id, pair| pair }.each do |(duel_attack, duel_defence), rows|
        where(id: rows.map(&:first)).update_all(duel_attack:, duel_defence:, updated_at: now)
      end
    end

    private

    def season_data_frozen_once_published
      return unless season&.published? && (new_record? || (changed & SEASON_DATA).any?)

      errors.add(:base, :frozen_once_published)
    end

    def refuse_destroy_once_published
      return unless season&.published?

      errors.add(:base, :frozen_once_published)
      throw :abort
    end
  end
end
