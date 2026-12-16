class TradeMessageReadPolicy < ApplicationPolicy
  def create? = player? && !player.removed?
end
