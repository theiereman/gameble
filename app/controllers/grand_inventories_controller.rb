class GrandInventoriesController < ApplicationController
  include PublicRead
  include GrandInventoryGrid
  include ListPages

  TABS = %w[inventory chart squads].freeze

  SetRow = Data.define(:set, :progress)

  def show
    authorize :page, :show?
    @week = Game::BrotherhoodWeek.call
    @tab = TABS.include?(params[:tab]) ? params[:tab] : TABS.first
    @season = Catalog::PublishedSeason.call
    return load_org_chart if @tab == "chart"
    return load_squad_board if @tab == "squads"
    return if @season.nil?

    @inventory = Game::GrandInventory.new(seasons: inventory_scope(params), season: @season)
    @filters = inventory_filters(@inventory, params)
    @friends = Game::FriendsOf.call(current_player).to_set(&:id)
    load_inventory_grid
    respond_to do |format|
      format.html do
        load_sets
        load_set_filter(@filters)
        load_pioneers
      end
      format.turbo_stream { load_supporters }
    end
  end

  def sets
    authorize :page, :show?
    @inventory = Game::GrandInventory.new(seasons: inventory_scope(params), season: Catalog::PublishedSeason.call)
    @sets_query = SetSearch.clean(params[:q])
    respond_to do |format|
      format.turbo_stream { load_set_rows(params[:page]) }
      format.html { load_set_rows(1) }
    end
  end

  private
    def load_org_chart
      @org_chart = Game::OrgChart.call(current_player)
      @place = Game::OrgChart.place(current_player)
    end

    def load_squad_board
      @squad_board = Game::Squads::Leaderboard.call(current_player)
    end

    def load_inventory_grid
      @query = grid_query(params)
      @states = inventory_states(params)
      @states_asked = grid_list(params, :state).any?
      @context = inventory_context(@inventory, params)
      @pagy, page = pagy(:offset, inventory_cards(@inventory, @filters, params), limit: GRID_SIZE, page: page_param)
      tiles = page.pluck(:id, :card_id)
      views = Catalog::CardViews.call(tiles.map(&:first), locale: I18n.locale)
      pioneers = @inventory.pioneers_of(tiles.map(&:last))
      @slots = tiles.filter_map { |id, card_id| [ views[id], pioneers[card_id] ] if views.key?(id) }
    end

    def load_supporters(*players)
      @supporters = Game::SupporterStatus.for_players(@slots.map { |_card, discovery| discovery&.player } + players)
    end

    def load_pioneers
      @pioneers = Game::PioneerBoard.board(helpers.grand_inventory_pioneer_period(@inventory), viewer: nil)
      players = @pioneers.rows.map(&:player)
      @pioneer_crests = Game::Squads::CrestsOf.for(players, viewer: current_player)
      @pioneer_titles = Game::WornTitle.held_titles(players)
      load_supporters(*players)
    end

    def load_sets
      progresses = @inventory.set_progresses
      sets = Catalog::SetsById.call(progresses.map(&:set_id))
      rows = progresses.filter_map { SetRow.new(set: sets[it.set_id], progress: it) if sets.key?(it.set_id) }
      complete, open = rows.partition { it.progress.complete? }
      @complete_sets = complete.sort_by { [ -it.progress.completed_at.to_r, it.set.id ] }
      @closest_sets = open.sort_by { [ it.progress.missing, -it.progress.found.fdiv(it.progress.total), it.set.id ] }
    end

    def load_set_rows(page)
      load_sets
      @complete_sets, @closest_sets = [ @complete_sets, @closest_sets ].map { matching_sets(it) }
      @sets_pagy, rows = list_page(@complete_sets + @closest_sets, page)
      @complete_rows, @closest_rows = rows.partition { it.progress.complete? }
    end

    def matching_sets(rows)
      return rows if @sets_query.blank?
      needle = SetSearch.normalize(@sets_query)
      rows.select { SetSearch.normalize(SetLabel.for(it.set)).include?(needle) }
    end
end
