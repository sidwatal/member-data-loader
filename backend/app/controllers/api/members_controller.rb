module Api
  class MembersController < ApplicationController
    SORTS = {
      "member_external_id" => :member_external_id,
      "first_name" => :first_name,
      "last_name" => :last_name,
      "date_of_birth" => :date_of_birth,
      "gender" => :gender,
      "loaded_at" => :loaded_at,
    }.freeze

    def index
      scope = Member.all
      q = params[:q].to_s
      if q.present?
        term = "%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
        scope = scope.where(
          "member_external_id LIKE :q ESCAPE '\\' OR first_name LIKE :q ESCAPE '\\' OR last_name LIKE :q ESCAPE '\\'",
          q: term
        )
      end

      sort = SORTS[params[:sort].to_s]
      dir = params[:dir] == "asc" ? :asc : :desc
      scope = sort ? scope.order(sort => dir) : scope.order(:last_name, :first_name)
      render json: paginate(scope)
    end

    def show
      member = Member.find(params[:id])
      render json: member.as_json(include: [:conditions, :medications])
    end

    def update
      member = Member.find(params[:id])
      if member.update(member_params)
        render json: member.as_json(include: [:conditions, :medications])
      else
        render json: { errors: member.errors.full_messages }, status: :unprocessable_content
      end
    end

    private

    # member_external_id is deliberately not permitted: the business identity changes
    # only through file loads, where quad-match overwrites handle it.
    def member_params
      params.require(:member).permit(:first_name, :last_name, :date_of_birth,
                                     :gender, :language, :phone, :address1, :address2,
                                     :city, :state, :zip, :email)
    end
  end
end
