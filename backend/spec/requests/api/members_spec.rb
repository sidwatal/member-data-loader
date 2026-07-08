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
      let!(:plain) { create(:member, member_id: "T0000002", first_name: "Plain", last_name: "Person") }

      it "matches on first or last name" do
        get "/api/members", params: { q: "zelda" }

        expect(response.parsed_body["meta"]["total"]).to eq(1)
        expect(response.parsed_body["records"].first["first_name"]).to eq("Zelda")
      end

      it "matches on member id" do
        get "/api/members", params: { q: "T0000002" }

        expect(response.parsed_body["records"].first["member_id"]).to eq("T0000002")
      end
    end
  end

  describe "GET /api/members/:id" do
    let(:member) { create(:member) }
    let!(:condition) { create(:condition, member_id: member.member_id, code: "E11.9") }
    let!(:medication) { create(:medication, member_id: member.member_id, medication: "Metformin") }

    before { get "/api/members/#{member.id}" }

    it "includes the member's conditions and medications" do
      body = response.parsed_body
      expect(body["member_id"]).to eq(member.member_id)
      expect(body["conditions"].map { |c| c["code"] }).to eq(["E11.9"])
      expect(body["medications"].map { |m| m["medication"] }).to eq(["Metformin"])
    end
  end
end
