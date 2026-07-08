namespace :sample_data do
  desc "Generate sample CSVs (valid files + designed failures) into sample_data/"
  task generate: :environment do
    # Both PRNGs seeded so every run produces identical files.
    srand 42
    Faker::Config.random = Random.new(42)

    dir = File.expand_path("../sample_data", Rails.root)
    FileUtils.mkdir_p(dir)

    # Unique last names guarantee identity quads never collide — a random
    # collision would make the importer legally overwrite one generated
    # member with another.
    members = 40.times.map do |i|
      first = Faker::Name.first_name
      last  = Faker::Name.unique.last_name
      {
        "Member ID" => format("M%07d", i + 1),
        "First Name" => first,
        "Last Name" => last,
        "Date of Birth" => Faker::Date.birthday(min_age: 18, max_age: 85).iso8601,
        "Gender" => ["M", "F", "U"].sample,
        "Language" => ["English", "English", "Spanish", "Other", ""].sample,
        # Hand-rolled: Faker phones include extensions/parentheses that fail
        # the strict xxx-xxx-xxxx format, and 555 keeps numbers fictional.
        "Phone" => "555-#{rand(100..999)}-#{format('%04d', rand(10_000))}",
        "Address 1" => Faker::Address.street_address,
        "Address 2" => [nil, nil, nil, Faker::Address.secondary_address].sample.to_s,
        "City" => Faker::Address.city,
        "State" => Faker::Address.state_abbr,
        # Hand-rolled: Faker can emit ZIP+4, and padding keeps leading-zero
        # zips (e.g. 00723) in the data on purpose.
        "Zip" => format("%05d", rand(500..99_999)),
        "Email" => [nil, "#{first}.#{last}.#{i}@example.com".downcase].sample.to_s,
      }
    end

    conditions_catalog = {
      "E11.9" => "Type 2 diabetes mellitus", "I10" => "Essential hypertension",
      "J45.909" => "Unspecified asthma", "M54.5" => "Low back pain",
      "K21.9" => "Gastro-esophageal reflux disease", "F41.1" => "Generalized anxiety disorder",
      "E78.5" => "Hyperlipidemia", "N39.0" => "Urinary tract infection",
    }
    medications_catalog = [
      ["Metformin", "0093-1048-01", "500 mg", "oral", "twice daily"],
      ["Lisinopril", "0093-0128-01", "10 mg", "oral", "daily"],
      ["Albuterol", "0173-0682-20", "90 mcg", "inhalation", "as needed"],
      ["Atorvastatin", "0071-0155-23", "20 mg", "oral", "nightly"],
      ["Sertraline", "0049-4900-66", "50 mg", "oral", "daily"],
      ["Omeprazole", "0186-5020-31", "20 mg", "oral", "daily"],
    ]

    write = ->(name, headers, rows) do
      csv = CSV.generate do |out|
        out << headers
        rows.each { |r| out << r }
      end
      File.write(File.join(dir, name), csv)
      puts "  sample_data/#{name} (#{rows.size} data rows)"
    end

    member_headers = members.first.keys
    condition_headers = ["Member ID", "Diagnosis", "Code", "Active"]
    medication_headers = ["Member ID", "Medication", "Code", "Dosage", "Route", "Frequency"]

    # The three primary files are 100% valid: under all-or-nothing loading, a
    # file with any designed failure would never load at all.
    write.("members.csv", member_headers, members.map(&:values))

    condition_rows = members.each_with_index.filter_map do |m, i|
      next if i % 3 == 2 # some members have no conditions
      code, diagnosis = conditions_catalog.to_a[i % conditions_catalog.size]
      # blank Active on every third row demos the spec's "assume false if blank"
      [m["Member ID"], diagnosis, code, ["true", "false", ""][i % 3]]
    end
    write.("conditions.csv", condition_headers, condition_rows)

    medication_rows = members.each_with_index.filter_map do |m, i|
      next if i % 4 == 3
      name, code, dose, route, freq = medications_catalog[i % medications_catalog.size]
      [m["Member ID"], name, code, i.even? ? dose : "", route, i % 3 == 0 ? "" : freq]
    end
    write.("medications.csv", medication_headers, medication_rows)

    # Dedup/overwrite demo: three rows match existing members by ID with
    # changed contact details; the last row is the same person as members[6]
    # (identity-quad match) under a NEW Member ID — which also demos the
    # child re-key, since members[6] has a condition above (6 % 3 != 2).
    update_rows = []
    members[0..2].each do |m|
      update_rows << m.merge(
        "Phone" => "555-000-#{format('%04d', rand(10_000))}",
        "Address 1" => "#{rand(1..999)} Revision Rd"
      ).values
    end
    update_rows << members[6].merge("Member ID" => "ZZ99YY88").values
    write.("members_update.csv", member_headers, update_rows)

    # Mixed file: valid rows interleaved with one-defect rows — demos that
    # errors name only the bad rows while all-or-nothing still withholds the
    # good ones (upload it: six errors, nothing loads).
    mixed_members = [
      members[16],
      members[10].merge("Last Name" => ""),
      members[17],
      members[11].merge("Phone" => "not-a-phone"),
      members[18],
      members[12].merge("State" => "Texas"),
      members[13].merge("Zip" => ""),
      members[14].merge("Date of Birth" => "07/08/1990"),
      members[15].merge("Email" => "not-an-email"),
    ]
    write.("members_mixed_rows.csv", member_headers, mixed_members.map(&:values))

    write.("conditions_invalid_rows.csv", condition_headers, [
      ["M0000001", "", "E11.9", "true"],
      ["M0000002", "Hypertension", "", ""],
      ["M9999999", "Unknown member reference", "E11.9", "true"],
    ])
    write.("medications_invalid_rows.csv", medication_headers, [
      ["M0000001", "", "0093-1048-01", "", "", ""],
      ["", "Metformin", "0093-1048-01", "", "", ""],
    ])

    bad_headers = member_headers.dup
    bad_headers[6] = "Phone Number" # misspelled header
    write.("members_bad_headers.csv", bad_headers, [members[0].values])

    # Written raw on purpose: the CSV library can't produce broken CSV, and an
    # unclosed quote is what reliably raises CSV::MalformedCSVError.
    File.write(File.join(dir, "malformed.csv"),
               "#{member_headers.join(',')}\n\"unclosed quote,#{members[0].values.join(',')}")
    puts "  sample_data/malformed.csv (unparseable)"

    write.("members_ragged_row.csv", member_headers, [members[0].values, members[1].values.first(5)])

    puts "Done: #{dir}"
  end
end
