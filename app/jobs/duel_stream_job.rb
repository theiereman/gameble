class DuelStreamJob < ApplicationJob
  queue_as :duels

  def perform(duel_id, presence: false)
    duel = Game::Duel.includes(:seats, :shots).find_by(id: duel_id)
    return unless duel&.shooting? && duel.started?

    humans = Accounts::PlayersById.call(duel.seats.filter_map(&:player_id)).reject(&:bot?).map(&:id)
    duel.seats.select { humans.include?(it.player_id) }.each do |seat|
      I18n.available_locales.each do |locale|
        I18n.with_locale(locale) do
          broadcast(seat, DuelBoard.new(duel, seat, locale:), presence:)
        end
      end
    end
  end

  private

  def broadcast(seat, board, presence:)
    streamables = DuelStream.streamables(seat.stream_key)
    Turbo::StreamsChannel.broadcast_replace_to(*streamables, target: "duel-board", partial: "duels/board", locals: { board: })
    Turbo::StreamsChannel.broadcast_replace_to(*streamables, target: "duel-presence", partial: "duels/presence", locals: { board: }) if presence
  end
end
