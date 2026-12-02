class DeckPlacesController < ApplicationController
  include DeckChanges

  limit_deck_changes only: %i[swap move]

  def swap
    owned_deck(:update?)
    card_season_id = nil
    if params[:ref].present?
      ref = params[:ref].to_s
      card_season_id = Game::Market::EntrustableCopies.resolve([ ref ])[ref]
      return refuse_change(:card_not_owned, Game::SwapDeckCard.failure_message(:card_not_owned)) if card_season_id.nil?
    end

    result = Game::SwapDeckCard.new.call(player: current_player, token: params[:token], slot: params[:slot].to_i, card_season_id:)
    answer_change(result, Game::SwapDeckCard) { places_answer(it) }
  end

  def move
    owned_deck(:update?)
    result = Game::MoveDeckCard.new.call(player: current_player, token: params[:token], from: params[:from].to_i, to: params[:to].to_i)
    answer_change(result, Game::MoveDeckCard) { places_answer(it) }
  end

  private
    def places_answer(places)
      views = Catalog::CardViews.call(places.compact, locale: I18n.locale)
      { places: places.map { |id| id && Game::Market::EntrustableCopies.ref(views[id].id, views[id].season_number) } }
    end
end
