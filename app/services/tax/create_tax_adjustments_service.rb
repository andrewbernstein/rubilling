class Tax::CreateTaxAdjustmentsService
  prepend ServiceMonitoring

  # everything in this file is subject to change dependent on integration with at least one external tax service
  def initialize(adjustment_info:)
    # adjustment_info should be an array of hashes
    # where each hash has a line_item_id and at least an amount_in_cents
    # might need some sort of external tax identifier for committing taxes eventually?
    @adjustment_info = adjustment_info
  end

  def call
    result = ServiceResult.new

    # use a transaction so we don't accidentally leave orphan tax adjustments if something fails
    Adjustment.transaction do
      @adjustment_info.each do |line_info|
        line_item = LineItem.find(line_info[:line_item_id])
        tax_adjustment_info = line_info[:tax_adjustment_info]

        tax_adjustment_info.each do |tax_adjustment|
          tax_adjustment_result = Adjustments::CreateTaxAdjustmentService.new(
            line_item: line_item,
            amount_in_cents: tax_adjustment[:amount_in_cents]
          ).call
          if tax_adjustment_result.failure?
            tax_adjustment_result.errors.each { |error| result.error!(error) }
            # ActiveRecord::Rollback is caught by the transaction block, so it rolls back without raising to our caller
            # there's potentially an argument for not cancelling the transaction immediately, but fail early here for now
            raise ActiveRecord::Rollback
          end
        end
      end
    end

    if result.failure?
      set_errored_end_status
      return result
    end

    result.success!
  end
end
