class ReleaseNotePolicy < ApplicationPolicy
  def index? = player?
  def view? = player?
end
