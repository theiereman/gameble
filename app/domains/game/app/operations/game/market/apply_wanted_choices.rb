module Game
  module Market
    # The wanted table in one validation: each line's copies put up at auction or entrusted, all or nothing,
    # in one ledger post so the stamps net against the same validation's proceeds.
    class ApplyWantedChoices < Operation
      include ListingOpening
      include OrderConversion
      include Entrusting

      CHOICES = %w[auction entrust].freeze

      Line = Data.define(:index, :card_season_id, :copies, :choice, :starting_price, :duration_hours) do
        def auction? = choice == "auction"

        def entrusted_copies = auction? ? 0 : copies
      end

      Applied = Data.define(:listed, :entrusted, :skipped, :converted)
      Opened = Data.define(:line, :listing, :stamp, :converted, :entries)
      Listed = Data.define(:line, :listing)
      Entrusted = Data.define(:line, :copies, :minted)
      Skipped = Data.define(:line, :copies)
      Refused = Data.define(:line, :code, :amount) do
        def initialize(line:, code:, amount: nil) = super
      end

      def call(player:, lines:, settings_token:)
        player = step require_player(player)
        lines = step parse(lines)
        candidates = conversion_candidates(lines, player)

        transaction do
          TradeLocks.players(player.id, *candidates.values.flatten(1).map(&:last))
          step lock_bank(player)
          settings = step current_settings(settings_token.to_s)
          holdings = TradeLocks.holdings(player.id, lines.map(&:card_season_id).uniq)
          now = Time.current
          rarities = rarities_of(lines)
          values = rarities.transform_values { settings.entrustment(it) }
          entrusted, skipped = split_entrusted(lines, rarities, values, CapLeft.call(player.id, settings:, now:))
          funds = Balance.call(player).available + entrusted.sum(&:minted)
          step fields_valid(lines, holdings, rarities, settings, funds, OpenSales.room(player))
          step(Failure(:nothing_fits)) if entrusted.empty? && lines.none?(&:auction?)

          applied = apply(player, lines, entrusted, skipped, holdings:, rarities:, values:, settings:, candidates:, now:)
          step publish(applied_event(player, lines, applied), stream_name: stream_name(player.id))
          applied
        end
      rescue ActiveRecord::Deadlocked
        step Failure(:market_busy)
      end

      private

      def parse(lines)
        lines = lines.to_a
        return Failure(:empty_batch) if lines.empty?

        parsed = lines.each_with_index.map { |raw, index| line_of(raw, index) }
        malformed = parsed.each_index.reject { parsed[it] }.map { Refused.new(line: it, code: :invalid_choice) }
        malformed.empty? ? Success(parsed) : Failure([ :invalid_choices, malformed ])
      end

      def line_of(raw, index)
        return unless raw.is_a?(Hash)

        raw = raw.symbolize_keys
        card_season_id = Integer(raw[:card_season_id], exception: false)
        copies = Integer(raw[:copies], exception: false)
        choice = raw[:choice].to_s
        return unless card_season_id&.positive? && copies&.positive? && CHOICES.include?(choice)

        Line.new(index:, card_season_id:, copies:, choice:, starting_price: raw[:starting_price], duration_hours: raw[:duration_hours])
      end

      def conversion_candidates(lines, player)
        lines.select(&:auction?).to_h do |line|
          price = amount(line.starting_price)
          [ line.index, price.success? ? reaching_candidates(line.card_season_id, player.id, price.value!) : [] ]
        end
      end

      def current_settings(settings_token)
        settings = CurrentSettings.call
        return Failure(:market_closed) unless settings&.open
        return Failure(:amounts_changed) unless settings.token == settings_token

        Success(settings)
      end

      def rarities_of(lines)
        Catalog::CardSeason.where(id: lines.map(&:card_season_id)).where.not(rarity: nil).pluck(:id, :rarity).to_h.transform_values(&:to_sym)
      end

      def split_entrusted(lines, rarities, values, cap_left)
        entrusting = lines.select { it.entrusted_copies.positive? && rarities.key?(it.card_season_id) }
        fits = copies_within_cap(entrusting.map { [ it.card_season_id, it.entrusted_copies ] }, values, cap_left)
        entrusted = entrusting.zip(fits).select { |_, copies| copies.positive? }
          .map { |line, copies| Entrusted.new(line: line.index, copies:, minted: copies * values.fetch(line.card_season_id)) }
        skipped = entrusting.zip(fits).select { |line, copies| copies < line.entrusted_copies }
          .map { |line, copies| Skipped.new(line: line.index, copies: line.entrusted_copies - copies) }
        [ entrusted, skipped ]
      end

      def fields_valid(lines, own, rarities, settings, funds, sale_room)
        short = lines.group_by(&:card_season_id).select { |card_season_id, same| same.sum(&:copies) > free_copies(own[card_season_id]) }
        stamps = 0
        sales = 0
        stamps_short = lines.select(&:auction?).sum { stamps_of(it, rarities[it.card_season_id], settings) } - funds
        refused = lines.flat_map do |line|
          rarity = rarities[line.card_season_id]
          codes = [ (:not_enough_copies if short.key?(line.card_season_id)), (:no_rarity unless rarity) ]
          if line.auction?
            codes.concat(auction_codes(line, rarity, settings))
            stamps += stamps_of(line, rarity, settings)
            codes << :stamp_not_covered if stamps > funds
            sales += line.copies
            codes << :sale_slots_full if sales > sale_room
          end
          codes.compact.map { Refused.new(line: line.index, code: it, amount: refusal_amount(it, rarity, settings, stamps_short)) }
        end
        refused.empty? ? Success() : Failure([ :invalid_choices, refused ])
      end

      def stamps_of(line, rarity, settings) = rarity ? settings.stamp(rarity) * line.copies : 0

      def refusal_amount(code, rarity, settings, stamps_short)
        case code
        when :start_below_minimum then settings.minimum_price(rarity)
        when :stamp_not_covered then stamps_short
        end
      end

      def free_copies(holding) = holding ? holding.quantity - holding.reserved : 0

      def auction_codes(line, rarity, settings)
        return [ :rarity_not_sold ] if rarity && !SoldRarities.rarity?(rarity)

        listing_codes(line, rarity, settings)
      end

      def listing_codes(line, rarity, settings)
        price = amount(line.starting_price)
        [ price, (price_rule(settings, rarity, price.value!) if price.success? && rarity), duration_rule(settings, line.duration_hours) ].compact.filter_map(&:failure)
      end

      def apply(player, lines, entrusted, skipped, holdings:, rarities:, values:, settings:, candidates:, now:)
        opened = open_auctions(player, lines, holdings:, rarities:, settings:, candidates:)
        quantities = entrusted_quantities(lines, entrusted)
        mint = entrust(player.id, quantities, holdings, values, settings, now:) if quantities.any?
        Ledger.post([ *opened.flat_map { [ it.stamp, *it.entries ] }, *mint ])
        Applied.new(listed: opened.map { Listed.new(line: it.line.index, listing: it.listing) }, entrusted:, skipped:, converted: opened.flat_map(&:converted))
      end

      def open_auctions(player, lines, holdings:, rarities:, settings:, candidates:)
        lines.select(&:auction?).flat_map do |line|
          holding = holdings.fetch(line.card_season_id)
          Array.new(line.copies) do
            listing, stamp = open_listing(player, holding, settings, rarities.fetch(line.card_season_id), amount(line.starting_price).value!, line.duration_hours)
            converted, entries = convert_orders(listing, settings, candidates.fetch(line.index).map(&:first))
            Opened.new(line:, listing:, stamp:, converted:, entries:)
          end
        end
      end

      def entrusted_quantities(lines, entrusted)
        entrusted.each_with_object(Hash.new(0)) { |row, quantities| quantities[lines.fetch(row.line).card_season_id] += row.copies }
      end

      def applied_event(player, lines, applied)
        WantedChoicesApplied.with(seller_id: player.id,
          listing_ids: applied.listed.map { it.listing.id }, converted: applied.converted,
          entrusted: entrusted_quantities(lines, applied.entrusted).map { |card_season_id, quantity| { card_season_id:, quantity: } })
      end
    end
  end
end
