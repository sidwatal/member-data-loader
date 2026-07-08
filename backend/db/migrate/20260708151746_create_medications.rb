class CreateMedications < ActiveRecord::Migration[8.1]
  def change
    create_table :medications do |t|
      t.string :member_id,  null: false
      t.string :medication, null: false
      t.string :code,       null: false
      t.string :dosage
      t.string :route
      t.string :frequency
      t.timestamps
    end

    add_index :medications, [:member_id, :code], unique: true
  end
end
