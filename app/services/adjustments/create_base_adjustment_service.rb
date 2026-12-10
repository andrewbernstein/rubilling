class Adjustments::CreateBaseAdjustmentService
  prepend ServiceMonitoring

  def initialize(line_item:)
    @line_item = line_item
  end

  def call
    # we should not create more than one base adjustment per line item, this would be very bad
    if @line_item.base_adjustment.present?
      set_failed_validation_end_status
      result = ServiceResult.new
      result.error!("Line item #{@line_item.id} already has a base adjustment!")
      return result
    end

    Adjustments::CreateAdjustmentService.new(
      line_item: @line_item,
      adjustment_type: Adjustment::BASE_TYPE,
      amount_in_cents: @line_item.variant.amount_in_cents * @line_item.quantity
    ).call
  end
end
