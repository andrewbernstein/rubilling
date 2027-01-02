class EntitiesController < ApplicationController
  def create
    result = Entities::CreateEntityService.new(
      name: entity_params[:name],
      external_id: entity_params[:external_id]
    ).call

    if result.success?
      render json: entity_json(result.entity), status: :created
    else
      render json: { errors: result.errors }, status: :unprocessable_content
    end
  end

  private

  def entity_params
    params.require(:entity).permit(:name, :external_id)
  end

  def entity_json(entity)
    entity.as_json(only: [ :id, :name, :external_id, :created_at, :updated_at ])
  end
end
