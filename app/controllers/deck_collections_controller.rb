class DeckCollectionsController < ApplicationController
  def show
    authorize :deck, :collection?, policy_class: DeckPolicy
    return redirect_to(duels_path) unless turbo_frame_request? || request.format.turbo_stream?

    @editor = DeckEditor.new(current_player, deck: nil, locale: I18n.locale)
    @sort = DeckEditor::SORTS.include?(params[:sort]) ? params[:sort] : DeckEditor::SORTS.first
    @dir = DeckEditor::DIRECTIONS.include?(params[:dir]) ? params[:dir] : DeckEditor::DIRECTIONS.first
    @number = [ params[:page].to_i, 1 ].max
    @filters = DeckFilters.new(params)
    @page = @editor.page(@number, sort: @sort, dir: @dir, filters: @filters)
  end
end
