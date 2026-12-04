class DecksController < ApplicationController
  throttle_player to: 60, only: %i[create update destroy], path: -> { duels_path }, alert: "decks.throttled"

  def index
    authorize :deck, :index?, policy_class: DeckPolicy
    @decks = DeckList.new(current_player, locale: I18n.locale)
  end

  def new
    authorize :deck, :new?, policy_class: DeckPolicy
    return redirect_to(duels_path, alert: Game::SaveDeck.failure_message(:too_many_decks)) unless Game::PlayerDecks.room_left?(current_player)

    @editor = DeckEditor.new(current_player, deck: nil, locale: I18n.locale)
    render :show
  end

  def show
    @editor = DeckEditor.new(current_player, deck: owned_deck(:show?), locale: I18n.locale)
  end

  def create
    authorize :deck, :create?, policy_class: DeckPolicy
    save(nil)
  end

  def update
    save(owned_deck(:update?))
  end

  def destroy
    owned_deck(:destroy?)
    result = Game::DeleteDeck.new.call(player: current_player, token: params[:token])
    return redirect_refused(Game::DeleteDeck, result, duels_path) if result.failure?

    flash[:notice] = t("decks.deleted")
    flash[:deck_deleted] = true
    redirect_to duels_path, status: :see_other
  end

  private
    def owned_deck(query)
      deck = Game::DeckByToken.call(params[:token])
      raise ActiveRecord::RecordNotFound if deck.nil? && current_player

      authorize(deck || :deck, query, policy_class: DeckPolicy)
    end

    def save(deck)
      places = drafted_places
      result = places && Game::SaveDeck.new.call(player: current_player, token: deck&.token, name: params[:name], places:)
      return redirect_to(duels_path, notice: t("decks.saved"), status: :see_other) if result&.success?

      @editor = DeckEditor.new(current_player, deck:, locale: I18n.locale, name: params[:name].to_s, draft: places)
      @refusal = Game::SaveDeck.failure_message(result ? result.failure : :card_not_owned)
      render :show, status: :unprocessable_content
    end

    # The places as card-season ids, empty ones nil; nil when a ref names no edition.
    def drafted_places
      refs = params[:places].is_a?(Array) ? params[:places].map(&:to_s) : []
      ids = Game::Market::EntrustableCopies.resolve(refs.compact_blank)
      places = refs.map { it.empty? ? nil : ids[it] }
      places unless places.zip(refs).any? { |id, ref| id.nil? && ref.present? }
    end
end
