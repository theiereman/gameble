module Catalog
  module Relations
    def self.cards = Card.all
    def self.card_texts = CardText.all
    def self.card_seasons = CardSeason.all
    def self.seasons = Season.all
    def self.sets = Set.all
    def self.set_memberships = SetMembership.all
    def self.set_tiers = SetTier.all
  end
end
