class AddEventToAccountsExceptionalCommunications < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts_exceptional_communications, :event, :string
  end
end
