class TradePolicy < ApplicationPolicy
  def index? = player?
  def show? = player?
  def faces? = player?
  def new? = player?
  def create? = player?
  def counter? = player?
  def accept? = player?
  def decline? = player?
  def cancel? = player?
  def duel? = player?
  def accept_duel? = player?
  def refuse_duel? = player?
  def withdraw_duel? = player?
end
