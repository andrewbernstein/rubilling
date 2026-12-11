class Transactions::CreateTransactionService
  prepend ServiceMonitoring

  def initialize(payment_method:, amount_in_cents:)
    @payment_method = payment_method
    @amount_in_cents = amount_in_cents
  end

  def call
    result = ServiceResult.new

    payment_transaction = Transaction.new(
      payment_method: @payment_method,
      amount_in_cents: @amount_in_cents
    )
    payment_transaction.save

    if payment_transaction.errors.present?
      payment_transaction.errors.each { |error| result.error!(error.full_message) }
      set_errored_end_status
      result
    else
      result.payment_transaction = payment_transaction
      result.success!
    end
  end
end
