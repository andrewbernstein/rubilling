class Invoices::RecordInvoiceFullChargeService
  prepend ServiceMonitoring

  def initialize(invoice:, payment_method:, amount_in_cents:, options: {})
    @invoice = invoice
    @payment_method = payment_method
    @amount_in_cents = amount_in_cents
    @options = options
  end

  def call
    result = ServiceResult.new

    # validate that the invoice is in a chargeable state
    validation_result = Invoices::IsInvoiceChargeableService.new(
      invoice: @invoice,
      expect_no_taxes: @options[:expect_no_taxes] || false
    ).call
    if validation_result.failure?
      set_failed_validation_end_status
      return validation_result
    end

    # for now, we're not supporting over- or under-payment of invoices
    # TODO: support overpayment or underpayment of invoices!
    # (probably in a separate service as we may or may not have specific invoices to apply the payment to yet)
    if @amount_in_cents != @invoice.total
      set_failed_validation_end_status
      result.error!("amount in cents does not match invoice total")
      return result
    end

    # we've received notification that an invoice has been charged, so we have to create lots of models in a transaction for consistency
    Invoice.transaction do
      transaction_result = Transactions::CreateTransactionService.new(
        payment_method: @payment_method,
        amount_in_cents: @amount_in_cents
      ).call
      if transaction_result.failure?
        transaction_result.errors.each { |error| result.error!(error) }
        # ActiveRecord::Rollback is caught by the transaction block, so it rolls back without raising to our caller
        raise ActiveRecord::Rollback
      end

      applied_transaction_result = AppliedTransactions::CreateAppliedTransactionService.new(
        invoice: @invoice,
        payment_transaction: transaction_result.payment_transaction,
        amount_in_cents: @amount_in_cents
      ).call
      if applied_transaction_result.failure?
        applied_transaction_result.errors.each { |error| result.error!(error) }
        # ActiveRecord::Rollback is caught by the transaction block, so it rolls back without raising to our caller
        raise ActiveRecord::Rollback
      end

      # since we've paid the whole invoice, we can just create payment adjustments for each line item on the invoice
      @invoice.line_items.each do |line_item|
        payment_adjustment_result = Adjustments::CreatePaymentAdjustmentService.new(
          line_item: line_item,
          amount_in_cents: line_item.total
        ).call
        if payment_adjustment_result.failure?
          payment_adjustment_result.errors.each { |error| result.error!(error) }
          # ActiveRecord::Rollback is caught by the transaction block, so it rolls back without raising to our caller
          # there's potentially an argument for not cancelling the transaction immediately, but fail early here for now
          raise ActiveRecord::Rollback
        end
      end
    end

    if result.failure?
      set_failed_validation_end_status
      return result
    end

    result.success!
  end
end
