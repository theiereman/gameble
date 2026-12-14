module Game
  class AwardSeats < ApplicationOperation
    def call(season:, from: previous_publication(season), to: season.published_at)
      transaction do
        seats = step award(season, from, to)
        dethroned = dethroned(season.number, seats.values)
        step publish(SeatsAwarded.new(data: { season_number: season.number, seats:, dethroned: }), stream_name: SeatsAwarded::STREAM)
        seats
      end
    end

    private

    def award(season, from, to)
      race = SeatRace.call(from:, to:)
      seats = Services::KEYS.to_h { [ it, race.fetch(it).first&.player_id ] }
      now = Time.current
      rows = seats.map { |service, player_id| { service:, season_number: season.number, player_id:, created_at: now, updated_at: now } }
      inserted = ServiceSeat.insert_all(rows, unique_by: [ :service, :season_number ], record_timestamps: false).rows
      inserted.size == rows.size ? Success(seats) : Failure(:already_awarded)
    end

    def previous_publication(season)
      Catalog::SeasonFacts.call.published.where(number: ...season.number).order(number: :desc).pick(:published_at)
    end

    def dethroned(season_number, holders)
      previous = ServiceSeat.where(season_number: ...season_number).maximum(:season_number)
      return [] unless previous

      ServiceSeat.where(season_number: previous).where.not(player_id: nil).distinct.order(:player_id).pluck(:player_id) - holders
    end
  end
end
