class AddTitleKeyToCatalogCardTexts < ActiveRecord::Migration[8.1]
  def change
    safety_assured do
      add_column :catalog_card_texts, :title_key, :virtual, type: :string, stored: true, as:
        "btrim(regexp_replace(translate(lower(title), 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ''’‘ʼ´`™®©.', 'aaaaaaceeeeiiiinooooouuuuyy'), '[^[:alnum:]]+', ' ', 'g'))"
    end
  end
end
