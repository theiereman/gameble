class DeckCollectionsController < ApplicationController
  def show
    deck = Game::DeckByToken.call(params[:token])
    raise ActiveRecord::RecordNotFound unless deck

    authorize deck, :collection?, policy_class: DeckPolicy
    return redirect_to(deck_path(token: deck.token)) unless turbo_frame_request?

    @editor = DeckEditor.new(current_player, deck:, locale: I18n.locale, rarities: listed(:rarity), genres: listed(:genre),
      query: params[:q].to_s.strip.first(Catalog::CollectionGrid::MAX_QUERY))
    @sort = DeckEditor::SORTS.include?(params[:sort]) ? params[:sort] : DeckEditor::SORTS.first
    @dir = DeckEditor::DIRECTIONS.include?(params[:dir]) ? params[:dir] : DeckEditor::DIRECTIONS.first
    @number = [ params[:page].to_i, 1 ].max
    @page = @editor.page(@number, sort: @sort, dir: @dir)
  end

  private
    def listed(key) = Array.wrap(params[key]).grep(String)
end
