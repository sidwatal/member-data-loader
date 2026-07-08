require "rails_helper"

RSpec.describe "Api::Medications", type: :request do
  let!(:member) { create(:member) }

  describe "POST /api/members/:member_id/medications" do
    it "creates the medication with optional fields blank" do
      post "/api/members/#{member.id}/medications",
           params: { medication: { medication: "Metformin", code: "0093-1048-01" } }, as: :json

      expect(response).to have_http_status(:created)
      expect(member.medications.pluck(:medication)).to eq(["Metformin"])
      expect(member.medications.first.dosage).to be_nil
    end

    it "rejects a blank medication name" do
      post "/api/members/#{member.id}/medications",
           params: { medication: { medication: "", code: "0093-1048-01" } }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to eq(["Medication can't be blank"])
    end
  end

  describe "DELETE /api/medications/:id" do
    let!(:medication) { create(:medication, member: member) }

    it "removes the medication" do
      delete "/api/medications/#{medication.id}"

      expect(response).to have_http_status(:no_content)
      expect(member.medications.count).to eq(0)
    end
  end
end
