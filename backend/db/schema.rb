# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_07_08_215809) do
  create_table "conditions", force: :cascade do |t|
    t.boolean "active", default: false, null: false
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.string "diagnosis", null: false
    t.string "member_external_id", null: false
    t.integer "member_id"
    t.datetime "updated_at", null: false
    t.index ["member_external_id", "code"], name: "index_conditions_on_member_external_id_and_code", unique: true
    t.index ["member_id"], name: "index_conditions_on_member_id"
  end

  create_table "medications", force: :cascade do |t|
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.string "dosage"
    t.string "frequency"
    t.string "medication", null: false
    t.string "member_external_id", null: false
    t.integer "member_id"
    t.string "route"
    t.datetime "updated_at", null: false
    t.index ["member_external_id", "code"], name: "index_medications_on_member_external_id_and_code", unique: true
    t.index ["member_id"], name: "index_medications_on_member_id"
  end

  create_table "members", force: :cascade do |t|
    t.string "address1", null: false
    t.string "address2"
    t.string "city", null: false
    t.datetime "created_at", null: false
    t.date "date_of_birth", null: false
    t.string "email"
    t.string "first_name", null: false
    t.string "gender", null: false
    t.string "language"
    t.string "last_name", null: false
    t.datetime "loaded_at", null: false
    t.string "member_external_id", null: false
    t.string "phone", null: false
    t.string "state", null: false
    t.datetime "updated_at", null: false
    t.string "zip", null: false
    t.index ["member_external_id"], name: "index_members_on_member_external_id", unique: true
  end

  create_table "uploads", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "file_name", null: false
    t.string "file_type", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "conditions", "members"
  add_foreign_key "medications", "members"
end
