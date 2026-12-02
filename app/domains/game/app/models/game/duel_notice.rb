module Game
  # The one bell line a player holds for a deferred duel, rewritten as the duel moves.
  class DuelNotice < ApplicationRecord
    self.table_name = "game_duel_notices"

    belongs_to :duel, class_name: "Game::Duel"

    def self.follow(duel, seats)
      return unless duel.deferred?

      wanted = wanted_kinds(duel, seats)
      now = Time.current
      seats.each_value do |seat|
        next unless seat.player_id

        kind = wanted[seat.role]
        if kind
          write(seat.player_id, duel, kind, now)
        else
          where(player_id: seat.player_id, duel_id: duel.id).delete_all
        end
      end
    end

    def self.remind(duel, seats)
      seat = seats.fetch(duel.shooter.to_sym)
      write(seat.player_id, duel, "reminder", Time.current)
    end

    def self.write(player_id, duel, kind, noticed_at)
      upsert({ player_id:, duel_id: duel.id, kind:, noticed_at: }, unique_by: %i[player_id duel_id])
    end
    private_class_method :write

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
