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

  describe "#call" do
    subject(:errors) { import_result.first }

    let(:import_result) { import(file_type, content) }
    let(:importer) { import_result.last }
    let(:file_type) { "members" }

    describe "structural validation" do
      context "when the file is not parseable CSV" do
        let(:content) { %(Member ID,First Name\n"unclosed) }

        it "rejects with a not-valid-CSV error and records nothing" do
          expect(errors.first).to start_with("File is not valid CSV")
          expect(Upload.count).to eq(0)
        end
      end

      context "when the input is binary" do
        let(:content) { "\x89PNG\r\n\x1a\n\xFF\xFE".b }

        it "rejects instead of raising" do
          expect(errors.first).to start_with("File is not valid CSV")
        end
      end

      context "when a row has the wrong number of columns" do
        let(:content) { members_csv(member_row, "AB12CD34,Mary") }

        it "names the row and both counts" do
          expect(errors).to eq(["Row 3 has 2 columns; expected 13"])
          expect(Member.count).to eq(0)
        end
      end

      context "when headers are incorrect" do
        let(:content) { "Member ID,Wrong Header\nAB12CD34,x" }

        it "shows expected and got" do
          expect(errors.first).to start_with("Incorrect headers — expected: Member ID,")
          expect(errors.first).to include("got: Member ID, Wrong Header")
        end
      end

      context "when the file is empty" do
        let(:content) { "" }

        it { is_expected.to eq(["File is empty"]) }
      end

      context "when the file has headers but no data rows" do
        let(:content) { member_headers }

        it { is_expected.to eq(["File has no data rows"]) }
      end
    end

    describe "row validation" do
      context "when any row is invalid" do
        let(:content) { members_csv(member_row, member_row(id: "SHORT", last: "")) }

        it "rejects the whole file and writes nothing" do
          expect(errors).to include("Row 3: Member ID must be exactly 8 alphanumeric characters")
          expect(errors).to include("Row 3: Last Name can't be blank")
          expect(Member.count).to eq(0)
          expect(Upload.count).to eq(0)
        end
      end

      context "when several rows have several problems" do
        let(:content) do
          members_csv(
            member_row(phone: "bad-phone"),
            member_row(id: "CD34EF56", zip: "1", gender: "X")
          )
        end

        it "reports every error on every row at once" do
          expect(errors).to contain_exactly(
            "Row 2: Phone must match xxx-xxx-xxxx",
            "Row 3: Zip must be exactly 5 digits",
            "Row 3: Gender must be M, F, or U"
          )
        end
      end

      context "when a date is unparseable" do
        let(:content) { members_csv(member_row(dob: "01/15/1990")) }

        it "reports it honestly, not as a blank" do
          expect(errors).to eq(["Row 2: Date of Birth is not a valid date (YYYY-MM-DD)"])
        end
      end

      context "when a blank line precedes an invalid row" do
        let(:content) { members_csv(member_row, "", member_row(id: "SHORT")) }

        it "numbers errors by physical line, counting the blank" do
          expect(errors).to eq(["Row 4: Member ID must be exactly 8 alphanumeric characters"])
        end
      end

      context "when a child row has a blank member id" do
        let(:file_type) { "conditions" }
        let(:content) { conditions_csv(",Hyperlipidemia,E78.5,true") }

        it "reports the blank" do
          expect(errors).to eq(["Row 2: Member ID can't be blank"])
        end
      end
    end

    describe "loading" do
      context "with a valid members file" do
        let(:content) { members_csv(member_row) }

        it "loads the rows, records the upload, and counts" do
          expect(errors).to be_empty
          expect(importer.loaded).to eq(1)
          expect(Member.count).to eq(1)
          expect(Member.last.loaded_at).to be_present
          expect(Upload.last).to have_attributes(file_name: "test.csv", file_type: "members")
        end
      end

      context "with blank optional fields" do
        let(:content) { members_csv(member_row(language: "", email: "")) }

        it "stores them as nil" do
          expect(errors).to be_empty
          expect(Member.last.language).to be_nil
          expect(Member.last.email).to be_nil
        end
      end

      context "with a duplicate member inside one file" do
        let(:content) { members_csv(member_row(city: "Austin"), member_row(city: "Houston")) }

        it "lets the last row win" do
          expect(errors).to be_empty
          expect(Member.count).to eq(1)
          expect(Member.last.city).to eq("Houston")
        end
      end

      context "with a medications file" do
        let!(:member) { create(:member, member_external_id: "AB12CD34") }
        let(:file_type) { "medications" }
        let(:content) do
          medications_csv(
            "AB12CD34,Metformin,0093-1048-01,500 mg,oral,",
            "AB12CD34,Lisinopril,0093-0128-01,,oral,daily"
          )
        end

        it "loads rows, stores blank optionals as nil, and attaches to the member" do
          expect(errors).to be_empty
          expect(member.medications.pluck(:medication)).to contain_exactly("Metformin", "Lisinopril")
          expect(Medication.find_by(medication: "Metformin").frequency).to be_nil
          expect(Medication.find_by(medication: "Lisinopril").dosage).to be_nil
        end
      end

      context "when a child row references a member not yet loaded" do
        let(:file_type) { "conditions" }
        let(:content) { conditions_csv("M9999999,Hyperlipidemia,E78.5,true") }

        it "loads it as an orphan holding the external member id" do
          expect(errors).to be_empty
          expect(Condition.last).to have_attributes(member_external_id: "M9999999", member: nil)
        end
      end

      context "with boolean Active values" do
        let!(:member) { create(:member, member_external_id: "AB12CD34") }
        let(:file_type) { "conditions" }
        let(:content) do
          conditions_csv(
            "AB12CD34,Type 2 diabetes,E11.9,",
            "AB12CD34,Hypertension,I10,true"
          )
        end

        it "treats blank as false, recognizes true, and attaches to the member" do
          expect(errors).to be_empty
          expect(Condition.find_by(code: "E11.9").active).to be(false)
          expect(Condition.find_by(code: "I10").active).to be(true)
          expect(member.conditions.count).to eq(2)
        end
      end
    end
  end

  describe "load order" do
    context "when children load before their member" do
      before do
        import("conditions", conditions_csv("AB12CD34,Type 2 diabetes,E11.9,true"))
        import("medications", medications_csv("AB12CD34,Metformin,0093-1048-01,500 mg,oral,daily"))
        import("members", members_csv(member_row))
      end

      it "links the waiting orphans when the member arrives" do
        member = Member.last
        expect(member.conditions.pluck(:code)).to eq(["E11.9"])
        expect(member.medications.pluck(:code)).to eq(["0093-1048-01"])
      end
    end
  end

  describe "dedup and overwrite" do
    context "when a row matches an existing member id" do
      before { import("members", members_csv(member_row)) }

      it "overwrites the member" do
        import("members", members_csv(member_row(phone: "555-999-0000")))

        expect(Member.count).to eq(1)
        expect(Member.last.phone).to eq("555-999-0000")
      end

      it "clears optional fields on overwrite (full replace)" do
        import("members", members_csv(member_row(email: "")))

        expect(Member.last.email).to be_nil
      end

      it "does not bump updated_at when the data is identical" do
        original = Member.last.updated_at

        travel 1.day do
          errors, = import("members", members_csv(member_row))
          expect(errors).to be_empty
        end

        expect(Member.last.updated_at).to eq(original)
      end
    end

    context "when a row matches an existing member by identity quad" do
      before { import("members", members_csv(member_row)) }

      it "overwrites and adopts the new member id" do
        import("members", members_csv(member_row(id: "ZZ99YY88")))

        expect(Member.count).to eq(1)
        expect(Member.last.member_external_id).to eq("ZZ99YY88")
      end
    end

    context "when a member's id was renamed" do
      before do
        import("members", members_csv(member_row))
        import("conditions", conditions_csv("AB12CD34,Hyperlipidemia,E78.5,true"))
        import("members", members_csv(member_row(id: "ZZ99YY88")))
      end

      it "keeps children attached and re-syncs their stored member id" do
        expect(Member.last.member_external_id).to eq("ZZ99YY88")
        expect(Member.last.conditions.pluck(:code)).to eq(["E78.5"])
        expect(Condition.last.member_external_id).to eq("ZZ99YY88")
      end

      it "loads a stale child file naming the old id as an orphan" do
        errors, = import("conditions", conditions_csv("AB12CD34,Hyperlipidemia,E78.5,true"))

        expect(errors).to be_empty
        expect(Condition.count).to eq(2)
        expect(Condition.where(member: nil).pluck(:member_external_id)).to eq(["AB12CD34"])
      end

      it "supports renaming back, children intact" do
        errors, = import("members", members_csv(member_row))

        expect(errors).to be_empty
        expect(Member.last.member_external_id).to eq("AB12CD34")
        expect(Member.last.conditions.pluck(:code)).to eq(["E78.5"])
      end
    end

    context "when a rename collides with orphans under the new id" do
      before do
        import("members", members_csv(member_row))
        import("conditions", conditions_csv("AB12CD34,Type 2 diabetes,E11.9,true"))
        import("conditions", conditions_csv(
          "ZZ99YY88,Stale duplicate,E11.9,false",
          "ZZ99YY88,Essential hypertension,I10,true"
        ))
        import("members", members_csv(member_row(id: "ZZ99YY88")))
      end

      it "keeps the member's own record and claims the rest" do
        member = Member.last
        expect(member.conditions.pluck(:code)).to contain_exactly("E11.9", "I10")
        expect(member.conditions.find_by(code: "E11.9").diagnosis).to eq("Type 2 diabetes")
        expect(Condition.count).to eq(2)
      end
    end

    context "when a row matches two different members via the two keys" do
      before do
        import("members", members_csv(
          member_row,
          member_row(id: "CD34EF56", first: "Jane", last: "Doe", dob: "1985-06-01", gender: "F")
        ))
      end

      it "prefers the member id match" do
        import("members", members_csv(
          member_row(id: "AB12CD34", first: "Jane", last: "Doe", dob: "1985-06-01", gender: "F", city: "Dallas")
        ))

        expect(Member.count).to eq(2)
        expect(Member.find_by(member_external_id: "AB12CD34").city).to eq("Dallas")
        expect(Member.find_by(member_external_id: "CD34EF56").city).to eq("Austin")
      end
    end

    context "when a condition row matches on (member, code)" do
      let!(:member) { create(:member, member_external_id: "AB12CD34") }

      before { import("conditions", conditions_csv("AB12CD34,Type 2 diabetes,E11.9,true")) }

      it "overwrites, making re-uploads idempotent" do
        import("conditions", conditions_csv("AB12CD34,Type 2 diabetes mellitus,E11.9,false"))

        expect(Condition.count).to eq(1)
        expect(Condition.last.diagnosis).to eq("Type 2 diabetes mellitus")
        expect(Condition.last.active).to be(false)
      end
    end
  end
end
