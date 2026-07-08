module Api
  class MembersController < ApplicationController
    SORTS = {
      "member_id" => :member_id,
      "first_name" => :first_name,
      "last_name" => :last_name,
      "date_of_birth" => :date_of_birth,
      "gender" => :gender,
      "updated_at" => :updated_at,
    }.freeze

    def index
      scope = Member.all
      q = params[:q].to_s
      if q.present?
        term = "%#{ActiveRecord::Base.sanitize_sql_like(q)}%"
        scope = scope.where(
          "member_id LIKE :q ESCAPE '\\' OR first_name LIKE :q ESCAPE '\\' OR last_name LIKE :q ESCAPE '\\'",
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
  end
end
