class Adjustments::CreateAdjustmentService
  prepend ServiceMonitoring

  # this is a helper class to create adjustments for parent classes that will create specific types of adjustments!
  # do not call this from anywhere other than a Create(adjustment type)AdjustmentService class!
  def initialize(line_item:, adjustment_type:, amount_in_cents:)
    @line_item = line_item
    @adjustment_type = adjustment_type
    @amount_in_cents = amount_in_cents
  end

  def call
    result = ServiceResult.new

    adjustment = Adjustment.new(
      line_item: @line_item,
      invoice: @line_item.invoice,
      adjustment_type: @adjustment_type,
      amount_in_cents: @amount_in_cents
    )
    adjustment.save

    if adjustment.errors.present?
      adjustment.errors.each { |error| result.error!(error.full_message) }
      set_errored_end_status
      result
    else
      result.adjustment = adjustment
      result.success!
    end
  end
end
