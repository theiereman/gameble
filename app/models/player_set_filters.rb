PlayerSetFilters = Data.define(:query, :friends, :followed, :sort) do
  def self.from(params)
    query = params[:q].is_a?(String) ? SetSearch.clean(params[:q]) : ""
    sort = Game::ListedCustomSets::SORTS.include?(params[:sort]) ? params[:sort] : Game::ListedCustomSets::POPULAR
    new(query:, friends: params[:friends] == "1", followed: params[:followed] == "1", sort:)
  end

  def any? = friends || followed || query.present?

  def address(sort: self.sort)
    { q: query.presence, friends: ("1" if friends), followed: ("1" if followed), sort: (sort unless sort == Game::ListedCustomSets::POPULAR) }.compact
  end
end
