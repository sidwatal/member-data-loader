class CreateConditions < ActiveRecord::Migration[8.1]
  def change
    create_table :conditions do |t|
      t.string  :member_id, null: false
      t.string  :diagnosis, null: false
      t.string  :code,      null: false
      t.boolean :active,    null: false, default: false
      t.timestamps
    end

    add_index :conditions, [:member_id, :code], unique: true
  end
end
