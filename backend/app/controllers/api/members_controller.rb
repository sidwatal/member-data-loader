module Api
  class MembersController < ApplicationController
    def index
      scope = Member.all
      if params[:q].present?
        q = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q])}%"
        scope = scope.where("member_id LIKE :q OR first_name LIKE :q OR last_name LIKE :q", q: q)
      end
      render json: paginate(scope.order(:last_name, :first_name))
    end

    def show
      member = Member.find(params[:id])
      render json: member.as_json.merge(
        conditions: member.conditions.as_json,
        medications: member.medications.as_json
      )
    end
  end
end
