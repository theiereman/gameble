class DecksController < ApplicationController
  include DeckChanges

  limit_deck_changes only: :update
  throttle_player to: 60, only: %i[create destroy], path: -> { new_deck_path }, alert: "decks.throttled"

  def new
    authorize :deck, :new?, policy_class: DeckPolicy
    @room_left = Game::PlayerDecks.room_left?(current_player)
    @decks = DeckList.new(current_player, locale: I18n.locale)
  end

  def show
    deck = owned_deck(:show?)
    @editor = DeckEditor.new(current_player, deck:, locale: I18n.locale)
  end

  def create
    authorize :deck, :create?, policy_class: DeckPolicy
    result = Game::CreateDeck.new.call(player: current_player, recipe: params[:recipe].presence, copy: params[:copy].presence)
    return redirect_refused(Game::CreateDeck, result, new_deck_path) if result.failure?

    redirect_to deck_path(token: result.value!.token), status: :see_other
  end

  def update
    owned_deck(:update?)
    result = Game::RenameDeck.new.call(player: current_player, token: params[:token], name: params[:name])
    answer_change(result, Game::RenameDeck) { |deck| { name: deck.name } }
  end

  def destroy
    owned_deck(:destroy?)
    result = Game::DeleteDeck.new.call(player: current_player, token: params[:token])
    return redirect_refused(Game::DeleteDeck, result, new_deck_path) if result.failure?

    flash[:notice] = t("decks.deleted")
    flash[:deck_deleted] = true
    redirect_to duels_path, status: :see_other
  end
end
