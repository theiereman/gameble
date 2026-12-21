require "test_helper"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/squad_fixtures"

class StaffQueueJobTest < ActiveSupport::TestCase
  include ActionCable::TestHelper
  include ActiveJob::TestHelper
  include Friendships
  include SquadFixtures

  setup do
    @moderator = accounts_players(:moderator)
    @player = accounts_players(:player)
    @squad = build_squad_world.public_squad
    @squad.update_columns(name_review: "flagged", name_review_at: 1.hour.ago)
  end

  def received(player, locale = :en) = broadcasts(PlayerStream.name(player, locale)).map { Nokogiri::HTML5.fragment(ActiveSupport::JSON.decode(it)) }

  def template(fragment, target) = Nokogiri::HTML5.fragment(fragment.at_css("turbo-stream[action=update][target=#{target}] template").inner_html)

  test "each staff account receives its chip badge, its Back-office line and a signal on its private stream, the others nothing" do
    StaffQueueJob.perform_now

    fragment = received(@moderator).sole
    assert_equal "1", template(fragment, "player-menu-badge").at_css(".player-chip__badge").text
    line = template(fragment, "player-menu-staff-queue-badge")
    assert_equal "1", line.at_css(".menu-item__badge.menu-item__badge--alert[aria-hidden=true]").text
    assert_equal "1 item to review", line.at_css(".visually-hidden").text
    assert_equal "staff-queue-updated", fragment.at_css("turbo-stream[action=gameble-event]")["event"]
    assert_equal "1 élément à traiter", template(received(@moderator, :fr).sole, "player-menu-staff-queue-badge").at_css(".visually-hidden").text
    assert_empty broadcasts(PlayerStream.name(@player, :en))
  end

  test "the chip badge adds the staff account's own invitations and rewards to the queue" do
    invite!(@player, @moderator)
    StaffQueueJob.perform_now

    fragment = received(@moderator).sole
    assert_equal "2", template(fragment, "player-menu-badge").at_css(".player-chip__badge").text
    assert_equal "1", template(fragment, "player-menu-staff-queue-badge").at_css(".menu-item__badge").text
  end

  test "a demoted staff account stops receiving the count" do
    @moderator.update!(role: :player)
    StaffQueueJob.perform_now

    assert_empty broadcasts(PlayerStream.name(@moderator, :en))
    assert_equal 1, received(accounts_players(:administrator)).size
  end

  test "the count is read when the job runs" do
    Game::Squads::ConfirmNameFlag.new.call(staff: @moderator, squad_token: @squad.token, name_key: @squad.name_key).value!
    StaffQueueJob.perform_now

    fragment = received(@moderator).sole
    assert_empty template(fragment, "player-menu-badge").children, "hidden at zero"
    assert_empty template(fragment, "player-menu-staff-queue-badge").children, "hidden at zero"
  end

  test "the events that change what awaits staff enqueue it once after commit" do
    assert_enqueued_jobs 1, only: StaffQueueJob do
      Game::Squads::ConfirmNameFlag.new.call(staff: @moderator, squad_token: @squad.token, name_key: @squad.name_key).value!
    end
    assert_enqueued_jobs 1, only: StaffQueueJob do
      Game::Squads::DismissNameFlag.new.call(staff: @moderator, squad_token: @squad.token, name_key: @squad.name_key).value!
    end
    assert_enqueued_jobs 1, only: StaffQueueJob do
      Accounts::ReportPlayer.new.call(reporter: @player, reported: accounts_players(:administrator), reason: "cheating").value!
    end
  end

  test "a banned or a deleted staff account receives nothing" do
    banned = accounts_players(:administrator)
    banned.update_columns(banned_at: Time.current)
    deleted = create_player(steam_id: next_squad_steam_id, role: :moderator)
    Accounts::DeletePlayer.new.call(player: deleted).value!
    StaffQueueJob.perform_now

    assert_empty broadcasts(PlayerStream.name(banned, :en))
    assert_empty broadcasts(PlayerStream.name(deleted, :en))
    assert_equal 1, received(@moderator).size
  end

  StaffQueueStream::EVENTS.each do |event_class|
    test "#{event_class.name} enqueues the job once after commit" do
      assert_enqueued_jobs 1, only: StaffQueueJob do
        ActiveRecord::Base.transaction { StaffQueueStream.call(event_class.new) }
      end
    end
  end
end
