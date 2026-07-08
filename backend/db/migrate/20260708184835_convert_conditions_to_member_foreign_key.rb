class ConvertConditionsToMemberForeignKey < ActiveRecord::Migration[8.1]
  def up
    remove_index :conditions, [:member_id, :code], unique: true
    remove_column :conditions, :member_id
    add_reference :conditions, :member, null: false, foreign_key: true, index: false
    add_index :conditions, [:member_id, :code], unique: true
  end

  def down
    remove_index :conditions, [:member_id, :code], unique: true
    remove_reference :conditions, :member, foreign_key: true
    add_column :conditions, :member_id, :string, null: false
    add_index :conditions, [:member_id, :code], unique: true
  end
end
