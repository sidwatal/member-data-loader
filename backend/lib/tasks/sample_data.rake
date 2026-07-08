require "factory_bot"

namespace :sample_data do
  desc "Generate sample CSVs into sample_data/"
  task generate: :environment do
    FactoryBot.find_definitions unless FactoryBot.factories.registered?(:member)
    Faker::Config.random = Random.new(42) # deterministic output
    srand 42

    dir = File.expand_path("../sample_data", Rails.root)
    FileUtils.mkdir_p(dir)

    member_header     = ["Member ID", "First Name", "Last Name", "Date of Birth", "Gender",
                         "Language", "Phone", "Address 1", "Address 2", "City", "State", "Zip", "Email"]
    condition_header  = ["Member ID", "Diagnosis", "Code", "Active"]
    medication_header = ["Member ID", "Medication", "Code", "Dosage", "Route", "Frequency"]

    diagnoses = [["Type 2 diabetes mellitus", "E11.9"], ["Essential hypertension", "I10"],
                 ["Unspecified asthma", "J45.909"], ["Low back pain", "M54.5"]]
    # Blank dosage/frequency variety is baked into the catalog — they're the
    # spec's optional "you decide" columns.
    meds = [["Metformin", "0093-1048-01", "500 mg", "oral", "twice daily"],
            ["Lisinopril", "0093-0128-01", "10 mg", "oral", "daily"],
            ["Omeprazole", "0186-5020-31", "", "oral", ""]]

    write = ->(name, header, rows) do
      File.write(File.join(dir, name), CSV.generate { |csv| csv << header; rows.each { |r| csv << r } })
      puts "  sample_data/#{name} (#{rows.size} rows)"
    end

    row = ->(m) do
      [m.member_external_id, m.first_name, m.last_name, m.date_of_birth.iso8601, m.gender, m.language.to_s,
       m.phone, m.address1, m.address2.to_s, m.city, m.state, m.zip, m.email.to_s]
    end

    # The member factory (spec/factories.rb) is the single definition of a valid
    # member. Primary files must be 100% valid — all-or-nothing loading would
    # reject a file containing any bad row, so designed failures live in the
    # *_invalid_rows files below.
    members = (1..40).map { |i| FactoryBot.build(:member, member_external_id: format("M%07d", i)) }
    write.("members.csv", member_header, members.map(&row))

    # First 30 get conditions, last 30 get medications: some members have both,
    # some one, some neither. Active cycles true/false/blank (blank -> false).
    actives = ["true", "false", ""].cycle
    condition_rows = members.first(30).zip(diagnoses.cycle).map do |m, (diagnosis, code)|
      [m.member_external_id, diagnosis, code, actives.next]
    end
    write.("conditions.csv", condition_header, condition_rows)

    medication_rows = members.last(30).zip(meds.cycle).map do |m, (name, code, dose, route, freq)|
      [m.member_external_id, name, code, dose, route, freq]
    end
    write.("medications.csv", medication_header, medication_rows)

    # Dedup demo: three Member ID matches with changed contact details, then
    # the same person as members[5] under a new ID (identity-quad match).
    changed = members[0..2].map do |m|
      c = m.dup
      c.phone = format("555-000-%04d", rand(10_000))
      c.address1 = "#{rand(1..999)} Revision Rd"
      c
    end
    renamed = members[5].dup
    renamed.member_external_id = "ZZ99YY88"
    write.("members_update.csv", member_header, (changed + [renamed]).map(&row))

    # Good rows first, two bad rows at the end. Each bad row carries several
    # defects, demoing that every error on every row is reported at once.
    bad_one = row.(FactoryBot.build(:member, member_external_id: "M0000104", last_name: "",
                                             phone: "not-a-phone", state: "Texas"))
    bad_two = row.(FactoryBot.build(:member, member_external_id: "M0000105", zip: "",
                                             email: "not-an-email"))
    bad_two[3] = "07/08/1990" # date must be YYYY-MM-DD
    write.("members_invalid_rows.csv", member_header, [
      row.(FactoryBot.build(:member, member_external_id: "M0000101")),
      row.(FactoryBot.build(:member, member_external_id: "M0000102")),
      row.(FactoryBot.build(:member, member_external_id: "M0000103")),
      bad_one,
      bad_two,
    ])

    write.("conditions_invalid_rows.csv", condition_header, [
      ["M0000001", "Essential hypertension", "I10", "true"],
      ["M0000002", "Low back pain", "M54.5", ""],
      ["M0000003", "", "E11.9", "true"],
      ["M9999999", "Unknown member reference", "E11.9", "true"],
    ])
    write.("medications_invalid_rows.csv", medication_header, [
      ["M0000001", "Metformin", "0093-1048-01", "500 mg", "oral", "daily"],
      ["M0000002", "Lisinopril", "0093-0128-01", "", "oral", ""],
      ["M0000003", "", "0093-1048-01", "", "", ""],
      ["", "Metformin", "0093-1048-01", "", "", ""],
    ])

    bad_header = member_header.dup
    bad_header[6] = "Phone Number" # misspelled on purpose
    write.("members_bad_headers.csv", bad_header, [row.(members[0])])

    File.write(File.join(dir, "malformed.csv"),
               "#{member_header.join(',')}\n\"unclosed quote,#{row.(members[0]).join(',')}")
    puts "  sample_data/malformed.csv (unparseable)"

    write.("members_ragged_row.csv", member_header, [row.(members[0]), row.(members[1]).first(5)])

    puts "Done: #{dir}"
  end
end
