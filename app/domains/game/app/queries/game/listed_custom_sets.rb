module Game
  module ListedCustomSets
    Entry = Data.define(:own_set, :owner, :followers, :followed)

    POPULAR = "popular".freeze
    NEWEST = "newest".freeze
    PROGRESS = "progress".freeze
    SORTS = [ POPULAR, NEWEST, PROGRESS ].freeze

    NAME_SQL = "lower(regexp_replace(normalize(game_custom_sets.name, NFD), :marks, '', 'g')) LIKE :pattern".freeze
    FOLLOWERS_SQL = "(SELECT COUNT(*) FROM game_custom_set_follows WHERE game_custom_set_follows.custom_set_id = game_custom_sets.id) DESC".freeze

    def self.call(viewer, query: "", friends: false, followed: false, sort: POPULAR)
      sets = followed ? FollowedCustomSets.of(viewer) : SharedCustomSets.visible_to(viewer)
      sets = sets.where(player_id: Connections.ids_for(viewer, kinds: [ :friend ])) if friends
      sets = named(sets, query) if query.present?
      sets.order(*order_of(sort, viewer), shared_at: :desc, id: :desc)
    end

    def self.entries(viewer, sets)
      rows = sets.to_a
      return [] if rows.empty?

      standings = CustomSetStandings.measured(viewer, CustomSet.where(id: rows.map(&:id))).index_by(&:token)
      owners = Accounts::PlayerDirectory.call.where(id: rows.map(&:player_id).uniq).index_by(&:id)
      followers = CustomSetFollowers.by_token(rows.map(&:token))
      followed = CustomSetFollow.where(player_id: viewer.id, custom_set_id: rows.map(&:id)).pluck(:custom_set_id).to_set
      rows.map { |set| Entry.new(own_set: standings.fetch(set.token), owner: owners.fetch(set.player_id), followers: followers.fetch(set.token, 0), followed: followed.include?(set.id)) }
    end

    def self.named(sets, query)
      marks = Accounts::PlayerDirectory::MARKS
      folded = query.unicode_normalize(:nfd).gsub(Regexp.new(marks), "").downcase
      by_name = sets.where(NAME_SQL, marks:, pattern: "%#{CustomSet.sanitize_sql_like(folded)}%")
      by_name.or(sets.where(player_id: Accounts::PlayerDirectory.named(query).select(:id)))
    end

    def self.order_of(sort, viewer)
      case sort
      when NEWEST then []
      when PROGRESS then [ progress_order(viewer) ]
      else [ Arel.sql(FOLLOWERS_SQL) ]
      end
    end

    # The most advanced first, the complete ones after every set still to finish.
    def self.progress_order(viewer)
      Arel.sql(CustomSet.sanitize_sql_array([ <<~SQL.squish, { player_id: viewer.id } ]))
        (SELECT CASE WHEN held.games = held.total THEN -1 ELSE held.games::float / held.total END
           FROM (SELECT COUNT(*) FILTER (WHERE games.card_id IN (SELECT owned.card_id FROM (#{HeldGames.held_sql}) AS owned)) AS games,
                        NULLIF(COUNT(*), 0) AS total
                   FROM game_custom_set_games AS games WHERE games.custom_set_id = game_custom_sets.id) AS held) DESC NULLS LAST
      SQL
    end

    private_class_method :named, :order_of, :progress_order
  end
end
