class CardsController < ApplicationController
  include PublicRead
  include CardDetailLoading
  include CollectionGridLoading
  include GrandInventoryGrid
  include CustomSetFaces

  Browse = Data.define(:position, :total, :previous, :next, :back)
  PioneerLine = Data.define(:discovered_on, :player)
  Showcase = Data.define(:action, :season_number, :another_edition)

  def show
    authorize :page, :show?
    load_card_detail
    @public = current_player.nil? && !turbo_frame_request?
    return show_public_page if @public

    @browse = browse
    return open_over_its_screen unless turbo_frame_request?

    load_window
  end

  private
    def browse
      pack_browse || grid_browse || inventory_browse || trade_browse || custom_set_browse || named_set_browse ||
        profile_browse || me_browse || set_browse(@detail.sets.first)
    end

    def show_public_page
      @live_strip = LiveStream.strip_items
      @share_image_token = share_image_token
      @pioneer = pioneer_line
      @price = Game::Market::EditionPrices.call([ @detail.card_season_id ], state: market_state)[@detail.card_season_id]
    end

    def open_over_its_screen
      flash.keep
      flash[:card_window] = request.fullpath
      redirect_to @browse&.back || home_path
    end

    def load_window
      @editions = Game::HeldEditions.call(current_player, card_id: @detail.card_id)
      @copies = @editions.sum(&:last).nonzero?
      @reserved = Game::ReservedCopies.call(current_player, card_ids: [ @detail.card_id ])[@detail.card_id] if @copies
      @share_url = share_url
      share_image_token
      @goals = goal_marks.goals_for(@detail.card_id)
      @showcase = showcase_state
      market = market_state
      @orderable = market.open? && @copies.nil? && Game::Market::SoldRarities.of_cards([ @detail.card_id ]).any?
      @entrustment = Game::Market::CardEntrustment.call(current_player, card_id: @detail.card_id, state: market)
      @wanted = Game::Market::WantedCopies.call(current_player, card_id: @detail.card_id) if @entrustment&.free&.positive?
      @trade_holders = trade_holders unless @copies
      @pioneer = pioneer_line
      load_prices(market)
      load_edition_sales
      @set_url = set_url
    end

    def share_image_token
      CardShareImage.current_token(card_season_id: @detail.card_season_id, view: @detail.view, locale: I18n.locale)
    end

    def load_edition_sales
      return if @price.nil? || @price.no_sale?

      charts = Game::Market::ChartPublications.for(current_player)
      if charts.staff_only?(:edition_sales)
        @edition_sales = Game::Market::EditionSales.call(@detail.card_season_id)
      elsif charts.visible?(:edition_sales)
        resolver = ChartVersions::EditionSales.of(slug: @detail.view.id, season_number: @detail.view.season_number)
        @edition_sales_src = chart_fragment_path(kind: "edition_sales", version: resolver.version) if resolver
      end
    end

    def load_prices(market)
      ids = market.first_opened? ? Catalog::PublishedCardSeasonIds.call(@editions.map { [ @detail.view.id, it.second ] }) : {}
      prices = Game::Market::EditionPrices.call([ @detail.card_season_id, *ids.values ], state: market)
      @price = prices[@detail.card_season_id]
      @edition_prices = ids.to_h { |(_slug, season_number), id| [ season_number, prices[id] ] }
    end

    def trade_holders
      Game::FriendsHolding.call(current_player, card_id: @detail.card_id, card_season_id: @detail.card_season_id)
    end

    def pioneer_line
      pioneer = Game::PioneerOf.call(@detail.card_season_id)
      return if pioneer.nil?

      PioneerLine.new(discovered_on: pioneer.discovered_at.in_time_zone.to_date, player: pioneer.player)
    end

    def share_url
      helpers.card_public_url(@detail.view)
    end

    def set_url
      owner = album_owner unless current_player && params.key?(:custom_set) && !author_cards?
      return ->(set) { brother_set_path(owner.token, kind: set.kind, key: set.key) } if owner

      ->(set) { library_set_path(kind: set.kind, key: set.key) } if current_player
    end

    def pack_browse
      pack = Game::OpenedPackByToken.call(current_player, params[:pack])
      return if pack.nil?

      ids = pack.card_season_ids
      index = pack_index(ids, params[:slot])
      return if index.nil?

      back = booster_path(pack: pack.token)
      neighbours(ids, index, back:) { |at| { pack: pack.token, slot: at + 1 } }
    end

    def trade_browse
      token = params[:trade]
      return unless current_player && token.is_a?(String) && Game::TradesOf.find(current_player, token)

      back = trade_path(token:)
      Browse.new(position: 1, total: 1, previous: nil, next: nil, back:)
    end

    def custom_set_browse
      token = params[:custom_set]
      return unless token.is_a?(String)

      shared = params.key?(:brother)
      owner = shared ? album_owner : current_player
      viewer = author_cards? ? owner : current_player || owner
      custom_set = shared ? (Game::SharedCustomSets.seen_by(viewer, owner, token) if owner) : Game::CustomSetStandings.call(owner, tokens: [ token ]).first
      return if custom_set.nil?

      editions = Game::HeldGames.editions(viewer, card_ids: custom_set.card_ids, season: Catalog::PublishedSeason.call)
      members = custom_set_members(custom_set.card_ids, editions)
      index = members.index { |_card_season_id, card_id| card_id == @detail.card_id }
      return if index.nil?

      brother = owner.token if shared
      back = custom_set_album_path(custom_set.token, index, brother:)
      neighbours(custom_set_shown_ids(members, editions), index, back:) { { custom_set: custom_set.token, brother:, cards_of: ("author" if author_cards?) }.compact }
    end

    def author_cards? = params.key?(:brother) && params[:cards_of] == "author"

    def custom_set_album_path(token, index, brother:)
      page = (index / SetAlbumLoading::ALBUM_SIZE) + 1
      page = nil if page == 1
      brother ? helpers.shared_custom_set_path(brother, token, author_cards: author_cards?, page:) : custom_set_path(token:, page:)
    end

    def pack_index(ids, slot)
      asked = slot.to_s.to_i - 1
      return asked if asked >= 0 && ids[asked] == @detail.card_season_id

      ids.index(@detail.card_season_id)
    end

    def grid_browse
      source = params[:grid]
      return unless source.is_a?(ActionController::Parameters)

      if source[:brother].present?
        @grid_owner = visible_player(source[:brother])
        return if @grid_owner.nil?
      end

      grid = collection_grid(Catalog::PublishedSeason.call, source)
      seen = grid_seen(source) unless grid_another?
      place = OrderedPlace.of(grid_cards(grid, grid_states_asked(source), seen_up_to: seen, price: grid_price(source)), @detail.card_season_id)
      return if place.nil?

      context = grid_context(source, seen:)
      back = grid_page_path(context, ((place.position - 1) / GRID_SIZE) + 1)
      browse_around(place, back:) { { grid: context } }
    end

    def inventory_browse
      source = params[:inventory]
      return unless source.is_a?(ActionController::Parameters)

      inventory = Game::GrandInventory.new(seasons: inventory_scope(source))
      return if inventory.season.nil?

      place = OrderedPlace.of(inventory_cards(inventory, inventory_filters(inventory, source), source), @detail.card_season_id)
      return if place.nil?

      context = inventory_context(inventory, source)
      page = ((place.position - 1) / GRID_SIZE) + 1
      back = grand_inventory_path(**context, page: (page if page > 1))
      browse_around(place, back:) { { inventory: context } }
    end

    def grid_page_path(context, page)
      query = { **context.except(:seen, :brother), page: (page if page > 1) }.compact_blank
      grid_another? ? brother_collection_path(grid_owner.token, query) : library_cards_path(query)
    end

    def grid_owner
      @grid_owner || current_player
    end

    def grid_another?
      @grid_owner.present?
    end

    def named_set_browse
      kind = params[:set_kind]
      key = params[:set_key]
      return unless kind.is_a?(String) && key.is_a?(String) && Catalog::SetKind::ALL.include?(kind)

      set = @detail.sets.find { it.kind == kind && it.key == key }
      params[:from] == "inventory" ? inventory_set_browse(set) : set_browse(set, owner: album_owner)
    end

    def inventory_set_browse(set)
      seasons = "current" if params[:seasons] == "current"
      browse = set_browse(set, scope: { from: "inventory", seasons: })
      return if browse.nil?

      page = ((browse.position - 1) / SetAlbumLoading::ALBUM_SIZE) + 1
      path = brotherhood_set_path(kind: set.kind, key: set.key, seasons:, page: (page if page > 1))
      browse.with(back: path)
    end

    def album_owner
      return @album_owner if defined?(@album_owner)

      @album_owner = visible_player(params[:brother])
    end

    def visible_player(token)
      return unless token.is_a?(String)

      player = Accounts::PlayerByToken.call(token)
      player if player && Game::ProfileAccess.visible?(current_player, player)
    end

    def profile_browse
      return if params.key?(:set_kind) || album_owner.nil?

      back = brother_path(album_owner.token)
      browse = set_browse(@detail.sets.first, owner: album_owner)
      browse ? browse.with(back:) : Browse.new(position: 1, total: 1, previous: nil, next: nil, back:)
    end

    def me_browse
      return unless current_player && params[:from] == "me"

      back = me_path
      Browse.new(position: 1, total: 1, previous: nil, next: nil, back:)
    end

    def showcase_state
      edition = showcase_edition
      return if edition.nil?

      season_number = edition.second
      another_edition = season_number != @detail.view.season_number
      card_season_id = another_edition ? Catalog::PublishedCardSeasonId.call(slug: @detail.view.id, season_number:) : @detail.card_season_id
      return if card_season_id.nil?

      chosen = Game::ChosenShowcase.call(current_player)
      action = if chosen.include?(card_season_id) then :remove
      elsif Game::ChosenShowcase.full?(chosen) then :full
      else :add
      end
      Showcase.new(action:, season_number:, another_edition:)
    end

    def showcase_edition
      @editions.find { |_, season_number, _| season_number == @detail.view.season_number } || @editions.first
    end

    def set_browse(set, owner: nil, scope: {})
      return if set.nil?

      place = Catalog::SetNeighbours.call(card_season_id: @detail.card_season_id, kind: set.kind, key: set.key, locale: I18n.locale)
      return if place.nil?

      context = { set_kind: set.kind, set_key: set.key, brother: owner&.token, **scope }.compact
      path = ->(slug) { slug && helpers.card_detail_path(slug, @detail.view.season_number, context) }
      back = album_page_path(set, place.position, owner:) if album_back?(owner)
      Browse.new(position: place.position, total: place.total, previous: path.(place.previous), next: path.(place.next), back:)
    end

    def album_back?(owner)
      @detail.current_season && (owner || current_player)
    end

    def album_page_path(set, position, owner:)
      page = ((position - 1) / SetAlbumLoading::ALBUM_SIZE) + 1
      return brother_set_path(owner.token, kind: set.kind, key: set.key, page: (page if page > 1)) if owner

      library_set_path(kind: set.kind, key: set.key, page: (page if page > 1))
    end

    def neighbours(ids, index, back:)
      place = OrderedPlace::Place.new(position: index + 1, total: ids.size, previous: (ids[index - 1] if index.positive?), next: ids[index + 1])
      browse_around(place, back:) { |side| yield(side == :previous ? index - 1 : index + 1) }
    end

    def browse_around(place, back:)
      sides = { previous: place.previous, next: place.next }.compact
      views = Catalog::CardViews.call(sides.values, locale: I18n.locale)
      paths = sides.to_h do |side, id|
        view = views[id]
        [ side, view && helpers.card_detail_path(view.id, view.season_number, yield(side)) ]
      end
      Browse.new(position: place.position, total: place.total, previous: paths[:previous], next: paths[:next], back:)
    end
end
