module Api
  class UploadsController < ApplicationController
    SORTS = { "file_name" => :file_name, "created_at" => :created_at }.freeze

    def index
      scope = Upload.all
      q = params[:q].to_s
      if q.present?
        term = "%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
        scope = scope.where("file_name LIKE :q ESCAPE '\\'", q: term)
      end
      sort = SORTS.fetch(params[:sort], :created_at)
      dir = params[:dir] == "asc" ? :asc : :desc
      render json: paginate(scope.order(sort => dir))
    end

    def create
      file = params[:file]
      unless file.respond_to?(:read)
        return render json: { errors: ["No file provided"] }, status: :unprocessable_content
      end
      unless CsvImporter::HEADERS.key?(params[:file_type])
        return render json: { errors: ["Unknown file type"] }, status: :unprocessable_content
      end

      importer = CsvImporter.new(file_type: params[:file_type],
                                 file_name: file.original_filename,
                                 content: file.read)
      errors = importer.call
      if errors.any?
        render json: { errors: errors }, status: :unprocessable_content
      else
        render json: { loaded: importer.loaded }, status: :created
      end
    rescue ActiveRecord::RecordNotUnique
      render json: { errors: ["Upload failed: the file conflicts with existing records"] },
             status: :unprocessable_content
    end
  end
end
