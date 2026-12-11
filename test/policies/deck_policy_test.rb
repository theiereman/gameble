require "test_helper"
require_relative "../support/decks"

class DeckPolicyTest < ActiveSupport::TestCase
  include Decks
  def policy_for(role, record = :deck)
    DeckPolicy.new(role == :visitor ? nil : accounts_players(role), record)
  end

  test "a visitor may not open the editor, make a deck nor take a card out of their decks" do
    %i[new? create? collection?].each { assert_not policy_for(:visitor).public_send(it) }
  end

  [ :player, :moderator, :administrator ].each do |role|
    test "a #{role} may open the editor, make a deck and take a card out of their decks" do
      %i[new? create? collection?].each { assert policy_for(role).public_send(it) }
    end
  end

  test "only its owner may open, change or delete a deck, staff included" do
    deck = new_deck(accounts_players(:player), name: "Vieux briscards")

    %i[show? update? destroy?].each do |query|
      assert policy_for(:player, deck).public_send(query)
      assert_not policy_for(:moderator, deck).public_send(query)
      assert_not policy_for(:administrator, deck).public_send(query)
      assert_not policy_for(:visitor, deck).public_send(query)
      assert_not policy_for(:player).public_send(query)
    end
  end
end
