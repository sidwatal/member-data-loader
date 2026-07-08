require "rails_helper"

RSpec.describe "Api::Conditions", type: :request do
  let!(:member) { create(:member) }

  describe "POST /api/members/:member_id/conditions" do
    context "with valid attributes" do
      it "creates the condition" do
        post "/api/members/#{member.id}/conditions",
             params: { condition: { diagnosis: "Type 2 diabetes", code: "E11.9", active: true } },
             as: :json

        expect(response).to have_http_status(:created)
        expect(member.conditions.pluck(:code)).to eq(["E11.9"])
      end
    end

    context "with a blank diagnosis" do
      it "rejects with the validation message" do
        post "/api/members/#{member.id}/conditions",
             params: { condition: { diagnosis: "", code: "E11.9" } }, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"]).to eq(["Diagnosis can't be blank"])
      end
    end

    context "with a code the member already has" do
      let!(:existing) { create(:condition, member: member, code: "E11.9") }

      it "rejects with a friendly message" do
        post "/api/members/#{member.id}/conditions",
             params: { condition: { diagnosis: "Duplicate", code: "E11.9" } }, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"]).to eq(["Code is already recorded for this member"])
      end
    end
  end

  describe "DELETE /api/conditions/:id" do
    let!(:condition) { create(:condition, member: member) }

    it "removes the condition" do
      delete "/api/conditions/#{condition.id}"

      expect(response).to have_http_status(:no_content)
      expect(member.conditions.count).to eq(0)
    end
  end
end
