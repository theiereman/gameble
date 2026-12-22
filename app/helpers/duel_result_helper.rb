module DuelResultHelper
  def duel_opponent_name(result) = result.bot? ? t("duels.shooting.bot") : duel_plain_name(result.opponent)

  def duel_ending_line(result)
    key = result.ending == :absence ? "absence_#{result.outcome}" : result.ending
    t("duels.shooting.ending.#{key}")
  end
end
