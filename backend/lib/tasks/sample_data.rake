require "factory_bot"

namespace :sample_data do
  desc "Generate a fresh set of sample CSVs into sample_data/<timestamp>/"
  task generate: :environment do
    FactoryBot.find_definitions unless FactoryBot.factories.registered?(:member)

    # Each run writes a self-contained set into its own folder — child files
    # reference that run's member ids, and earlier runs are never overwritten.
    # File names carry the run stamp too, so uploads from different runs stay
    # distinguishable on the Files tab.
    stamp = Time.current.strftime("%Y%m%d-%H%M%S")
    dir = File.expand_path("../sample_data/#{stamp}", Rails.root)
    FileUtils.mkdir_p(dir)

    member_header     = ["Member ID", "First Name", "Last Name", "Date of Birth", "Gender",
                         "Language", "Phone", "Address 1", "Address 2", "City", "State", "Zip", "Email"]
    condition_header  = ["Member ID", "Diagnosis", "Code", "Active"]
    medication_header = ["Member ID", "Medication", "Code", "Dosage", "Route", "Frequency"]

    diagnoses = [["Type 2 diabetes mellitus", "E11.9"], ["Essential hypertension", "I10"],
                 ["Unspecified asthma", "J45.909"], ["Low back pain", "M54.5"],
                 ["Hyperlipidemia", "E78.5"], ["Major depressive disorder", "F32.9"],
                 ["Gastro-esophageal reflux disease", "K21.9"], ["Chronic sinusitis", "J32.9"]]
    # Blank dosage/frequency variety is baked into the catalog — they're the
    # spec's optional "you decide" columns.
    meds = [["Metformin", "0093-1048-01", "500 mg", "oral", "twice daily"],
            ["Lisinopril", "0093-0128-01", "10 mg", "oral", "daily"],
            ["Omeprazole", "0186-5020-31", "", "oral", ""],
            ["Atorvastatin", "0071-0155-23", "20 mg", "oral", "nightly"],
            ["Albuterol", "0173-0682-20", "90 mcg", "inhaled", "as needed"],
            ["Sertraline", "0049-4900-66", "50 mg", "oral", "daily"],
            ["Amoxicillin", "0093-4155-73", "500 mg", "oral", "three times daily"],
            ["Ibuprofen", "0904-5577-60", "", "oral", ""]]

    write = ->(name, header, rows) do
      name = name.sub(".csv", "-#{stamp}.csv")
      File.write(File.join(dir, name), CSV.generate { |csv| csv << header; rows.each { |r| csv << r } })
      puts "  #{File.basename(dir)}/#{name} (#{rows.size} rows)"
    end

    row = ->(m) do
      [m.member_external_id, m.first_name, m.last_name, m.date_of_birth.iso8601, m.gender, m.language.to_s,
       m.phone, m.address1, m.address2.to_s, m.city, m.state, m.zip, m.email.to_s]
    end

    # Random ids, unique within the run: 40 primary members, 1 rename target,
    # 5 members for the invalid-rows file.
    ids = Set.new
    ids << format("M%07d", rand(10_000_000)) until ids.size == 46
    ids = ids.to_a

    # The member factory (spec/factories.rb) is the single definition of a valid
    # member. Primary files must be 100% valid — all-or-nothing loading would
    # reject a file containing any bad row, so designed failures live in the
    # *_invalid_rows files below.
    members = ids.first(40).map { |id| FactoryBot.build(:member, member_external_id: id) }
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
    renamed.member_external_id = ids[40]
    write.("members_update.csv", member_header, (changed + [renamed]).map(&row))

    # Good rows first, two bad rows at the end. Each bad row carries several
    # defects, demoing that every error on every row is reported at once.
    bad_one = row.(FactoryBot.build(:member, member_external_id: ids[44], last_name: "",
                                             phone: "not-a-phone", state: "Texas"))
    bad_two = row.(FactoryBot.build(:member, member_external_id: ids[45], zip: "",
                                             email: "not-an-email"))
    bad_two[3] = "07/08/1990" # date must be YYYY-MM-DD
    write.("members_invalid_rows.csv", member_header, [
      row.(FactoryBot.build(:member, member_external_id: ids[41])),
      row.(FactoryBot.build(:member, member_external_id: ids[42])),
      row.(FactoryBot.build(:member, member_external_id: ids[43])),
      bad_one,
      bad_two,
    ])

    write.("conditions_invalid_rows.csv", condition_header, [
      [members[0].member_external_id, "Essential hypertension", "I10", "true"],
      [members[1].member_external_id, "Low back pain", "M54.5", ""],
      [members[2].member_external_id, "", "E11.9", "true"],
      [members[3].member_external_id, "Hyperlipidemia", "", "true"],
    ])
    write.("medications_invalid_rows.csv", medication_header, [
      [members[0].member_external_id, "Metformin", "0093-1048-01", "500 mg", "oral", "daily"],
      [members[1].member_external_id, "Lisinopril", "0093-0128-01", "", "oral", ""],
      [members[2].member_external_id, "", "0093-1048-01", "", "", ""],
      ["", "Metformin", "0093-1048-01", "", "", ""],
    ])

    bad_header = member_header.dup
    bad_header[6] = "Phone Number" # misspelled on purpose
    write.("members_bad_headers.csv", bad_header, [row.(members[0])])

    File.write(File.join(dir, "malformed-#{stamp}.csv"),
               "#{member_header.join(',')}\n\"unclosed quote,#{row.(members[0]).join(',')}")
    puts "  #{File.basename(dir)}/malformed-#{stamp}.csv (unparseable)"

    write.("members_ragged_row.csv", member_header, [row.(members[0]), row.(members[1]).first(5)])

    puts "Done: #{dir}"
  end
end
