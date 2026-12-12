require "rails_helper"

# integration specs: unlike spec/services/invoices/record_invoice_full_charge_service_spec.rb,
# these call the real services RecordInvoiceFullChargeService depends on and check the records they create
describe Invoices::RecordInvoiceFullChargeService do
  let(:invoice) { create(:invoice, :with_line_item_with_base_adjustment) }
  let(:payment_method) { create(:payment_method) }
  let(:amount_in_cents) { 1000 }
  let(:options) { { expect_no_taxes: true } }

  let(:result) do
    described_class.new(
      invoice: invoice,
      payment_method: payment_method,
      amount_in_cents: amount_in_cents,
      options: options
    ).call
  end

  describe "#call" do
    context "with one line item" do
      it "returns success" do
        expect(result.success?).to eq(true)
        expect(result.errors).to eq([])
      end

      it "creates a Transaction" do
        result
        expect(Transaction.count).to eq(1)
        transaction = Transaction.first
        expect(transaction.payment_method).to eq(payment_method)
        expect(transaction.amount_in_cents).to eq(amount_in_cents)
      end

      it "creates an AppliedTransaction" do
        result
        expect(AppliedTransaction.count).to eq(1)
        applied_transaction = AppliedTransaction.first
        expect(applied_transaction.payment_transaction).to eq(Transaction.first)
        expect(applied_transaction.invoice).to eq(invoice)
        expect(applied_transaction.amount_in_cents).to eq(amount_in_cents)
      end

      it "creates a payment Adjustment and pays off the invoice" do
        # without referencing invoice, the base adjustment isn't created
        invoice
        expect(Adjustment.count).to eq(1)
        result
        expect(Adjustment.count).to eq(2)
        payment_adjustment = Adjustment.find_by(adjustment_type: Adjustment::PAYMENT_TYPE)
        expect(payment_adjustment.invoice).to eq(invoice)
        expect(payment_adjustment.line_item).to eq(invoice.line_items.first)
        expect(payment_adjustment.amount_in_cents).to eq(-1000)
        expect(invoice.reload.total).to eq(0)
        expect(invoice.paid?).to eq(true)
      end

      it "creates a successful Log for every service called" do
        result
        expect(Log.count).to eq(6)
        expect(Log.pluck(:action)).to contain_exactly(
          'Invoices::RecordInvoiceFullChargeService',
          'Invoices::IsInvoiceChargeableService',
          'Transactions::CreateTransactionService',
          'AppliedTransactions::CreateAppliedTransactionService',
          'Adjustments::CreatePaymentAdjustmentService',
          'Adjustments::CreateAdjustmentService'
        )
        expect(Log.pluck(:status).uniq).to eq([ 'successful' ])
      end
    end

    context "with two line items" do
      let(:line_item_2) { create(:line_item, :with_base_adjustment, invoice: invoice) }
      let(:amount_in_cents) { 2000 }

      before do
        invoice.line_items << line_item_2
        invoice.adjustments << line_item_2.base_adjustment
      end

      it "returns success" do
        expect(result.success?).to eq(true)
        expect(result.errors).to eq([])
      end

      it "creates one Transaction and one AppliedTransaction for the full amount" do
        result
        expect(Transaction.count).to eq(1)
        expect(Transaction.first.amount_in_cents).to eq(amount_in_cents)
        expect(AppliedTransaction.count).to eq(1)
        expect(AppliedTransaction.first.amount_in_cents).to eq(amount_in_cents)
      end

      it "creates a payment Adjustment for each line item and pays off the invoice" do
        result
        payment_adjustments = Adjustment.where(adjustment_type: Adjustment::PAYMENT_TYPE)
        expect(payment_adjustments.count).to eq(2)
        expect(payment_adjustments.map(&:line_item)).to contain_exactly(invoice.line_items.first, line_item_2)
        expect(payment_adjustments.map(&:amount_in_cents)).to eq([ -1000, -1000 ])
        expect(invoice.reload.total).to eq(0)
      end

      it "creates a successful Log for every service called" do
        result
        expect(Log.count).to eq(8) # doubled calls to CreatePaymentAdjustmentService and CreateAdjustmentService
        expect(Log.pluck(:status).uniq).to eq([ 'successful' ])
      end
    end

    shared_examples "does not record a charge" do
      it "returns a failed result" do
        expect(result.failure?).to eq(true)
      end

      it "does not create a Transaction, AppliedTransaction, or payment Adjustment" do
        result
        expect(Transaction.count).to eq(0)
        expect(AppliedTransaction.count).to eq(0)
        expect(Adjustment.where(adjustment_type: Adjustment::PAYMENT_TYPE)).to be_empty
      end

      it "creates a failed validation Log" do
        result
        log = Log.find_by(action: 'Invoices::RecordInvoiceFullChargeService')
        expect(log.status).to eq('failed_validation')
      end
    end

    context "when the invoice has already been paid" do
      before do
        described_class.new(
          invoice: invoice,
          payment_method: payment_method,
          amount_in_cents: amount_in_cents,
          options: options
        ).call
      end

      it "returns an already paid error" do
        expect(result.errors).to include("already paid")
      end

      it "does not record a second charge" do
        result
        expect(Transaction.count).to eq(1)
        expect(AppliedTransaction.count).to eq(1)
        expect(Adjustment.where(adjustment_type: Adjustment::PAYMENT_TYPE).count).to eq(1)
      end

      it "creates 2 Logs for the second charge, both failed validation" do
        # the first charge in the before block creates 6 Logs
        expect { result }.to change(Log, :count).by(2)
        second_charge_logs = Log.order(:id).last(2)
        expect(second_charge_logs.map { |log| [ log.action, log.status ] }).to eq([
          [ 'Invoices::RecordInvoiceFullChargeService', 'failed_validation' ],
          [ 'Invoices::IsInvoiceChargeableService', 'failed_validation' ]
        ])
      end
    end

    context "when the invoice is expected to have taxes but doesn't" do
      let(:options) { {} }

      it "returns a no taxes error" do
        expect(result.errors).to eq([ "no taxes" ])
      end

      it "creates 2 Logs, both failed validation" do
        result
        expect(Log.count).to eq(2)
        expect(Log.order(:id).map { |log| [ log.action, log.status ] }).to eq([
          [ 'Invoices::RecordInvoiceFullChargeService', 'failed_validation' ],
          [ 'Invoices::IsInvoiceChargeableService', 'failed_validation' ]
        ])
      end

      include_examples "does not record a charge"
    end

    context "when the amount doesn't match the invoice total" do
      let(:amount_in_cents) { 900 }

      it "returns an amount mismatch error" do
        expect(result.errors).to eq([ "amount in cents does not match invoice total" ])
      end

      it "creates 2 Logs, with only the invoice chargeable check succeeding" do
        result
        expect(Log.count).to eq(2)
        expect(Log.order(:id).map { |log| [ log.action, log.status ] }).to eq([
          [ 'Invoices::RecordInvoiceFullChargeService', 'failed_validation' ],
          [ 'Invoices::IsInvoiceChargeableService', 'successful' ]
        ])
      end

      include_examples "does not record a charge"
    end

    context "when a payment adjustment fails partway through" do
      let(:line_item_2) { create(:line_item, :with_base_adjustment, invoice: invoice) }
      let(:amount_in_cents) { 2000 }
      let(:failed_payment_adjustment_service_double) { double }
      let(:failed_result) do
        failed_result = ServiceResult.new
        failed_result.error!("something went wrong")
      end

      before do
        invoice.line_items << line_item_2
        invoice.adjustments << line_item_2.base_adjustment

        # there's no realistic way to make the real service fail here, so only the second line item's call is stubbed
        allow(Adjustments::CreatePaymentAdjustmentService).to receive(:new).and_call_original
        allow(Adjustments::CreatePaymentAdjustmentService).to receive(:new)
          .with(line_item: line_item_2, amount_in_cents: anything)
          .and_return(failed_payment_adjustment_service_double)
        allow(failed_payment_adjustment_service_double).to receive(:call).and_return(failed_result)
      end

      it "returns the payment adjustment errors" do
        expect(result.errors).to eq([ "something went wrong" ])
      end

      it "rolls back the Transaction, AppliedTransaction, and the first line item's payment Adjustment" do
        result
        expect(Transaction.count).to eq(0)
        expect(AppliedTransaction.count).to eq(0)
        expect(Adjustment.where(adjustment_type: Adjustment::PAYMENT_TYPE)).to be_empty
        expect(invoice.reload.total).to eq(amount_in_cents)
      end

      it "creates 2 Logs" do
        result
        # the Logs for CreateTransactionService, CreateAppliedTransactionService, CreatePaymentAdjustmentService,
        # and CreateAdjustmentService are saved inside the rolled back database transaction, so they're rolled back too
        expect(Log.count).to eq(2)
        expect(Log.order(:id).map { |log| [ log.action, log.status ] }).to eq([
          [ 'Invoices::RecordInvoiceFullChargeService', 'failed_validation' ],
          [ 'Invoices::IsInvoiceChargeableService', 'successful' ]
        ])
      end
    end
  end
end
