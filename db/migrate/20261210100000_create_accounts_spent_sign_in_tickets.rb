class CreateAccountsSpentSignInTickets < ActiveRecord::Migration[8.1]
  def change
    create_table :accounts_spent_sign_in_tickets do |t|
      t.string :nonce, null: false
      t.datetime :expires_at, null: false

      t.index :nonce, unique: true
      t.index :expires_at
    end
  end
end
