module Game
  module Squads
    # Opens a week's round and returns its pairs: the squads with at least two active members in a seeded shuffle, the ones
    # that sat out last week first, each avoiding last week's opponent. The squads it cannot pair are written as sit-outs.
    class StartRound < ApplicationOperation
      def call(starts_at:)
        transaction do
          SquadWarRound.insert({ starts_at:, created_at: Time.current }, unique_by: :starts_at)
          candidates = Squad.live.where.not(id: SquadWarSide.where(starts_at:).select(:squad_id)).where.not(id: SquadSitOut.where(starts_at:).select(:squad_id)).order(:id).to_a
          next [] if candidates.empty?

          counts = active_counts(candidates, starts_at)
          eligible, ineligible = candidates.partition { counts[it.id].to_i >= ACTIVE_MEMBERS_NEEDED }
          pairs, odd = pair_up(prioritise(eligible, starts_at), last_opponents(starts_at))
          sit_out(ineligible, :ineligible, starts_at)
          sit_out(odd, :odd, starts_at)
          step publish(SquadRoundStarted.new(data: { starts_at: starts_at.iso8601, paired: pairs.size, sat_out: ineligible.size + odd.size }), stream_name: "Game::SquadWars")
          pairs
        end
      end

      private

      def active_counts(candidates, starts_at)
        SquadMember.where(squad_id: candidates.map(&:id), joined_at: ..starts_at, player_id: ActiveMembers.as_of(starts_at)).group(:squad_id).count
      end

      def prioritise(squads, starts_at)
        shuffled = squads.shuffle(random: Random.new(starts_at.to_i))
        sat_out = SquadSitOut.where(starts_at: starts_at - SquadWar::DURATION).pluck(:squad_id)
        shuffled.partition { sat_out.include?(it.id) }.flatten
      end

      def last_opponents(starts_at)
        sides = SquadWarSide.where(starts_at: starts_at - SquadWar::DURATION).pluck(:war_id, :squad_id).group_by(&:first)
        sides.values.each_with_object({}) do |(first, second), opponents|
          next unless second

          opponents[first.last] = second.last
          opponents[second.last] = first.last
        end
      end

      def pair_up(squads, opponents)
        remaining = squads.dup
        pairs = []
        while remaining.size > 1
          first = remaining.shift
          partner = remaining.find { opponents[first.id] != it.id } || remaining.first
          remaining.delete(partner)
          pairs << [ first, partner ]
        end
        [ separate_rematches(pairs, opponents), remaining ]
      end

      def separate_rematches(pairs, opponents)
        rematch = ->(a, b) { opponents[a.id] == b.id }
        pairs.each_index do |index|
          next unless rematch.call(*pairs[index])

          swap = pairs.each_index.lazy.reject { it == index }.filter_map { |other| fresh_pairing(pairs[index], pairs[other], rematch)&.then { |fresh| [ other, fresh ] } }.first
          pairs[index], pairs[swap.first] = swap.last if swap
        end
        pairs
      end

      def fresh_pairing(rematched, other, rematch)
        x, y = rematched
        u, v = other
        [ [ [ x, u ], [ y, v ] ], [ [ x, v ], [ y, u ] ] ].find { |pairing| pairing.none? { rematch.call(*it) } }
      end

      def sit_out(squads, reason, starts_at)
        return if squads.empty?

        SquadSitOut.insert_all(squads.map { { squad_id: it.id, starts_at:, reason: reason.to_s, created_at: Time.current } }, unique_by: %i[squad_id starts_at])
      end
    end
  end
end
