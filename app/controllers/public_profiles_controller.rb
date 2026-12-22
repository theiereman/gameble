class PublicProfilesController < ApplicationController
  include PublicRead
  include CollectionGridLoading
  include SetBoardLoading
  include SetAlbumLoading
  include CustomSetFaces
  include ProfileLoading
  include FortunePeriod
  include OwnMetricsLoading
  include GoalControlLoading

  helper_method :goal_marks

  before_action :authorize_page
  before_action :load_owner

  def show
    @fortune = Game::FortuneStanding.call(@owner, period: fortune_period(params[:fortune]))
    return render(partial: "public_profiles/fortune", locals: { owner: @owner, fortune: @fortune }) if fortune_tab_request?

    load_profile(@owner)
    load_own_metrics(@owner)
    @stage_back = Game::CardBackCatalog.find(Game::CardBackCatalog.active_key(@owner))
    @duel_record = Game::DuelRecord.call(@owner)
    @duel_feats = Game::DuelFeats.call(@owner)
    @owner_title = Game::WornTitle.call(@owner)
    load_relation
  end

  def summary
    @owner_title = Game::WornTitle.call(@owner)
    @fortune = Game::FortuneStanding.call(@owner, period: :week)
    @rarities = Game::HeldGames.by_rarity(@owner)
    load_relation
  end

  def set
    load_set_album(Catalog::PublishedSeason.call, owner: @owner, own: false)
  end

  def custom_set
    @season = Catalog::PublishedSeason.call
    @custom_set = Game::SharedCustomSets.seen_by(card_holder, @owner, params[:set_token])
    raise ActiveRecord::RecordNotFound if @season.nil? || @custom_set.nil?

    editions = Game::HeldGames.editions(card_holder, card_ids: @custom_set.card_ids, season: @season)
    @standing = @custom_set.to_set_standing
    load_album_slots(custom_set_members(@custom_set.card_ids, editions), editions, viewing_owner: (current_player if card_holder == current_player))
    @followers = Game::CustomSetFollowers.count(@custom_set.token)
    load_follow if followable?
  end

  def collection
    @season = Catalog::PublishedSeason.call
    return if @season.nil?

    @grid = collection_grid(@season, params)
    load_summary
    load_grid(@grid)
    load_set_filter(@grid)
  end

  private
    def fortune_tab_request?
      turbo_frame_request_id == "profile-fortune"
    end

    def grid_owner
      @owner
    end

    def grid_another?
      true
    end

    def authorize_page
      authorize :page, :show?
    end

    def load_owner
      @owner = Accounts::PlayerByToken.call(params[:token])
      return if Game::ProfileAccess.visible?(current_player, @owner)

      render "public_profiles/unavailable", status: :not_found
    end

    def card_holder
      @author_cards = params[:cards_of] == "author"
      @author_cards || current_player.nil? ? @owner : current_player
    end

    def followable?
      @followable = current_player.present? && current_player != @owner && Game::ProfileAccess.visible?(current_player, @owner, staff_sees_all: false)
    end

    def load_follow
      @followed = Game::FollowedCustomSets.follows?(current_player, @custom_set.token)
      load_goal_control({ custom_set: @custom_set.token }, targets: goal_marks.targets) if @followed
      own_set = @author_cards ? Game::SharedCustomSets.seen_by(current_player, @owner, @custom_set.token) : @custom_set
      @goal_complete = own_set.to_set_standing.complete?
    end

    def load_relation
      return unless Game::ProfileAccess.visible?(current_player, @owner, staff_sees_all: false)

      @relation = Game::ProfileRelation.call(current_player, @owner)
    end
end
