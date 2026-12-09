class Entities::CreateEntityService
  prepend ServiceMonitoring

  def initialize(name:, external_id:)
    @name = name
    @external_id = external_id
  end

  def call
    result = ServiceResult.new

    entity = Entity.new(
      name: @name,
      external_id: @external_id
    )
    entity.save

    if entity.errors.present?
      entity.errors.each { |error| result.error!(error.full_message) }
      set_failed_validation_end_status
      result
    else
      result.entity = entity
      result.success!
    end
  end
end
