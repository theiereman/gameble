class AddGeneratedToAccountsExceptionalCommunications < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts_exceptional_communications, :generated, :boolean, null: false, default: false
  end
end
