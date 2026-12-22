# Who can open each asset: "anyone", "signed_in" (any reader) or "groups"
# (its groups, in the reader extension's permissions). And the old
# extension's downloads, kept so that their addresses still work: a site
# moving from it already has the table, which gains the asset each became.
class AddAccessToAssets < ActiveRecord::Migration[8.0]
  def change
    add_column :assets, :access, :string, default: "anyone", null: false, if_not_exists: true
    create_table :downloads, if_not_exists: true do |t|
      t.string   :name
      t.text     :description
      t.string   :document_file_name
      t.string   :document_content_type
      t.integer  :document_file_size
      t.datetime :document_updated_at
      t.integer  :created_by_id
      t.integer  :updated_by_id
      t.integer  :lock_version
      t.timestamps null: true
    end
    add_column :downloads, :asset_id, :integer, if_not_exists: true
  end
end
