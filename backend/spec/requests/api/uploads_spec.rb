require "rails_helper"

RSpec.describe "Api::Uploads", type: :request do
  describe "POST /api/uploads" do
    before { post "/api/uploads", params: params }

    context "with a valid file" do
      let(:params) do
        { file_type: "members", file: fixture_file_upload("members_valid.csv", "text/csv") }
      end

      it "loads it and returns the row count" do
        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to eq("loaded" => 2)
        expect(Member.count).to eq(2)
        expect(Upload.last.file_name).to eq("members_valid.csv")
      end
    end

    context "with an invalid row in the file" do
      let(:params) do
        { file_type: "members", file: fixture_file_upload("members_bad_row.csv", "text/csv") }
      end

      it "rejects with the error list and writes nothing" do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"]).to eq(["Row 2: Phone must match xxx-xxx-xxxx"])
        expect(Member.count).to eq(0)
        expect(Upload.count).to eq(0)
      end
    end

    context "with no file" do
      let(:params) { { file_type: "members" } }

      it "rejects with a specific message" do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"]).to eq(["No file provided"])
      end
    end

    context "with an unknown file type" do
      let(:params) do
        { file_type: "bogus", file: fixture_file_upload("members_valid.csv", "text/csv") }
      end

      it "rejects with a specific message" do
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"]).to eq(["Unknown file type"])
      end
    end

  end

  describe "POST /api/uploads when the importer raises on a record conflict" do
    before do
      allow_any_instance_of(CsvImporter).to receive(:call).and_raise(ActiveRecord::RecordNotUnique)
      post "/api/uploads", params: {
        file_type: "members", file: fixture_file_upload("members_valid.csv", "text/csv")
      }
    end

    it "renders a clean 422 instead of a 500" do
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to eq(["Upload failed: the file conflicts with existing records"])
    end
  end

  describe "GET /api/uploads" do
    let!(:members_upload) { create(:upload, file_name: "alpha.csv", file_type: "members") }
    let!(:conditions_upload) { create(:upload, file_name: "beta.csv", file_type: "conditions") }

    context "when searching by file name" do
      before { get "/api/uploads", params: { q: "alpha" } }

      it "returns only matching uploads" do
        expect(response.parsed_body["meta"]["total"]).to eq(1)
        expect(response.parsed_body["records"].first["file_name"]).to eq("alpha.csv")
      end
    end

    context "when sorting by a whitelisted column" do
      before { get "/api/uploads", params: { sort: "file_name", dir: "asc" } }

      it "orders the records" do
        names = response.parsed_body["records"].map { |r| r["file_name"] }
        expect(names).to eq(["alpha.csv", "beta.csv"])
      end
    end
  end
end
