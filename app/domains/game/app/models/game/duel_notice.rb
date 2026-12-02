module Game
  # The one bell line a player holds for a deferred duel, rewritten as the duel moves.
  class DuelNotice < ApplicationRecord
    self.table_name = "game_duel_notices"

    KINDS = %w[received your_shot reminder to_launch lapsed finished].freeze

    belongs_to :duel, class_name: "Game::Duel"

    def self.follow(duel, seats)
      return unless duel.deferred?

      wanted = wanted_kinds(duel, seats)
      now = Time.current
      seats.each_value do |seat|
        next unless seat.player_id

        kind = wanted[seat.role]
        if kind
          upsert({ player_id: seat.player_id, duel_id: duel.id, kind:, noticed_at: now }, unique_by: %i[player_id duel_id])
        else
          where(player_id: seat.player_id, duel_id: duel.id).delete_all
        end
      end
    end

    def self.remind(duel, seats)
      seat = seats.fetch(duel.shooter.to_sym)
      upsert({ player_id: seat.player_id, duel_id: duel.id, kind: "reminder", noticed_at: Time.current }, unique_by: %i[player_id duel_id])
    end

    def self.wanted_kinds(duel, seats)
      case duel.state
      when "challenged" then seats[:opponent].status == "invited" ? { "opponent" => "received" } : {}
      when "accepted" then { "challenger" => "to_launch" }
      when "active" then { duel.shooter => "your_shot" }
      when "lapsed" then { "challenger" => "lapsed" }
      when "finished" then { "challenger" => "finished", "opponent" => "finished" }
      else {}
      end
    end
    private_class_method :wanted_kinds
  end
end
