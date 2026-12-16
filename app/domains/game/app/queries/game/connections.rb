module Game
  module Connections
    KINDS = %i[friend squadmate].freeze

    def self.connected?(first, second) = kind(first, second).present?

    def self.kind(first, second)
      first_id, second_id = ids_of(first, second)
      return if first_id.nil? || second_id.nil? || first_id == second_id

      friend, squadmate = Friendship.connection.select_rows(kinds_sql(first_id, second_id)).first
      return :both if friend && squadmate

      friend ? :friend : (squadmate ? :squadmate : nil)
    end

    def self.among(viewer, player_ids)
      return [] if viewer.nil?

      wanted = player_ids.uniq - [ viewer.id ]
      return [] if wanted.empty?

      ids_for(viewer) & wanted
    end

    def self.ids_for(player, kinds: KINDS)
      return [] if player.nil?

      selects = []
      selects << friend_ids_sql(player.id) if kinds.include?(:friend)
      selects << squadmate_ids_sql(player.id) if kinds.include?(:squadmate)
      return [] if selects.empty?

      Friendship.connection.select_values(selects.join(" UNION ")).map(&:to_i)
    end

    def self.since(first, second)
      first_id, second_id = ids_of(first, second)
      return if first_id.nil? || second_id.nil? || first_id == second_id

      low, high = [ first_id, second_id ].minmax
      Friendship.where(low_player_id: low, high_player_id: high).pick(:created_at) || squadmate_since(first_id, second_id)
    end

    def self.since_by_id(player)
      friends = Friendship.of(player.id).pluck(:low_player_id, :high_player_id, :created_at)
        .to_h { |low, high, created_at| [ low == player.id ? high : low, created_at ] }
      squadmates_since(player.id).merge(friends)
    end

    def self.scope(player)
      Friendship.unscoped.from("(#{ids_for_sql(player.id)}) AS connected(player_id)").select("connected.player_id")
    end

    def self.squadmate_ids(player_id) = Friendship.connection.select_values(squadmate_ids_sql(player_id)).map(&:to_i)

    def self.squadmate_since(first_id, second_id) = squadmates_since(first_id)[second_id]

    def self.squadmates_since(player_id)
      joined = SquadMember.where(player_id:).pick(:squad_id, :joined_at)
      return {} unless joined

      squad_id, joined_at = joined
      SquadMember.where(squad_id:).where.not(player_id:).pluck(:player_id, :joined_at).to_h { |id, at| [ id, [ at, joined_at ].max ] }
    end

    def self.ids_for_sql(player_id) = "#{friend_ids_sql(player_id)} UNION #{squadmate_ids_sql(player_id)}"

    def self.friend_ids_sql(player_id)
      id = Integer(player_id)
      "SELECT CASE WHEN low_player_id = #{id} THEN high_player_id ELSE low_player_id END FROM game_friendships WHERE low_player_id = #{id} OR high_player_id = #{id}"
    end

    def self.squadmate_ids_sql(player_id)
      id = Integer(player_id)
      "SELECT player_id FROM game_squad_members WHERE player_id <> #{id} AND squad_id IN (SELECT squad_id FROM game_squad_members WHERE player_id = #{id})"
    end

    def self.kinds_sql(first_id, second_id)
      first_id, second_id = Integer(first_id), Integer(second_id)
      low, high = [ first_id, second_id ].minmax
      <<~SQL.squish
        SELECT EXISTS (SELECT 1 FROM game_friendships WHERE low_player_id = #{low} AND high_player_id = #{high}),
          EXISTS (SELECT 1 FROM game_squad_members mine JOIN game_squad_members theirs ON theirs.squad_id = mine.squad_id
            WHERE mine.player_id = #{first_id} AND theirs.player_id = #{second_id})
      SQL
    end

    def self.ids_of(*players) = players.map { it.respond_to?(:id) ? it.id : it }

    private_class_method :squadmates_since, :squadmate_since, :ids_for_sql, :kinds_sql, :ids_of, :friend_ids_sql, :squadmate_ids_sql
  end
end
