module Game
  module Market
    module Handlers
      module CompleteMissions
        ENTRUSTERS = {
          Game::Market::CardsEntrusted => ->(data) { data.fetch(:player_id) },
          Game::Market::WantedChoicesApplied => ->(data) { data.fetch(:seller_id) if data.fetch(:entrusted).any? }
        }.freeze
        OPENED_LISTINGS = {
          Game::Market::CardListed => ->(data) { [ data.fetch(:listing_id) ] },
          Game::Market::WantedChoicesApplied => ->(data) { data.fetch(:listing_ids) }
        }.freeze
        EVENTS = (ENTRUSTERS.keys | OPENED_LISTINGS.keys).freeze

        def self.call(event)
          ENTRUSTERS[event.class]&.then { entrusted(it.call(event.data)) }
          OPENED_LISTINGS[event.class]&.then { opened(it.call(event.data)) }
        end

        def self.entrusted(player_id)
          at = LedgerEntry.where(player_id:).where.not(copies: nil).maximum(:created_at) if player_id
          Game::Missions::ScheduleCompletions.call(player_id, :cards_entrusted, at) if at
        end

        def self.opened(listing_ids)
          Listing.where(id: listing_ids).where.not(seller_id: nil).group(:seller_id).minimum(:created_at).each do |seller_id, at|
            Game::Missions::ScheduleCompletions.call(seller_id, :sale_opened, at)
          end
        end
        private_class_method :entrusted, :opened
      end
    end
  end
end
