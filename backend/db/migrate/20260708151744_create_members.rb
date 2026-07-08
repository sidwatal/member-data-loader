class CreateMembers < ActiveRecord::Migration[8.1]
  def change
    create_table :members do |t|
      t.string :member_id, null: false
      t.string :first_name, null: false
      t.string :last_name,  null: false
      t.date   :date_of_birth, null: false
      t.string :gender, null: false
      t.string :language
      t.string :phone, null: false
      t.string :address1, null: false
      t.string :address2
      t.string :city,  null: false
      t.string :state, null: false
      t.string :zip,   null: false
      t.string :email
      t.timestamps
    end

    add_index :members, :member_id, unique: true
  end
end
