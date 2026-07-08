module Api
  class MedicationsController < ApplicationController
    def create
      member = Member.find(params[:member_id])
      medication = member.medications.new(medication_params)
      if medication.save
        render json: medication, status: :created
      else
        render json: { errors: medication.errors.full_messages }, status: :unprocessable_content
      end
    rescue ActiveRecord::RecordNotUnique
      render json: { errors: ["Code is already recorded for this member"] },
             status: :unprocessable_content
    end

    def destroy
      Medication.find(params[:id]).destroy
      head :no_content
    end

    private

    def medication_params
      params.require(:medication).permit(:medication, :code, :dosage, :route, :frequency)
    end
  end
end
