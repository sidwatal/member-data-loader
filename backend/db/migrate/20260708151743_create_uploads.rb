class CreateUploads < ActiveRecord::Migration[8.1]
  def change
    create_table :uploads do |t|
      t.string :file_name, null: false
      t.string :file_type, null: false
      t.timestamps
    end
  end
end
