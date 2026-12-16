# The communications staff add to the hub area beside the daily library: shown for a time, or again and again on a repeat.
class CreateAccountsExceptionalCommunications < ActiveRecord::Migration[8.1]
  def change
    create_table :accounts_exceptional_communications do |t|
      t.string :token, null: false, index: { unique: true }
      t.text :text_fr, null: false
      t.text :text_en, null: false
      t.date :starts_on
      t.date :ends_on
      t.integer :repeat_every_days
      t.integer :repeat_for_days
      t.date :repeat_until
      t.datetime :published_at
      t.timestamps

      t.check_constraint "char_length(text_fr) BETWEEN 1 AND 280 AND char_length(text_en) BETWEEN 1 AND 280",
        name: "accounts_exceptional_communications_text_length_check"
      t.check_constraint "(repeat_every_days IS NULL) = (repeat_for_days IS NULL)",
        name: "accounts_exceptional_communications_repeat_pair_check"
      t.check_constraint "repeat_for_days IS NULL OR repeat_for_days BETWEEN 1 AND repeat_every_days",
        name: "accounts_exceptional_communications_repeat_span_check"
      t.check_constraint "repeat_every_days IS NULL OR (starts_on IS NOT NULL AND ends_on IS NULL AND repeat_every_days <= 3650)",
        name: "accounts_exceptional_communications_repeat_schedule_check"
      t.check_constraint "ends_on IS NULL OR starts_on IS NULL OR ends_on >= starts_on",
        name: "accounts_exceptional_communications_ends_after_start_check"
    end
  end
end
