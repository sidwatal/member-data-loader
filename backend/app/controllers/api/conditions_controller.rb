module Api
  class ConditionsController < ApplicationController
    def create
      member = Member.find(params[:member_id])
      condition = member.conditions.new(condition_params)
      if condition.save
        render json: condition, status: :created
      else
        render json: { errors: condition.errors.full_messages }, status: :unprocessable_content
      end
    rescue ActiveRecord::RecordNotUnique
      render json: { errors: ["Code is already recorded for this member"] },
             status: :unprocessable_content
    end

    def destroy
      Condition.find(params[:id]).destroy
      head :no_content
    end

    private

    def condition_params
      params.require(:condition).permit(:diagnosis, :code, :active)
    end
  end
end
