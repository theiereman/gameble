module Market
  # The entrusting screen's second step: one line per wanted copy set apart, put up at auction or entrusted in one validation.
  class WantedChoicesController < ApplicationController
    Posted = Data.define(:ref, :copies, :choice, :starting_price, :duration_hours)

    PRICE_FIELDS = { invalid_price: :start, start_below_minimum: :start, invalid_duration: :duration }.freeze

    throttle_player to: 10, only: :create, path: -> { new_market_wanted_choice_path(selection: posted_selection) },
      alert: "market.wanted_choices.create.throttled"
    throttle_player to: 240, only: :preview, path: -> { new_market_wanted_choice_path(selection: posted_selection) },
      alert: "market.wanted_choices.create.throttled"

    helper_method :wanted_picks, :wanted_totals

    def new
      authorize %i[market wanted_choice], :new?
      load_table
      return redirect_to(market_path, status: :see_other, notice: entrusted_first_notice) if @lines.empty?

      @first = first_step(flash[:entrusted_first])
      @focus = "market-wanted-heading"
    end

    # The dock's figures for the choices as they stand, drawn by the rules the validation applies.
    def preview
      authorize %i[market wanted_choice], :preview?
      load_lines
      render json: wanted_totals(posted_picks).to_figures
    end

    def create
      authorize %i[market wanted_choice], :create?
      load_table
      return entrust_all if params[:all].to_s == "1"

      result = Game::Market::ApplyWantedChoices.new.call(player: current_player, lines: posted_lines.map { operation_line(it) },
        settings_token: params[:settings].to_s)
      result.success? ? show_applied(result.value!) : refuse_choices(*Array(result.failure))
    end

    private
      def load_table
        load_lines
        @suspended = Game::Market::MarketState.call(@settings).suspended?
        @cards = Catalog::CardViews.call(@lines.map(&:card_season_id), locale: I18n.locale)
        @posted = {}
      end

      def load_lines
        @settings = Game::Market::CurrentSettings.call
        @open = @settings&.open.present?
        @lines = @settings ? Game::Market::WantedTable.call(current_player, copies: selected_copies, settings: @settings) : []
        @names = Game::Market::CardNames.call(@lines.map(&:card_season_id))
        @cap_left = @settings ? Game::Market::CapLeft.call(current_player.id, settings: @settings) : 0
        @available = Game::Market::Balance.call(current_player).available
        @sale_room = Game::Market::OpenSales.room(current_player)
      end

      def posted_picks = posted_lines.to_h { [ it.ref, Game::Market::WantedPrefill::Pick.new(it.choice, it.starting_price) ] }

      # The choices each line starts with: the posted ones, and the prefill rule for a line with none.
      def wanted_picks
        @wanted_picks ||= Game::Market::WantedPrefill.call(@lines, picked: posted_picks_for_table, cap_left: @cap_left, available: @available, sale_room: @sale_room)
      end

      def posted_picks_for_table = @posted.transform_values { Game::Market::WantedPrefill::Pick.new(it.choice, it.starting_price) }

      def wanted_totals(picks = wanted_picks)
        titles = @lines.to_h { [ it.ref, @names.fetch(it.card_season_id).title ] }
        Game::Market::WantedTotals.call(@lines, picks, cap_left: @cap_left, sale_room: @sale_room, basis_points: @settings&.commission_basis_points.to_i, titles:)
      end

      def posted_selection = params[:selection].is_a?(String) ? params[:selection] : ""

      def selected_copies
        pairs = posted_selection.split(EntrustmentsController::SELECTION_SEPARATOR).filter_map { EntrustmentsController::SELECTION_PAIR.match(it)&.captures }
        ids = Game::Market::EntrustableCopies.resolve(pairs.map(&:first))
        pairs.each_with_object(Hash.new(0)) { |(ref, copies), counts| counts[ids[ref]] += copies.to_i if ids.key?(ref) }
      end

      def entrusted_first_notice
        entrusted = flash[:entrusted_first]
        t("market.wanted_choices.new.first", count: entrusted["copies"].to_i, amount: helpers.picoins(entrusted["minted"].to_i)) if entrusted.is_a?(Hash)
      end

      def first_step(entrusted)
        return unless entrusted.is_a?(Hash)

        ids = Game::Market::EntrustableCopies.resolve(entrusted["stayed"].map(&:first))
        names = Game::Market::CardNames.call(ids.values)
        stayed = entrusted["stayed"].filter_map do |ref, copies, value|
          name = names[ids[ref]]
          [ name.title, name.season_number, copies, value ] if name
        end
        entrusted.slice("minted", "copies", "cap_left", "stayed_count").symbolize_keys.merge(stayed:)
      end

      # The posted lines in table order; a field Rack could not read as a line is an empty one, for the operation to refuse.
      def posted_lines
        @posted_lines ||= begin
          raw = params[:lines].respond_to?(:to_unsafe_h) ? params[:lines].to_unsafe_h : {}
          raw.sort_by { |index, _| index.to_i }.map { |_, line| posted_line(line.is_a?(Hash) ? line : {}) }
        end
      end

      def posted_line(line)
        Posted.new(ref: line["ref"].to_s, copies: line["copies"].to_s, choice: line["choice"].to_s, starting_price: line["starting_price"].to_s,
          duration_hours: line["duration_hours"].to_s)
      end

      def posted_ids = @posted_ids ||= Game::Market::EntrustableCopies.resolve(posted_lines.map(&:ref))

      def operation_line(line)
        { card_season_id: posted_ids[line.ref], copies: line.copies, choice: line.choice, starting_price: line.starting_price, duration_hours: line.duration_hours }
      end

      def entrust_all
        lines = posted_lines.filter_map { |line| [ posted_ids[line.ref], line.copies ] if posted_ids.key?(line.ref) }
        result = Game::Market::EntrustCards.new.call(player: current_player, lines:, settings_token: params[:settings].to_s)
        return refuse_choices(result.failure) if result.failure?

        entrusted = result.value!
        done t("market.wanted_choices.create.entrusted_all", copies: t("market.entrustments.result.copies", count: entrusted.copies),
          amount: helpers.picoins(entrusted.minted))
      end

      def show_applied(applied)
        landed = (applied.listed + applied.entrusted).map(&:line).uniq.size
        amount = helpers.picoins(applied.entrusted.sum(&:minted))
        done landed == posted_lines.size ? t("market.wanted_choices.create.applied", count: landed, amount:)
          : t("market.wanted_choices.create.applied_partial", applied: landed, count: posted_lines.size, amount:)
      end

      # The table has served its purpose: back to the market, which says what happened.
      def done(notice)
        flash[:notice] = notice
        respond_to do |format|
          format.turbo_stream { render turbo_stream: helpers.turbo_stream_action_tag("gameble-visit", location: market_path) }
          format.html { redirect_to market_path, status: :see_other }
        end
      end

      def refuse_choices(code, details = [])
        return redirect_to(market_path, status: :see_other, alert: Game::Market::ApplyWantedChoices.failure_message(code)) if @lines.empty?

        @posted = posted_lines.index_by(&:ref)
        if code == :invalid_choices
          flag_fields(details)
        else
          @dock_refusal = Game::Market::ApplyWantedChoices.failure_message(code)
        end
        @focus ||= "wanted-dock-refusal"
        answer(status: :unprocessable_content)
      end

      def flag_fields(refusals)
        rarities = @lines.to_h { [ it.ref, it.rarity ] }
        @field_refusals = {}
        refusals.each do |refusal|
          ref = posted_lines[refusal.line]&.ref
          next if refusal.code == :stamp_not_covered || !rarities.key?(ref)

          @field_refusals[[ ref, PRICE_FIELDS.fetch(refusal.code, :line) ]] ||= refusal_message(refusal, rarities[ref])
        end
        @dock_refusal = fields_dock_line(refusals)
        @focus = first_invalid_field
      end

      def refusal_message(refusal, rarity)
        values = refusal.code == :start_below_minimum ? { amount: helpers.picoins(refusal.amount), rarity: helpers.sale_rarity_name(rarity) } : {}
        Game::Market::ApplyWantedChoices.failure_message(refusal.code, **values)
      end

      def fields_dock_line(refusals)
        to_fix = @field_refusals.keys.count { |_, field| field != :line }
        short = refusals.find { it.code == :stamp_not_covered }
        [ (t("market.wanted_choices.new.to_fix", count: to_fix) if to_fix.positive?),
          (t("market.wanted_choices.new.stamps_short", amount: helpers.picoins(short.amount)) if short&.amount&.positive?),
          (Game::Market::ApplyWantedChoices.failure_message(:invalid_choices) if @field_refusals.keys.any? { |_, field| field == :line }) ].compact.join(" ")
          .presence || Game::Market::ApplyWantedChoices.failure_message(:invalid_choices)
      end

      def first_invalid_field
        @lines.each_with_index do |line, index|
          return "wanted-line-#{index}-start" if @field_refusals.key?([ line.ref, :start ])
          return "wanted-line-#{index}-duration" if @field_refusals.key?([ line.ref, :duration ])
        end
        nil
      end

      def answer(status:)
        respond_to do |format|
          format.turbo_stream { render :create, status: }
          format.html { render :new, status: }
        end
      end
  end
end
