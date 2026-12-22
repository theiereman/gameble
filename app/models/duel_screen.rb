class DuelScreen
  Reveal = Data.define(:number, :outcome, :mine, :theirs, :called, :stat, :direction, :score, :other_score, :decided_on_value,
    :automatic) do
    def caller_card = called ? mine : theirs

    def answer_card = called ? theirs : mine
  end

  attr_reader :view

  delegate :mine, :theirs, to: :view

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @locale = locale
    @view = Game::RoundsSeatView.call(duel, seat)
  end

  def finished? = view.state == :finished

  def viewer = @viewer ||= Accounts::PlayerById.call(@seat.player_id)

  def opponent
    return @opponent if defined?(@opponent)

    other = @duel.seats.find { it.role != @seat.role }
    @opponent = other&.player_id && Accounts::PlayerById.call(other.player_id)
  end

  def card_view(card) = card_views.fetch(card.card_season_id)

  def title(card) = card_views[card.card_season_id]&.title.to_s

  def score = mine.score

  def other_score = theirs.score

  def margin_gap = mine.margin - theirs.margin

  def outcome
    case view.result
    when nil then nil
    when :draw then :draw
    when mine.role then :win
    else :loss
    end
  end

  def forfeited? = @duel.forfeited_by.present?

  def forfeited_by_me? = @duel.forfeited_by == @seat.role

  def decided_on_margin? = finished? && !forfeited? && score == other_score && view.result != :draw

  def spent_before(reveal) = reveals.select { it.number < reveal.number && it.called == reveal.called }.map(&:stat)

  def reveals
    @reveals ||= begin
      won = Hash.new(0)
      view.rounds.map do |played|
        won[played.winner] += 1
        reveal_of(played, won)
      end
    end
  end

  private
    def card_views
      @card_views ||= Catalog::CardViews.call((mine.deck + theirs.deck).map(&:card_season_id), locale: @locale)
    end

    def reveal_of(played, won)
      called = played.caller == mine.role
      Reveal.new(number: played.number, outcome: round_outcome(played.winner), stat: played.stat, direction: played.direction,
        mine: called ? played.caller_card : played.answer_card, theirs: called ? played.answer_card : played.caller_card, called:,
        score: won[mine.role], other_score: won[theirs.role], decided_on_value: played.decided_on_value,
        automatic: played.caller_automatic || played.answer_automatic)
    end

    def round_outcome(winner)
      case winner
      when nil then :drawn
      when mine.role then :won
      else :lost
      end
    end
end
