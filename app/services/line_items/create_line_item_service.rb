class LineItems::CreateLineItemService
  prepend ServiceMonitoring

  def initialize(invoice:, variant:, quantity:)
    @invoice = invoice
    @variant = variant
    @quantity = quantity
  end

  def call
    result = ServiceResult.new

    # we don't want line items without base adjustments if possible, so we're wrapping this in a transaction
    LineItem.transaction do
      line_item = LineItem.new(
        invoice: @invoice,
        variant: @variant,
        quantity: @quantity
      )
      line_item.save!

      base_adjustment_result = Adjustments::CreateBaseAdjustmentService.new(
        line_item: line_item
      ).call
      if base_adjustment_result.failure?
        base_adjustment_result.errors.each { |error| result.error!(error) }
        # ActiveRecord::Rollback is caught by the transaction block, so it rolls back without raising to our caller
        # there's potentially an argument for not cancelling the transaction immediately, but fail early here for now
        raise ActiveRecord::Rollback
      end
    end

    if result.failure?
      set_errored_end_status
      return result
    end

    result.success!
  end
end
