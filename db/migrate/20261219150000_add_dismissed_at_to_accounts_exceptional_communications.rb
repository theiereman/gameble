class AddDismissedAtToAccountsExceptionalCommunications < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts_exceptional_communications, :dismissed_at, :datetime
  end
end
