module DuelBoardHelper
  def duel_face_title(face) = face.card&.title.to_s

  def duel_face_label(face, side)
    t("duels.shooting.face_label", title: duel_face_title(face), attack: face.attack, defence: face.defence, side: t("duels.shooting.sides.#{side}"))
  end

  def duel_badges(figures)
    figures.badges.filter_map { t("duels.shooting.badges.#{it}", default: nil) }.map { " · #{it}" }.join
  end

  def duel_figures_line(title, figures)
    return t("duels.shooting.figures_exposed", title:, damage: figures.damage) + duel_badges(figures) if figures.badges.include?(:exposed)

    t("duels.shooting.figures", title:, percent: figures.chance_percent, damage: figures.damage, riposte: figures.riposte) + duel_badges(figures)
  end

  def duel_card_actions = "click->duel-card#click pointerdown->duel-card#down pointermove->duel-card#move pointerup->duel-card#up pointercancel->duel-card#abort"

  def duel_shot_outcome(entry)
    return t("duels.shooting.outcome.hit_destroyed") if entry.hit && entry.damage.zero?
    return t("duels.shooting.outcome.hit", damage: entry.damage) if entry.hit
    return t("duels.shooting.outcome.miss_riposte", riposte: entry.riposte) if entry.riposte.positive?

    t("duels.shooting.outcome.miss")
  end

  def duel_entry_line(entry, name)
    shooter = entry.mine ? t("duels.shooting.you") : name
    return t("duels.shooting.journal.pass", name: shooter) if entry.pass

    t("duels.shooting.journal.shot", name: shooter, card: duel_face_title(entry.card), target: entry.target ? duel_face_title(entry.target) : t("duels.shooting.exposed_target"),
      percent: entry.chance_percent, outcome: duel_shot_outcome(entry))
  end

  def duel_log_row(entry)
    tag.span(class: "duel-log", aria: { hidden: true }) do
      next tag.span(t("duels.shooting.journal.pass_word"), class: "duel-log__word") if entry.pass

      safe_join([ duel_log_matchup(entry), tag.span(t("duels.shooting.figure.chance", percent: entry.chance_percent), class: "duel-log__chance"),
        tag.span(t(entry.hit ? "duels.shooting.figure.hit_word" : "duels.shooting.figure.miss_word"), class: "duel-log__word"), duel_log_loss(entry) ])
    end
  end

  def duel_log_matchup(entry)
    target = entry.target ? "#{t("cards.face.defence")} #{entry.target.defence}" : t("duels.shooting.journal.exposed_short")
    tag.span("#{t("cards.face.attack")} #{entry.card.attack} ▸ #{target}", class: "duel-log__matchup")
  end

  def duel_log_loss(entry)
    amount = entry.hit ? entry.damage : entry.riposte
    owner = entry.hit == entry.mine ? "theirs" : "mine"
    tag.span(class: "duel-plate__loss duel-log__loss", data: { owner:, zero: amount.zero? }) { safe_join([ tag.i(class: "duel-plate__swatch"), "−#{amount}" ]) }
  end

  def duel_banner(board)
    name = duel_opponent_name(board)
    return duel_ending_line(board) if board.over?
    turn = board.my_turn? ? t("duels.shooting.banner.your_turn") : t("duels.shooting.banner.their_turn", name:)
    board.last_entry ? "#{duel_last_line(board, name)} · #{turn}" : turn
  end

  def duel_ending_line(board)
    key = board.ending == :absence ? "absence_#{board.outcome}" : board.ending
    t("duels.shooting.ending.#{key}")
  end

  def duel_last_line(board, name)
    entry = board.last_entry
    return duel_entry_line(entry, name) unless entry.pass

    side = entry.mine ? board.mine : board.theirs
    t("duels.shooting.turn_passed", count: side.passes, max: Game::DuelRules::V2::MAX_PASSES)
  end

  def duel_plate_row(kind, word, name, owner, amount)
    loss = amount.positive? ? t("duels.shooting.figure.loss", name:, amount:) : t("duels.shooting.figure.no_loss", name:)
    tag.span(class: [ kind, "duel-plate__row" ]) do
      safe_join([ tag.span(word, class: "duel-plate__word"), " ",
        tag.span(class: "duel-plate__loss", data: { owner:, zero: amount.zero? }) { safe_join([ tag.i(class: "duel-plate__swatch"), loss ]) } ])
    end
  end

  def duel_turn(board)
    return "none" if board.over?

    board.my_turn? ? "mine" : "theirs"
  end

  def duel_clock_seconds(seconds) = t("duels.shooting.clock.seconds", seconds:)

  def duel_zero_name(board, name) = board.outcome == :win ? name : t("duels.shooting.you")

  def duel_shot_word(entry) = entry.hit ? t("duels.shooting.result.hit") : t("duels.shooting.result.miss")

  def duel_opponent_name(board) = board.bot? ? t("duels.shooting.bot") : duel_plain_name(board.opponent)
end
