# What a set of a season holds.
module SetReads
  # The card-season ids of the set `key` of `season`, in slot order.
  def set_members(season, key)
    set = Catalog::Set.find_by!(season_id: season.id, key:)
    Catalog::SetMembership.where(set_id: set.id).order(:position, :id).pluck(:card_season_id)
  end
end
