module BalanceChipHelper
  def phone_balance? = current_screen[:phone_balance].present? && shell_balance.present?

  def page_balance? = shell_balance.present? && native_top_bar? && !native_balance?

  def shell_balance
    return @shell_balance if defined?(@shell_balance)

    @shell_balance = (Game::Market::Balance.call(current_player) if current_player && Game::Market::MarketState.call.first_opened?)
  end
end
