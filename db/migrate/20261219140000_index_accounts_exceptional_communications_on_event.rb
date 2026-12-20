class IndexAccountsExceptionalCommunicationsOnEvent < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :accounts_exceptional_communications, :event, unique: true, where: "event IS NOT NULL", algorithm: :concurrently
  end
end
