require "rails_helper"

RSpec.describe "Api::Members", type: :request do
  describe "GET /api/members" do
    context "with more members than one page holds" do
      let!(:members) { create_list(:member, 30) }

      it "paginates at 25 per page" do
        get "/api/members"

        expect(response.parsed_body["records"].size).to eq(25)
        expect(response.parsed_body["meta"]).to eq("total" => 30, "page" => 1, "pages" => 2)
      end

      it "serves later pages" do
        get "/api/members", params: { page: 2 }

        expect(response.parsed_body["records"].size).to eq(5)
      end
    end

    context "when searching" do
      let!(:zelda) { create(:member, first_name: "Zelda", last_name: "Zimmer") }
      let!(:plain) { create(:member, member_external_id: "T0000002", first_name: "Plain", last_name: "Person") }

      it "matches on first or last name" do
        get "/api/members", params: { q: "zelda" }

        expect(response.parsed_body["meta"]["total"]).to eq(1)
        expect(response.parsed_body["records"].first["first_name"]).to eq("Zelda")
      end

      it "matches on member id" do
        get "/api/members", params: { q: "T0000002" }

        expect(response.parsed_body["records"].first["member_external_id"]).to eq("T0000002")
      end
    end

    context "when sorting by a whitelisted column" do
      let!(:older) { create(:member, date_of_birth: "1950-01-01") }
      let!(:younger) { create(:member, date_of_birth: "2000-01-01") }

      it "orders the records" do
        get "/api/members", params: { sort: "date_of_birth", dir: "asc" }

        expect(response.parsed_body["records"].map { |r| r["id"] }).to eq([older.id, younger.id])
      end
    end
  end

  describe "PATCH /api/members/:id" do
    let!(:member) { create(:member, phone: "555-111-2222") }

    it "updates permitted fields without touching the load time" do
      original_loaded_at = member.loaded_at

      patch "/api/members/#{member.id}", params: { member: { phone: "555-999-8888" } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(member.reload.phone).to eq("555-999-8888")
      expect(member.loaded_at).to eq(original_loaded_at)
    end

    it "rejects invalid values with the validation messages" do
      patch "/api/members/#{member.id}", params: { member: { phone: "nope" } }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to eq(["Phone must match xxx-xxx-xxxx"])
      expect(member.reload.phone).to eq("555-111-2222")
    end

    it "does not allow the member id to change" do
      original_member_external_id = member.member_external_id

      patch "/api/members/#{member.id}",
            params: { member: { member_external_id: "ZZ11XX22", city: "Newtown" } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(member.reload.member_external_id).to eq(original_member_external_id)
      expect(member.city).to eq("Newtown")
    end
  end

  describe "GET /api/members/:id" do
    let(:member) { create(:member) }
    let!(:condition) { create(:condition, member: member, code: "E11.9") }
    let!(:medication) { create(:medication, member: member, medication: "Metformin") }

    before { get "/api/members/#{member.id}" }

    it "includes the member's conditions and medications" do
      body = response.parsed_body
      expect(body["member_external_id"]).to eq(member.member_external_id)
      expect(body["conditions"].map { |c| c["code"] }).to eq(["E11.9"])
      expect(body["medications"].map { |m| m["medication"] }).to eq(["Metformin"])
    end
  end
end
