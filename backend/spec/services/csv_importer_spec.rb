require "rails_helper"

RSpec.describe CsvImporter do
  def import(file_type, content, file_name: "test.csv")
    importer = CsvImporter.new(file_type:, file_name:, content:)
    [importer.call, importer]
  end

  def member_headers
    "Member ID,First Name,Last Name,Date of Birth,Gender,Language,Phone,Address 1,Address 2,City,State,Zip,Email"
  end

  def member_row(id: "AB12CD34", first: "Mary", last: "Smith", dob: "1990-01-15",
                 gender: "M", language: "English", phone: "555-123-4567",
                 address1: "1 Main St", address2: "", city: "Austin",
                 state: "TX", zip: "78701", email: "mary@example.com")
    [id, first, last, dob, gender, language, phone, address1, address2, city, state, zip, email].join(",")
  end

  def members_csv(*rows)
    ([member_headers] + rows).join("\n")
  end

  def conditions_csv(*rows)
    (["Member ID,Diagnosis,Code,Active"] + rows).join("\n")
  end

  def medications_csv(*rows)
    (["Member ID,Medication,Code,Dosage,Route,Frequency"] + rows).join("\n")
  end

  describe "structural errors" do
    it "rejects a file that is not valid CSV" do
      errors, = import("members", %(Member ID,First Name\n"unclosed))
      expect(errors.first).to start_with("File is not valid CSV")
      expect(Upload.count).to eq(0)
    end

    it "rejects binary input without raising" do
      errors, = import("members", "\x89PNG\r\n\x1a\n\xFF\xFE".b)
      expect(errors.first).to start_with("File is not valid CSV")
    end

    it "rejects rows with the wrong number of columns, naming the row" do
      errors, = import("members", members_csv(member_row, "AB12CD34,Mary"))
      expect(errors).to eq(["Row 3 has 2 columns; expected 13"])
      expect(Member.count).to eq(0)
    end

    it "rejects incorrect headers, showing expected and got" do
      errors, = import("members", "Member ID,Wrong Header\nAB12CD34,x")
      expect(errors.first).to start_with("Incorrect headers — expected: Member ID,")
      expect(errors.first).to include("got: Member ID, Wrong Header")
    end

    it "rejects an empty file" do
      errors, = import("members", "")
      expect(errors).to eq(["File is empty"])
    end

    it "rejects a file with headers but no data rows" do
      errors, = import("members", member_headers)
      expect(errors).to eq(["File has no data rows"])
    end
  end

  describe "row validation" do
    it "rejects the whole file and writes nothing when any row is invalid" do
      errors, = import("members", members_csv(member_row, member_row(id: "SHORT", last: "")))
      expect(errors).to include("Row 3: Member ID must be exactly 8 alphanumeric characters")
      expect(errors).to include("Row 3: Last Name can't be blank")
      expect(Member.count).to eq(0)
      expect(Upload.count).to eq(0)
    end

    it "reports every error on every row at once" do
      errors, = import("members", members_csv(
        member_row(phone: "bad-phone"),
        member_row(id: "CD34EF56", zip: "1", gender: "X")
      ))
      expect(errors).to contain_exactly(
        "Row 2: Phone must match xxx-xxx-xxxx",
        "Row 3: Zip must be exactly 5 digits",
        "Row 3: Gender must be M, F, or U"
      )
    end

    it "reports an unparseable date honestly, not as a blank" do
      errors, = import("members", members_csv(member_row(dob: "01/15/1990")))
      expect(errors).to eq(["Row 2: Date of Birth is not a valid date (YYYY-MM-DD)"])
    end
  end

  describe "loading" do
    it "loads a valid file, records the upload, and counts rows" do
      errors, importer = import("members", members_csv(member_row), file_name: "members.csv")
      expect(errors).to be_empty
      expect(importer.loaded).to eq(1)
      expect(Member.count).to eq(1)
      expect(Upload.last).to have_attributes(file_name: "members.csv", file_type: "members")
    end

    it "stores blank optional fields as nil" do
      import("members", members_csv(member_row(language: "", email: "")))
      expect(Member.last.language).to be_nil
      expect(Member.last.email).to be_nil
    end

    it "treats blank Active as false and recognizes true values" do
      import("conditions", conditions_csv(
        "AB12CD34,Type 2 diabetes,E11.9,",
        "AB12CD34,Hypertension,I10,true"
      ))
      expect(Condition.find_by(code: "E11.9").active).to be(false)
      expect(Condition.find_by(code: "I10").active).to be(true)
    end
  end

  describe "dedup and overwrite" do
    it "overwrites on a matching member id" do
      import("members", members_csv(member_row))
      import("members", members_csv(member_row(phone: "555-999-0000")))
      expect(Member.count).to eq(1)
      expect(Member.last.phone).to eq("555-999-0000")
    end

    it "overwrites on a matching identity quad, adopting the new member id" do
      import("members", members_csv(member_row))
      import("members", members_csv(member_row(id: "ZZ99YY88")))
      expect(Member.count).to eq(1)
      expect(Member.last.member_id).to eq("ZZ99YY88")
    end

    it "prefers the member id match when the two keys point at different members" do
      import("members", members_csv(
        member_row,
        member_row(id: "CD34EF56", first: "Jane", last: "Doe", dob: "1985-06-01", gender: "F")
      ))
      import("members", members_csv(
        member_row(id: "AB12CD34", first: "Jane", last: "Doe", dob: "1985-06-01", gender: "F", city: "Dallas")
      ))
      expect(Member.count).to eq(2)
      expect(Member.find_by(member_id: "AB12CD34").city).to eq("Dallas")
      expect(Member.find_by(member_id: "CD34EF56").city).to eq("Austin")
    end

    it "re-keys conditions and medications when an identity match changes the member id" do
      import("members", members_csv(member_row))
      Condition.create!(member_id: "AB12CD34", diagnosis: "T2D", code: "E11.9")
      Medication.create!(member_id: "AB12CD34", medication: "Metformin", code: "12345-678-90")

      import("members", members_csv(member_row(id: "ZZ99YY88")))
      expect(Condition.last.member_id).to eq("ZZ99YY88")
      expect(Medication.last.member_id).to eq("ZZ99YY88")
      expect(Member.last.conditions.count).to eq(1)
    end

    it "clears optional fields on overwrite (full replace)" do
      import("members", members_csv(member_row(email: "mary@example.com")))
      import("members", members_csv(member_row(email: "")))
      expect(Member.last.email).to be_nil
    end

    it "lets the last duplicate row in a file win" do
      errors, = import("members", members_csv(
        member_row(city: "Austin"),
        member_row(city: "Houston")
      ))
      expect(errors).to be_empty
      expect(Member.count).to eq(1)
      expect(Member.last.city).to eq("Houston")
    end

    it "overwrites children on (member id, code) so re-uploads are idempotent" do
      import("conditions", conditions_csv("AB12CD34,Type 2 diabetes,E11.9,true"))
      import("conditions", conditions_csv("AB12CD34,Type 2 diabetes mellitus,E11.9,false"))
      expect(Condition.count).to eq(1)
      expect(Condition.last.diagnosis).to eq("Type 2 diabetes mellitus")
      expect(Condition.last.active).to be(false)
    end

    it "does not bump updated_at when re-uploading identical data" do
      import("members", members_csv(member_row))
      original = Member.last.updated_at

      travel 1.day do
        errors, = import("members", members_csv(member_row))
        expect(errors).to be_empty
      end
      expect(Member.last.updated_at).to eq(original)
    end
  end
end
