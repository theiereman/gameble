require "test_helper"

class Accounts::ExceptionalCommunicationsTest < ActiveSupport::TestCase
  DAY = Time.utc(2026, 12, 20)

  setup do
    @administrator = accounts_players(:administrator)
  end

  def event_store = Rails.configuration.event_store

  def create(text_fr: "Maintenance ce soir", text_en: "Maintenance tonight", published: true, **schedule)
    Accounts::CreateExceptionalCommunication.new.call(staff: @administrator, text_fr:, text_en:, published:, **schedule)
  end

  def shown(time, locale: :en) = Accounts::DirectionCommunication.at(time, locale:)

  def exceptional?(time) = shown(time).key.start_with?("exceptional:")

  test "a communication is saved with both texts squeezed, publishing its creation" do
    communication = create(text_fr: "  Maintenance\n ce soir ", starts_on: "2026-12-20").value!

    assert_equal "Maintenance ce soir", communication.text_fr
    assert_equal "Maintenance tonight", communication.text(:en)
    assert_equal Date.new(2026, 12, 20), communication.starts_on
    assert_equal 24, communication.token.length
    event = event_store.read.stream(Accounts::ExceptionalCommunication.stream_name).last
    assert_kind_of Accounts::ExceptionalCommunicationCreated, event
    assert_equal({ communication_id: communication.id, staff_id: @administrator.id, published: true }, event.data)
  end

  test "a text missing, blank or over the limit saves nothing" do
    [ { text_fr: " " }, { text_en: nil }, { text_en: "x" * 281 } ].each do |texts|
      assert_no_difference -> { Accounts::ExceptionalCommunication.count } do
        assert_equal :invalid_communication_text, create(**texts).failure
      end
    end
    assert create(text_en: "x" * 280).success?
  end

  test "an incoherent schedule saves nothing" do
    [
      { starts_on: "2026-12-20", ends_on: "2026-12-19" },
      { starts_on: "2026-12-20", repeat_every_days: 7 },
      { starts_on: "2026-12-20", repeat_for_days: 2 },
      { starts_on: "2026-12-20", repeat_every_days: 2, repeat_for_days: 3 },
      { starts_on: "2026-12-20", repeat_every_days: 0, repeat_for_days: 0 },
      { starts_on: "2026-12-20", repeat_every_days: 7, repeat_for_days: 0 },
      { repeat_every_days: 7, repeat_for_days: 2 },
      { starts_on: "2026-12-20", ends_on: "2026-12-30", repeat_every_days: 7, repeat_for_days: 2 },
      { starts_on: "2026-12-20", repeat_until: "2026-12-30" },
      { repeat_until: "2026-12-30" },
      { starts_on: "2026-12-20", repeat_every_days: 7, repeat_for_days: 2, repeat_until: "2026-12-19" },
      { starts_on: "20/12/2026" },
      { starts_on: "2026-02-31" },
      { starts_on: "2026-12-20", repeat_every_days: "weekly", repeat_for_days: 2 }
    ].each do |schedule|
      assert_no_difference -> { Accounts::ExceptionalCommunication.count } do
        assert_equal :invalid_communication_schedule, create(**schedule).failure, schedule.inspect
      end
    end
    assert create(starts_on: Date.new(2026, 12, 20), repeat_every_days: "7", repeat_for_days: "7").success?
  end

  test "it shows only in the 06:00 and 18:00 windows, from its first day to its last" do
    create(starts_on: "2026-12-20", ends_on: "2026-12-21")

    assert_not exceptional?(DAY - 1.second)
    assert_not exceptional?(DAY)
    assert_not exceptional?(DAY + 5.hours + 59.minutes + 59.seconds)
    assert exceptional?(DAY + 6.hours)
    assert exceptional?(DAY + 11.hours + 59.minutes + 59.seconds)
    assert_not exceptional?(DAY + 12.hours)
    assert_not exceptional?(DAY + 17.hours + 59.minutes + 59.seconds)
    assert exceptional?(DAY + 18.hours)
    assert exceptional?(DAY + 1.day + 18.hours + 59.minutes)
    assert_not exceptional?(DAY + 2.days + 6.hours)
  end

  test "it shows its text in the locale under its token" do
    communication = create(starts_on: "2026-12-20").value!

    assert_equal "exceptional:#{communication.token}", shown(DAY + 6.hours).key
    assert_equal "Maintenance tonight", shown(DAY + 6.hours, locale: :en).text
    assert_equal "Maintenance ce soir", shown(DAY + 6.hours, locale: :fr).text
  end

  test "without a first day it starts when published, and lasts until its last day" do
    published_at = DAY + 7.hours
    travel_to(published_at) { create(ends_on: "2026-12-20") }

    assert_not exceptional?(DAY + 6.hours)
    assert exceptional?(DAY + 18.hours)
    assert_not exceptional?(DAY + 1.day + 6.hours)
  end

  test "a repeat shows on its days and never in between, until its last return" do
    create(starts_on: "2026-12-20", repeat_every_days: 7, repeat_for_days: 2, repeat_until: "2027-01-03")

    shown_offsets = [ 0, 1, 7, 8, 14, 15 ]
    (0..22).each do |offset|
      assert_equal shown_offsets.include?(offset), exceptional?(DAY + offset.days + 18.hours), "day #{offset}"
    end
    assert_equal true, exceptional?(DAY + 15.days + 6.hours)
    assert_equal false, exceptional?(DAY + 21.days + 6.hours)
  end

  test "a repeat without a last return goes on for ever" do
    create(starts_on: "2026-12-20", repeat_every_days: 7, repeat_for_days: 1)

    assert exceptional?(DAY + 700.days + 6.hours)
    assert_not exceptional?(DAY + 701.days + 6.hours)
  end

  test "of two active, the later activation shows, and the other returns when it ends or is withdrawn" do
    earlier = create(text_en: "Earlier", starts_on: "2026-12-20").value!
    later = create(text_en: "Later", starts_on: "2026-12-22", ends_on: "2026-12-23").value!

    assert_equal "Earlier", shown(DAY + 1.day + 6.hours).text
    assert_equal "Later", shown(DAY + 2.days + 6.hours).text
    assert_equal "Earlier", shown(DAY + 4.days + 6.hours).text

    Accounts::WithdrawExceptionalCommunication.new.call(staff: @administrator, communication: later).value!
    assert_equal "Earlier", shown(DAY + 2.days + 6.hours).text
    assert earlier.reload.published?
  end

  test "a tie in activation goes to the latest created" do
    create(text_en: "First", starts_on: "2026-12-20")
    create(text_en: "Second", starts_on: "2026-12-20")

    assert_equal "Second", shown(DAY + 6.hours).text
  end

  test "a staff communication shows before a generated one, whichever started last" do
    create(text_en: "Staff", starts_on: "2026-12-20", ends_on: "2026-12-21")
    create(text_en: "Generated", starts_on: "2026-12-21").value!.update_columns(generated: true)

    assert_equal "Staff", shown(DAY + 1.day + 6.hours).text
    assert_equal "Generated", shown(DAY + 2.days + 6.hours).text
  end

  test "a communication never published or withdrawn never shows" do
    draft = create(published: false, starts_on: "2026-12-20").value!
    assert_not exceptional?(DAY + 6.hours)

    Accounts::PublishExceptionalCommunication.new.call(staff: @administrator, communication: draft).value!
    assert exceptional?(DAY + 6.hours)

    Accounts::WithdrawExceptionalCommunication.new.call(staff: @administrator, communication: draft).value!
    assert_not exceptional?(DAY + 6.hours)
  end

  test "the daily rotation reads the same with or without exceptional communications" do
    times = (0..40).map { |step| DAY + (step * 6).hours }
    before = times.map { Accounts::DirectionCommunication.daily_at(it, locale: :en) }

    create(starts_on: "2026-12-20")
    create(starts_on: "2026-12-21", repeat_every_days: 2, repeat_for_days: 1)

    assert_equal before, times.map { Accounts::DirectionCommunication.daily_at(it, locale: :en) }
    assert_equal Accounts::DirectionCommunication.daily_at(DAY, locale: :en), shown(DAY)
  end

  test "publishing and withdrawing each publish an event, and refuse a second time" do
    communication = create(published: false).value!

    assert_equal :communication_not_published, Accounts::WithdrawExceptionalCommunication.new.call(staff: @administrator, communication:).failure
    Accounts::PublishExceptionalCommunication.new.call(staff: @administrator, communication:).value!
    assert_equal :communication_already_published, Accounts::PublishExceptionalCommunication.new.call(staff: @administrator, communication:).failure
    Accounts::WithdrawExceptionalCommunication.new.call(staff: @administrator, communication:).value!

    kinds = event_store.read.stream(Accounts::ExceptionalCommunication.stream_name).map(&:class)
    assert_equal [ Accounts::ExceptionalCommunicationCreated, Accounts::ExceptionalCommunicationPublished, Accounts::ExceptionalCommunicationWithdrawn ], kinds
  end

  test "an edit rewrites texts and schedule, publishing its event, and refuses bad input" do
    communication = create.value!

    Accounts::EditExceptionalCommunication.new.call(staff: @administrator, communication:, text_fr: "Corrigé", text_en: "Fixed", starts_on: "2026-12-25").value!

    assert_equal "Fixed", communication.reload.text_en
    assert_equal Date.new(2026, 12, 25), communication.starts_on
    assert_kind_of Accounts::ExceptionalCommunicationEdited, event_store.read.stream(Accounts::ExceptionalCommunication.stream_name).last
    assert_equal :invalid_communication_text, Accounts::EditExceptionalCommunication.new.call(staff: @administrator, communication:, text_fr: "", text_en: "x").failure
    assert_equal :communication_not_found, Accounts::EditExceptionalCommunication.new.call(staff: @administrator, communication: nil, text_fr: "a", text_en: "b").failure
  end
end
