module Game
  module GoalNeeds
    Target = Data.define(:goal_id, :position, :kind, :key, :custom_set_token, :custom_set_kind, :custom_set_name, :custom_set_owner_token, :set) do
      def custom? = !custom_set_token.nil?

      def steam_library? = custom_set_kind == CustomSet::STEAM_LIBRARY

      def aims_at?(kind: nil, key: nil, custom_set: nil)
        custom? ? custom_set_token == custom_set : self.kind == kind.to_s && self.key == key.to_s
      end
    end

    Need = Data.define(:target, :card_ids, :held_card_ids, :tiers) do
      delegate :goal_id, :position, :kind, :key, :custom_set_token, :custom_set_kind, :custom_set_name, :custom_set_owner_token, :set, :custom?, :steam_library?,
        to: :target

      def held = held_card_ids.size

      def total = card_ids.size

      def missing_card_ids = card_ids - held_card_ids

      def complete? = total.positive? && held >= total

      def to_set_standing = SetStanding.measured(set_id: set&.id, held:, total:, tiers:)
    end

    def self.targets(player)
      rows = goal_rows(player)
      return [] if rows.empty?

      resolve(player, rows, Catalog::SetsByKey.sets(season: season_for(rows), keys: game_set_keys(rows)))
    end

    def self.call(player) = needs(player, goal_rows(player))

    def self.on_game_sets(player) = needs(player, goal_rows(player, Goal.where(custom_set_id: nil)))

    def self.needs(player, rows)
      return [] if rows.empty?

      albums = Catalog::SetsByKey.call(season: season_for(rows), keys: game_set_keys(rows))
      targets = resolve(player, rows, albums.transform_values(&:set))
      customs = CustomSetStandings.measured(player, CustomSet.where(token: targets.select(&:custom?).map(&:custom_set_token))).index_by(&:token)
      held = HeldGames.call(player.id, card_ids: albums.values.flat_map(&:card_ids).uniq)
      targets.map do |target|
        if target.custom?
          standing = customs.fetch(target.custom_set_token)
          Need.new(target:, card_ids: standing.card_ids, held_card_ids: standing.held_card_ids, tiers: {})
        else
          album = albums.fetch([ target.kind, target.key ])
          Need.new(target:, card_ids: album.card_ids, held_card_ids: album.card_ids.select { held.key?(it) }, tiers: album.tiers)
        end
      end
    end

    def self.goal_rows(player, goals = Goal.all)
      return [] if player.nil?

      goals.where(player_id: player.id).left_joins(:custom_set).order(:position)
        .pluck(:id, :position, :set_kind, :set_key, Arel.sql("game_custom_sets.token"), Arel.sql("game_custom_sets.kind"),
          Arel.sql("game_custom_sets.name"), Arel.sql("game_custom_sets.player_id"))
    end

    def self.game_set_keys(rows)
      rows.filter_map { |_id, _position, kind, key| [ kind, key ] if kind }
    end

    def self.season_for(rows)
      Catalog::PublishedSeason.call if game_set_keys(rows).any?
    end

    def self.owner_tokens(player, rows)
      owner_ids = rows.filter_map(&:last).uniq - [ player.id ]
      owner_ids.empty? ? {} : Accounts::PlayerDirectory.call.where(id: owner_ids).pluck(:id, :token).to_h
    end

    def self.resolve(player, rows, sets)
      owners = owner_tokens(player, rows)
      rows.filter_map do |id, position, kind, key, token, custom_set_kind, name, owner_id|
        set = sets[[ kind, key ]] if kind
        next if kind && set.nil?

        Target.new(goal_id: id, position:, kind:, key:, custom_set_token: token, custom_set_kind:, custom_set_name: name, custom_set_owner_token: owners[owner_id], set:)
      end
    end

    private_class_method :needs, :goal_rows, :game_set_keys, :season_for, :owner_tokens, :resolve
  end
end
