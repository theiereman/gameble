class LibraryController < ApplicationController
  include PublicRead
  include CollectionGridLoading
  include SetBoardLoading
  include GoalSuggestionLoading
  include SetAlbumLoading
  include GoalControlLoading

  helper_method :goal_marks

  ALL_CARDS_FAN = 3
  FOLLOWED_SETS_SHOWN = 4

  LatestCompletion = Data.define(:card, :set_name)

  def show
    authorize :page, :play?
    @season = Catalog::PublishedSeason.call
    return if @season.nil?

    own_sets = browsable_own_sets(current_player)
    @custom_set_tiles, library_tiles = own_set_tiles(own_sets, owner: current_player, season: @season).partition { it.own_set.custom? }
    @steam_library_tile = library_tiles.first
    @sets_total = Catalog::SeasonSets.every_kind(season: @season).count + own_sets.size
    load_completed_sets(own_sets)
    load_goals
    @goal_slots = Game::Capacity.limit(current_player, :goal)
    @custom_set_slots = Game::Capacity.limit(current_player, :custom_set)
    load_followed_sets
    @custom_set_slot = Game::SlotOffer.call(:custom_set, limit: @custom_set_slots, used: @custom_set_tiles.size)
    load_unique_cards
    load_latest_cards
  end

  def in_progress
    authorize :page, :play?
    return redirect_to library_path unless turbo_frame_request?

    @goals = Game::GoalNeeds.targets(current_player)
    load_in_progress_preview(Catalog::PublishedSeason.call, owner: current_player, goals: @goals)
  end

  def sets
    authorize :page, :play?
    @season = Catalog::PublishedSeason.call
    return if @season.nil?

    load_set_browser(@season, owner: current_player, goals: goal_marks, page: page_param)
    respond_to do |format|
      format.html { load_unique_cards }
      format.turbo_stream
    end
  end

  def cards
    authorize :page, :show?
    @season = Catalog::PublishedSeason.call
    return if @season.nil?

    @grid = collection_grid(@season, params)
    load_grid(@grid)
    respond_to do |format|
      format.html do
        load_summary if current_player
        load_set_filter(@grid)
      end
      format.turbo_stream
    end
  end

  def set
    authorize :page, :play?
    @season = Catalog::PublishedSeason.call
    load_set_album(@season, owner: current_player, own: true)
    load_goal_control({ kind: @set.kind, key: @set.key }, targets: goal_marks.targets)
    load_unique_cards
  end

  private
    def load_goals
      @goals = goal_marks.needs
      @cards_to_order = Game::Market::CardsToOrder.call(current_player, @goals, locale: I18n.locale)
      @goal_suggestions = @goals.empty? ? goal_suggestions(current_player, season: @season) : []
    end

    def load_completed_sets(own_sets)
      completed = Game::SetsInProgress.call(current_player, season: @season).values.select(&:complete?)
      @sets_completed = completed.size + own_sets.count(&:complete?)
      @latest_completion = latest_completion(completed)
    end

    def latest_completion(completed)
      standing = completed.max_by { [ (it.completed_at || it.gained_at).to_r, it.set_id ] }
      return if standing.nil?

      card_season_id = Game::CompletingCard.call(current_player, set_id: standing.set_id)
      card = Catalog::CardViews.call([ card_season_id ], locale: I18n.locale)[card_season_id]
      set = Catalog::SetsById.call([ standing.set_id ])[standing.set_id]
      LatestCompletion.new(card:, set_name: SetLabel.for(set)) if card && set
    end

    def load_followed_sets
      @followed_set_count = Game::FollowedCustomSets.of(current_player).count
      @followed_sets = @followed_set_count.zero? ? [] : listed_set_tiles(Game::FollowedCustomSets.call(current_player, limit: FOLLOWED_SETS_SHOWN), season: @season)
    end

    def load_unique_cards
      @unique = Game::HeldGames.count(current_player)
      @season_cards = Catalog::CardCount.call(@season)
    end

    def load_latest_cards
      ids = Game::LatestGains.call(current_player, season: @season, limit: ALL_CARDS_FAN)
      @latest_cards = Catalog::CardViews.call(ids, locale: I18n.locale).values_at(*ids).compact
    end
end
