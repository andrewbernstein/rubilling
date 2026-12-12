class AppliedTransactions::CreateAppliedTransactionService
  prepend ServiceMonitoring

  def initialize(invoice:, payment_transaction:, amount_in_cents:)
    @invoice = invoice
    @payment_transaction = payment_transaction
    @amount_in_cents = amount_in_cents
  end

  def call
    result = ServiceResult.new

    applied_transaction = AppliedTransaction.new(
      invoice: @invoice,
      payment_transaction: @payment_transaction,
      amount_in_cents: @amount_in_cents
    )
    applied_transaction.save

    if applied_transaction.errors.present?
      applied_transaction.errors.each { |error| result.error!(error.full_message) }
      set_errored_end_status
      result
    else
      result.applied_transaction = applied_transaction
      result.success!
    end
  end
end
