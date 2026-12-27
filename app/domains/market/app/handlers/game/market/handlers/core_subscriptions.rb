module Game
  module Market
    module Handlers
      # What the market does when the core's events happen. The event store subscribes each section right after the core
      # handler it follows, so the market's step runs after the core's within the same transaction.
      module CoreSubscriptions
        SECTIONS = {
          release: { ReleasePlayerMarket => [ Accounts::PlayerDeleted ] },
          unban: { RefreshWantedAfterUnban => [ Accounts::PlayerUnbanned ] },
          removal: { RefreshWantedAfterRemoval => RefreshWantedAfterRemoval::EVENTS },
          library: { EraseLibraryWanted => [ Accounts::SteamLibrarySyncChanged ] },
          season: { RebuildWantedAfterSeason => [ Catalog::SeasonPublished ] },
          goals: { DropReachedGoals => DropReachedGoals::EVENTS },
          achievements: { GrantAchievements => GrantAchievements::EVENTS },
          missions: { CompleteMissions => CompleteMissions::EVENTS },
          decks: { CreateGameDecks => CreateGameDecks::EVENTS },
          slots: { PaySlot => [ Game::SlotBought ] },
          sales: { SaleFeed => SaleFeed::EVENTS },
          metrics: { CountMarketEvents => CountMarketEvents::EVENTS }
        }.freeze

        def self.subscribe(event_store, section)
          SECTIONS.fetch(section).each { |handler, events| event_store.subscribe(handler, to: events) }
        end
      end
    end
  end
end
