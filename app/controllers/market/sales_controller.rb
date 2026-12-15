module Market
  class SalesController < ApplicationController
    include PublicRead
    include CopyGrid
    include DeckHoldingLoading

    throttle_player to: 10, only: :create, path: -> { new_market_sale_path }, alert: "market.sales.create.throttled"
    throttle_player to: 240, only: :preview, path: -> { new_market_sale_path }, alert: "market.sales.create.throttled"

    def new
      authorize %i[market sale], :new?
      load_page(card_slug: asked_card_slug(params[:slug]))
      prefill
      return render(formats: :html) if redirect_followed_by_turbo?

      respond_to do |format|
        format.html
        format.turbo_stream
      end
    end

    # The figures under a typed starting price, read from the settings in force and the orders the auction would convert.
    def preview
      authorize %i[market sale], :preview?
      @settings = Game::Market::CurrentSettings.call
      @open = @settings&.open.present?
      render json: figures_for(order_prices([ params[:ref].to_s ]).values.first, params[:starting_price]).to_h
    end

    def create
      authorize %i[market sale], :create?
      card_season_id = Game::Market::EntrustableCopies.resolve([ posted_ref ])[posted_ref]
      result = card_season_id && list(card_season_id)
      if result&.success?
        return head(:created) if request.format.json?
        return show_listed(result.value!, card_season_id) if request.format.turbo_stream?

        return redirect_to market_listing_path(token: result.value!.token), status: :see_other
      end

      refuse_sale(result ? result.failure : :copy_not_free)
    end

    private
      Listed = Data.define(:title, :token)

      # The sale stays on this screen, drawn again from what the seller still holds, so the next one can follow at once.
      def show_listed(listing, card_season_id)
        title = Game::Market::CardNames.call([ card_season_id ])[card_season_id]&.title
        load_page(card_slug: asked_card_slug(params[:card].presence))
        @listed = Listed.new(title:, token: listing.token)
        render :create
      end

      def figures_for(order_prices, typed_start)
        return Game::Market::SalePreview::EMPTY unless @settings

        Game::Market::SalePreview.call(starting_price: Game::Market::TypedAmount.price(typed_start), settings: @settings, order_prices: order_prices.to_a)
      end

      def sale_figures = figures_for(@order_prices[@chosen_ref], @values[:start])
      helper_method :sale_figures

      # A form posted through Turbo follows its redirect here still preferring a stream; only the grid's next page is answered with one.
      def redirect_followed_by_turbo? = request.format.turbo_stream? && params[:page].blank?

      def load_page(card_slug: nil)
        @settings = Game::Market::CurrentSettings.call
        @open = @settings&.open.present?
        @suspended = Game::Market::MarketState.call(@settings).suspended?
        @card_slug = card_slug
        @wanted = Game::Market::WantedCopies.call(current_player).index_by(&:ref)
        @filter = copy_filter(doubles_by_default: false, wanted_ids: @wanted.values.map(&:card_season_id))
        load_grid
        load_sale_slots
        load_deck_holding
        choose(@copies.first.ref) if @pagy.count == 1 && !@filter.narrowing?
        @available = listed? ? Game::Market::Balance.call(current_player).available : 0
        @values = { start: "", duration: @settings&.preselected_duration_hours.to_s }
        fill_start("") if @chosen_ref
      end

      def load_grid
        count = listed? ? Game::Market::SellableCopies.count(current_player, card_slug: @card_slug, filter: @filter) : 0
        @grid_path = @card_slug ? new_market_card_sale_path(slug: @card_slug) : new_market_sale_path
        @pagy = copy_pages(count, path: @grid_path, filter: @filter)
        @copies = count.positive? ? Game::Market::SellableCopies.call(current_player, card_slug: @card_slug, filter: @filter, offset: @pagy.offset, limit: @pagy.limit) : []
        @holds_copies = count.positive? || (listed? && @filter.narrowing? && Game::Market::SellableCopies.count(current_player, card_slug: @card_slug).positive?)
        @card_title = card_title if @card_slug
        @price_offered = Game::Market::MarketState.call(@settings).first_opened?
        @prices = sale_prices(@copies.map(&:ref))
        @order_prices = order_prices(@copies.map(&:ref))
      end

      # The next slot is offered only at the limit itself: above it, one slot more would still leave no room.
      def load_sale_slots
        return unless listed?

        @sale_limit = Game::Capacity.limit(current_player, :sale)
        open_sales = Game::Market::OpenSales.call(current_player)
        @slots_full = open_sales >= @sale_limit
        @sale_slot = Game::SlotOffer.call(:sale, limit: @sale_limit, used: open_sales) if @open && open_sales == @sale_limit
      end

      def listed? = current_player.present? && @settings.present?

      def card_title
        any = @copies.first || Game::Market::SellableCopies.call(current_player, card_slug: @card_slug, limit: 1).first
        any&.card&.title
      end

      # The chosen edition stays chosen when its cell is on no loaded page: the fields and the summary still draw it.
      def choose(ref)
        return false if ref.blank?

        copy = @copies.find { it.ref == ref } || (Game::Market::SellableCopies.call(current_player, card_slug: @card_slug, refs: [ ref ]).first if listed?)
        return false unless copy&.free&.positive?

        @chosen_ref = ref
        @chosen_copy = copy
        @prices = @prices.merge(sale_prices([ ref ])) unless @prices.key?(ref)
        @order_prices = @order_prices.merge(order_prices([ ref ])) unless @order_prices.key?(ref)
        true
      end

      def sale_prices(refs)
        return {} unless @price_offered && refs.any?

        ids = Game::Market::EntrustableCopies.resolve(refs)
        prices = Game::Market::EditionPrices.call(ids.values, state: Game::Market::MarketState.call(@settings))
        ids.transform_values { prices[it] }
      end

      # Every eligible order price each edition holds, best first, by ref; only while the market is open.
      def order_prices(refs)
        return {} unless @open && current_player && refs.any?

        ids = Game::Market::EntrustableCopies.resolve(refs)
        found = Game::Market::EligibleOrders.prices(ids.values, except: current_player.id)
        ids.transform_values { found[it] }.compact
      end

      # The start the seller has not typed: the one an untouched form carries.
      def fill_start(typed)
        @values[:start] = typed.presence || Game::Market::SalePreview.prefilled_start(@order_prices.fetch(@chosen_ref, []), @settings.minimum_price(@chosen_copy.card.rarity.to_sym)).to_s
      end

      def asked_card_slug(slug)
        return if slug.nil?

        raise ActiveRecord::RecordNotFound unless Catalog::CardSlugKnown.call(slug)

        slug
      end

      def prefill
        return unless choose(params[:ref].to_s)

        fill_start(Game::Market::TypedAmount.price(params[:start]).to_s)
        @relisting = params[:relisting].to_s == "1"
      end

      def posted_ref = params[:ref].to_s

      def list(card_season_id)
        Game::Market::ListCard.new.call(player: current_player, card_season_id:, starting_price: params[:starting_price],
          duration_hours: params[:duration_hours], settings_token: params[:settings].to_s)
      end

      def refuse_sale(code)
        load_page(card_slug: asked_card_slug(params[:card].presence))
        @refusal_code = code
        keep_posted_values
        @refusal_slot = helpers.sale_refusal_slot(code, invalid_price_at: invalid_price_field, slots_drawn: @holds_copies && @slots_full)
        @refusal = Game::Market::ListCard.failure_message(code, **refusal_values(code))
        @signed_out = code == :player_required
        status = @signed_out ? :unauthorized : :unprocessable_content
        return render(json: { error: { code:, message: @refusal } }, status:) if request.format.json?

        render :new, status:
      end

      def keep_posted_values
        choose(posted_ref)
        @values[:start] = params[:starting_price].to_s
        duration = params[:duration_hours].to_s
        if allowed_durations.include?(duration)
          @values[:duration] = duration
        elsif @refusal_code == :invalid_duration
          @values[:duration] = ""
        end
      end

      def allowed_durations
        return [] unless @settings

        [ @settings.duration_short_hours, @settings.duration_medium_hours, @settings.duration_long_hours ].map(&:to_s)
      end

      def invalid_price_field
        :starting_price unless Game::Market::TypedAmount.price(params[:starting_price])
      end

      def refusal_values(code)
        rarity = @chosen_copy&.card&.rarity&.to_sym
        return {} unless @settings && rarity

        case code
        when :start_below_minimum
          { amount: helpers.picoins(@settings.minimum_price(rarity)), rarity: helpers.sale_rarity_name(rarity) }
        when :stamp_not_covered
          shortfall = @settings.stamp(rarity) - Game::Market::Balance.call(current_player).available
          { amount: helpers.picoins([ shortfall, 1 ].max) }
        else
          {}
        end
      end
  end
end
