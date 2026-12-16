class TradeMessagePolicy < ApplicationPolicy
  def create? = player? && !player.removed?
end
