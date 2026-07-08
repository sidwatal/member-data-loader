module Api
  class MembersController < ApplicationController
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
      render json: paginate(scope.order(:last_name, :first_name))
    end

    def show
      member = Member.find(params[:id])
      render json: member.as_json(include: [:conditions, :medications])
    end
  end
end
