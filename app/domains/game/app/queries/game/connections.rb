module Game
  module Connections
    KINDS = %i[friend squadmate].freeze

    def self.connected?(first, second) = kind(first, second).present?

    def self.kind(first, second)
      first_id, second_id = ids_of(first, second)
      return if first_id.nil? || second_id.nil? || first_id == second_id

      kinds = []
      kinds << :friend if friends?(first_id, second_id)
      kinds << :squadmate if squadmate_ids(first_id).include?(second_id)
      kinds.size == 2 ? :both : kinds.first
    end

    def self.among(viewer, player_ids)
      return [] if viewer.nil?

      wanted = player_ids.uniq - [ viewer.id ]
      return [] if wanted.empty?

      ids_for(viewer) & wanted
    end

    def self.ids_for(player, kinds: KINDS)
      return [] if player.nil?

      ids = []
      ids.concat(Friendship.other_ids(player.id)) if kinds.include?(:friend)
      ids.concat(squadmate_ids(player.id)) if kinds.include?(:squadmate)
      ids.uniq
    end

    def self.since(first, second)
      first_id, second_id = ids_of(first, second)
      return if first_id.nil? || second_id.nil? || first_id == second_id

      low, high = [ first_id, second_id ].minmax
      Friendship.where(low_player_id: low, high_player_id: high).pick(:created_at)
    end

    def self.since_by_id(player)
      Friendship.of(player.id).pluck(:low_player_id, :high_player_id, :created_at)
        .to_h { |low, high, created_at| [ low == player.id ? high : low, created_at ] }
    end

    def self.scope(player)
      Friendship.of(player.id)
        .select(Arel.sql(format("CASE WHEN low_player_id = %d THEN high_player_id ELSE low_player_id END", player.id)))
    end

    def self.squadmate_ids(_player_id) = []

    def self.friends?(first_id, second_id)
      low, high = [ first_id, second_id ].minmax
      Friendship.exists?(low_player_id: low, high_player_id: high)
    end

    def self.ids_of(*players) = players.map { it.respond_to?(:id) ? it.id : it }

    private_class_method :friends?, :ids_of
  end
end
