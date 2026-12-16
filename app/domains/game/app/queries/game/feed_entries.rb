module Game
  module FeedEntries
    Entry = Data.define(:entry, :player, :partner, :filler, :player_title, :partner_title, :price, :player_supporter, :partner_supporter, :player_crest, :partner_crest) do
      def initialize(entry:, player:, filler:, partner: nil, player_title: nil, partner_title: nil, price: nil, player_supporter: false,
        partner_supporter: false, player_crest: nil, partner_crest: nil) = super
    end

    LIMIT = 30
    MIN = 10

    WINDOW = 90
    PASSES = 10

    Page = Data.define(:items, :more) do
      def cursor = more ? FeedEntries.position(items.last.entry) : nil
    end

    NewerPage = Data.define(:items, :more) do
      def cursor = more ? FeedEntries.position(items.first.entry) : nil
    end

    Bound = Data.define(:position, :comparison) do
      def newer? = comparison == ">"

      def condition
        case comparison
        when "<" then "(game_feed_entries.occurred_at, game_feed_entries.id) < (?, ?)"
        when "<=" then "(game_feed_entries.occurred_at, game_feed_entries.id) <= (?, ?)"
        when ">" then "(game_feed_entries.occurred_at, game_feed_entries.id) > (?, ?)"
        end
      end
    end

    def self.call(viewer, kind: nil, players: nil)
      page(viewer, kind:, players:).items
    end

    def self.position(entry) = [ entry.occurred_at, entry.id ]

    def self.page(viewer, kind: nil, players: nil, after: nil, from: nil)
      bound = Bound.new(after, "<") if after
      bound = Bound.new(from, "<=") if from
      found = listed(viewer, kind:, players:, bound:)
      Page.new(items: titled(found.first(LIMIT), viewer), more: found.size > LIMIT)
    end

    def self.newer(viewer, before:, kind: nil, players: nil)
      found = visible(notable(kind:, players:), viewer, LIMIT + 1, filler: false, bound: Bound.new(before, ">"))
      NewerPage.new(items: titled(found.first(LIMIT).reverse, viewer), more: found.size > LIMIT)
    end

    def self.notable(kind:, players:)
      entries = players ? FeedEntry.where(player_id: players).or(FeedEntry.where(partner_id: players)) : FeedEntry.all
      (kind ? entries.where(kind:) : entries).where(notable: true)
    end
    private_class_method :notable

    def self.listed(viewer, kind:, players:, bound:)
      entries = players ? FeedEntry.where(player_id: players).or(FeedEntry.where(partner_id: players)) : FeedEntry.all
      notable = visible(notable(kind:, players:), viewer, LIMIT + 1, filler: false, bound:)
      return notable if bound || notable.size >= MIN || !(kind.nil? || kind == "pull")

      fillers = visible(entries.where(kind: "pull", notable: false), viewer, MIN - notable.size, filler: true)
      (notable + fillers).sort_by { |item| [ item.entry.occurred_at, item.entry.id ] }.reverse
    end

    private_class_method :listed

    def self.priced(items)
      found = MarketPort.sale_prices(listing_ids: items.filter_map { it.entry.listing_id }, order_ids: items.filter_map { it.entry.order_id })
      listing_prices = found.fetch(:listing)
      order_prices = found.fetch(:order)
      items.map do |item|
        if item.entry.listing_id then item.with(price: listing_prices[item.entry.listing_id])
        elsif item.entry.order_id then item.with(price: order_prices[item.entry.order_id])
        else item
        end
      end
    end

    def self.titled(items, viewer)
      titles = WornTitle.for_players(items.flat_map { [ it.player, it.partner ] }.compact.uniq)
      crested(supported(priced(items)), viewer).map { it.with(player_title: (titles[it.player.id] if it.player), partner_title: (titles[it.partner.id] if it.partner)) }
    end
    private_class_method :titled

    def self.supported(items)
      supporters = SupporterStatus.for_players(items.flat_map { [ it.player, it.partner ] })
      items.map { it.with(player_supporter: supporters.include?(it.player&.id), partner_supporter: supporters.include?(it.partner&.id)) }
    end

    def self.crested(items, viewer)
      crests = Squads::CrestsOf.for(items.flat_map { [ it.player, it.partner ] }, viewer:)
      items.map { it.with(player_crest: crests[it.player&.id], partner_crest: crests[it.partner&.id]) }
    end
    private_class_method :crested

    def self.visible(scope, viewer, limit, filler:, bound: nil)
      found = []
      players = {}
      shown = Hash.new { |seen, (id, sale)| seen[[ id, sale ]] = sale ? ProfileAccess.sale_listed?(players[id]) : ProfileAccess.visible?(viewer, players[id], staff_sees_all: false) }
      cursor = bound
      PASSES.times do
        page = bound&.newer? ? scope.order(occurred_at: :asc, id: :asc) : scope.newest_first
        page = page.where(cursor.condition, *cursor.position) if cursor
        entries = page.limit(WINDOW).to_a
        missing = entries.flat_map { [ it.player_id, it.partner_id ] }.compact.uniq - players.keys
        players.merge!(Accounts::PlayerDirectory.call.where(id: missing).index_by(&:id)) if missing.any?
        entries.each do |entry|
          next unless owner_shown?(entry, shown) && (entry.partner_id.nil? || shown[[ entry.partner_id, false ]])

          found << Entry.new(entry:, player: players[entry.player_id], partner: players[entry.partner_id], filler:)
        end
        break if found.size >= limit || entries.size < WINDOW

        cursor = Bound.new(position(entries.last), bound&.newer? ? ">" : "<")
      end
      found.first(limit)
    end
    private_class_method :visible

    def self.owner_shown?(entry, shown)
      return entry.kind.in?(%w[reorganisation nomination]) if entry.player_id.nil?
      shown[[ entry.player_id, entry.kind == "sale" ]]
    end
    private_class_method :owner_shown?
  end
end
