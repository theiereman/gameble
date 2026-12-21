class ArenaDecksController < ApplicationController
  throttle_player to: 60, only: %i[create update destroy], path: -> { duels_path }, alert: "decks.throttled"

  def index
    authorize :arena_deck, :index?, policy_class: ArenaDeckPolicy
    @decks = ArenaDeckList.new(current_player, locale: I18n.locale)
  end

  def new
    authorize :arena_deck, :new?, policy_class: ArenaDeckPolicy
    return redirect_to(duels_path, alert: Game::SaveArenaDeck.failure_message(:too_many_decks)) unless Game::SeasonDecks.room_left?(current_player)

    @editor = ArenaDeckEditor.new(current_player, deck: nil, locale: I18n.locale)
    render :edit
  end

  def edit
    @editor = ArenaDeckEditor.new(current_player, deck: owned_deck(:edit?), locale: I18n.locale)
  end

  def create
    authorize :arena_deck, :create?, policy_class: ArenaDeckPolicy
    save(nil)
  end

  def update
    save(owned_deck(:update?))
  end

  def destroy
    owned_deck(:destroy?)
    result = Game::DeleteArenaDeck.new.call(player: current_player, token: params[:token])
    return redirect_refused(Game::DeleteArenaDeck, result, duels_path) if result.failure?

    redirect_to duels_path, notice: t("arena_decks.deleted"), status: :see_other
  end

  private
    def owned_deck(query)
      deck = Game::SeasonDecks.find(current_player, params[:token]) if current_player
      raise ActiveRecord::RecordNotFound if deck.nil? && current_player

      authorize(deck || :arena_deck, query, policy_class: ArenaDeckPolicy)
    end

    def save(deck)
      card_ids = picked_card_ids
      result = Game::SaveArenaDeck.new.call(player: current_player, token: deck&.token, name: params[:name], card_ids:)
      return redirect_to(duels_path, notice: t("arena_decks.saved"), status: :see_other) if result.success?

      @editor = ArenaDeckEditor.new(current_player, deck:, locale: I18n.locale, name: params[:name].to_s, picked: card_ids)
      @refusal = Game::SaveArenaDeck.failure_message(result.failure)
      render :edit, status: :unprocessable_content
    end

    def picked_card_ids
      slugs = params[:cards].is_a?(Array) ? params[:cards].grep(String) : []
      ArenaDeckEditor.new(current_player, deck: nil, locale: I18n.locale).card_ids_of(slugs)
    end
end
