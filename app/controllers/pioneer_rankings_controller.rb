class PioneerRankingsController < ApplicationController
  include PublicRead
  include Pagy::Method

  MAX_PAGE = 10_000
  SCOPES = { "current" => :current, "week" => :week }.freeze
  RESULTS_FRAME = "pioneer-ranking-results"

  def show
    authorize :page, :show?
    @scope = SCOPES.fetch(params[:seasons].to_s, :all)
    @period = Game::PioneerBoard.period_for(@scope)
    @query = params[:q].to_s.strip.first(Accounts::PersonaName::LENGTH)
    now = Time.current
    @pagy, standings = pagy(:offset, Game::PioneerBoard.ranked(@period, now:, named: @query), limit: Game::PioneerBoard::PAGE_SIZE,
      page: params[:page].to_s.to_i.clamp(1, MAX_PAGE))
    @rows = Game::PioneerBoard.rows(standings.to_a)
    players = @rows.map(&:player)
    @supporters = Game::SupporterStatus.for_players(players)
    @crests = Game::Squads::CrestsOf.for(players, viewer: current_player)
    @titles = Game::WornTitle.held_titles(players)
    @friends = Game::FriendsOf.call(current_player).to_set(&:id)
    respond_to do |format|
      format.html { load_place(now) unless turbo_frame_request_id == RESULTS_FRAME }
      format.turbo_stream
    end
  end

  private
    def load_place(now)
      @place = Game::PioneerBoard.place(current_player, @period, now:) if current_player
      @standing = Game::PioneerBoard.standing(@place, @period, now:) if @place
    end
end
