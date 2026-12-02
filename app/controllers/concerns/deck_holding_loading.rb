module DeckHoldingLoading
  extend ActiveSupport::Concern

  private
    def load_deck_holding
      @deck_tags = current_player ? Game::DeckTags.call(current_player) : {}
      @deck_views = Catalog::CardViews.call(@deck_tags.keys, locale: I18n.locale)
      @decks_by_ref = @deck_views.to_h { |id, view| [ Game::Market::EntrustableCopies.ref(view.id, view.season_number), @deck_tags.fetch(id) ] }
    end
end
