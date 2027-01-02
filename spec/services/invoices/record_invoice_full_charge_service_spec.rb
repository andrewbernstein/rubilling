require "rails_helper"

describe Invoices::RecordInvoiceFullChargeService do
  let(:invoice) { create(:invoice, :with_line_item_with_base_adjustment) }
  let(:payment_method) { create(:payment_method) }
  let(:amount_in_cents) { 1000 }
  let(:options) { { expect_no_taxes: true } }

  let(:is_invoice_chargeable_service_double) { double }
  let(:is_invoice_chargeable_service_result) { ServiceResult.new(chargeable: true) }

  let(:payment_transaction) { build_stubbed(:payment_transaction) }
  let(:create_transaction_service_double) { double }
  let(:create_transaction_service_result) do
    ServiceResult.new(payment_transaction: payment_transaction).success!
  end

  let(:create_applied_transaction_service_double) { double }
  let(:create_applied_transaction_service_result) do
    ServiceResult.new(applied_transaction: build_stubbed(:applied_transaction)).success!
  end

  let(:create_payment_adjustment_service_double) { double }
  let(:create_payment_adjustment_service_result) do
    ServiceResult.new(adjustment: build_stubbed(:adjustment)).success!
  end

  let(:failed_result) do
    failed_result = ServiceResult.new
    failed_result.error!("something went wrong")
    failed_result.error!("something else went wrong")
    failed_result
  end

  let(:result) do
    described_class.new(
      invoice: invoice,
      payment_method: payment_method,
      amount_in_cents: amount_in_cents,
      options: options
    ).call
  end

  before do
    allow(Invoices::IsInvoiceChargeableService).to receive(:new).and_return(
      is_invoice_chargeable_service_double
    )
    allow(is_invoice_chargeable_service_double).to receive(:call).and_return(
      is_invoice_chargeable_service_result
    )

    allow(Transactions::CreateTransactionService).to receive(:new).and_return(
      create_transaction_service_double
    )
    allow(create_transaction_service_double).to receive(:call).and_return(
      create_transaction_service_result
    )

    allow(AppliedTransactions::CreateAppliedTransactionService).to receive(:new).and_return(
      create_applied_transaction_service_double
    )
    allow(create_applied_transaction_service_double).to receive(:call).and_return(
      create_applied_transaction_service_result
    )

    allow(Adjustments::CreatePaymentAdjustmentService).to receive(:new).and_return(
      create_payment_adjustment_service_double
    )
    allow(create_payment_adjustment_service_double).to receive(:call).and_return(
      create_payment_adjustment_service_result
    )
  end

  describe "#call" do
    context "validation" do
      it "calls Invoices::IsInvoiceChargeableService" do
        result
        expect(Invoices::IsInvoiceChargeableService).to have_received(:new).with(
          invoice: invoice,
          expect_no_taxes: true
        )
        expect(is_invoice_chargeable_service_double).to have_received(:call)
      end

      context "when an invoice is not chargeable" do
        let(:is_invoice_chargeable_service_result) do
          result = ServiceResult.new(chargeable: false)
          result.error!("totally a real error")
        end

        it "returns the error" do
          expect(result.success?).to eq(false)
          expect(result.errors).to eq([ "totally a real error" ])
        end

        it "does not record a charge" do
          result
          expect(Transactions::CreateTransactionService).not_to have_received(:new)
          expect(AppliedTransactions::CreateAppliedTransactionService).not_to have_received(:new)
          expect(Adjustments::CreatePaymentAdjustmentService).not_to have_received(:new)
        end

        it "creates a validation failed Log" do
          result
          expect(Log.count).to eq(1)
          log = Log.first
          expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
          expect(log.status).to eq('failed_validation')
        end
      end

      context "when a non-full charge is passed in" do
        context "overpayment" do
          let(:amount_in_cents) { 1100 }

          it "returns an error" do
            expect(result.success?).to eq(false)
            expect(result.errors).to eq([ "amount in cents does not match invoice total" ])
          end

          it "does not record a charge" do
            result
            expect(Transactions::CreateTransactionService).not_to have_received(:new)
            expect(AppliedTransactions::CreateAppliedTransactionService).not_to have_received(:new)
            expect(Adjustments::CreatePaymentAdjustmentService).not_to have_received(:new)
          end

          it "creates a validation failed Log" do
            result
            expect(Log.count).to eq(1)
            log = Log.first
            expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
            expect(log.status).to eq('failed_validation')
          end
        end

        context "underpayment" do
          let(:amount_in_cents) { 900 }

          it "returns an error" do
            expect(result.success?).to eq(false)
            expect(result.errors).to eq([ "amount in cents does not match invoice total" ])
          end

          it "does not record a charge" do
            result
            expect(Transactions::CreateTransactionService).not_to have_received(:new)
            expect(AppliedTransactions::CreateAppliedTransactionService).not_to have_received(:new)
            expect(Adjustments::CreatePaymentAdjustmentService).not_to have_received(:new)
          end

          it "creates a validation failed Log" do
            result
            expect(Log.count).to eq(1)
            log = Log.first
            expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
            expect(log.status).to eq('failed_validation')
          end
        end
      end
    end

    context "recording charges" do
      context "with one line item" do
        it "returns success" do
          expect(result.success?).to eq(true)
          expect(result.errors).to eq([])
        end

        it "calls Transactions::CreateTransactionService" do
          result
          expect(Transactions::CreateTransactionService).to have_received(:new).with(
            payment_method: payment_method,
            amount_in_cents: amount_in_cents
          )
          expect(create_transaction_service_double).to have_received(:call)
        end

        it "calls AppliedTransactions::CreateAppliedTransactionService with the created transaction" do
          result
          expect(AppliedTransactions::CreateAppliedTransactionService).to have_received(:new).with(
            invoice: invoice,
            payment_transaction: payment_transaction,
            amount_in_cents: amount_in_cents
          )
          expect(create_applied_transaction_service_double).to have_received(:call)
        end

        it "calls Adjustments::CreatePaymentAdjustmentService for the line item" do
          result
          expect(Adjustments::CreatePaymentAdjustmentService).to have_received(:new).once
          expect(Adjustments::CreatePaymentAdjustmentService).to have_received(:new).with(
            line_item: invoice.line_items.first,
            amount_in_cents: 1000
          )
          expect(create_payment_adjustment_service_double).to have_received(:call).once
        end

        it "creates a successful Log" do
          result
          expect(Log.count).to eq(1)
          log = Log.first
          expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
          expect(log.status).to eq('successful')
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

        it "calls Transactions::CreateTransactionService once for the full amount" do
          result
          expect(Transactions::CreateTransactionService).to have_received(:new).once
          expect(Transactions::CreateTransactionService).to have_received(:new).with(
            payment_method: payment_method,
            amount_in_cents: amount_in_cents
          )
        end

        it "calls AppliedTransactions::CreateAppliedTransactionService once for the full amount" do
          result
          expect(AppliedTransactions::CreateAppliedTransactionService).to have_received(:new).once
          expect(AppliedTransactions::CreateAppliedTransactionService).to have_received(:new).with(
            invoice: invoice,
            payment_transaction: payment_transaction,
            amount_in_cents: amount_in_cents
          )
        end

        it "calls Adjustments::CreatePaymentAdjustmentService for each line item" do
          result
          expect(Adjustments::CreatePaymentAdjustmentService).to have_received(:new).twice
          expect(Adjustments::CreatePaymentAdjustmentService).to have_received(:new).with(
            line_item: invoice.line_items.first,
            amount_in_cents: 1000
          )
          expect(Adjustments::CreatePaymentAdjustmentService).to have_received(:new).with(
            line_item: line_item_2,
            amount_in_cents: 1000
          )
          expect(create_payment_adjustment_service_double).to have_received(:call).twice
        end

        it "creates a successful Log" do
          result
          expect(Log.count).to eq(1)
          log = Log.first
          expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
          expect(log.status).to eq('successful')
        end
      end

      context "when a Transaction can't be created" do
        let(:create_transaction_service_result) { failed_result }

        it "does not raise an error" do
          expect { result }.not_to raise_error
        end

        it "returns a failed result with the transaction errors" do
          expect(result.failure?).to be(true)
          expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
        end

        it "does not try to create an AppliedTransaction or payment adjustments" do
          result
          expect(AppliedTransactions::CreateAppliedTransactionService).not_to have_received(:new)
          expect(Adjustments::CreatePaymentAdjustmentService).not_to have_received(:new)
        end

        it "creates a single failed validation Log" do
          result
          expect(Log.count).to eq(1)
          log = Log.first
          expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
          expect(log.status).to eq('failed_validation')
        end
      end

      context "when an AppliedTransaction can't be created" do
        let(:create_applied_transaction_service_result) { failed_result }

        it "does not raise an error" do
          expect { result }.not_to raise_error
        end

        it "returns a failed result with the applied transaction errors" do
          expect(result.failure?).to be(true)
          expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
        end

        it "does not try to create payment adjustments" do
          result
          expect(Adjustments::CreatePaymentAdjustmentService).not_to have_received(:new)
        end

        it "creates a single failed validation Log" do
          result
          expect(Log.count).to eq(1)
          log = Log.first
          expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
          expect(log.status).to eq('failed_validation')
        end
      end

      context "when a payment adjustment can't be created" do
        let(:create_payment_adjustment_service_result) { failed_result }

        context "with one line item" do
          it "does not raise an error" do
            expect { result }.not_to raise_error
          end

          it "returns a failed result with all of the payment adjustment errors" do
            expect(result.failure?).to be(true)
            expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
          end

          it "creates a single failed validation Log" do
            result
            expect(Log.count).to eq(1)
            log = Log.first
            expect(log.action).to eq('Invoices::RecordInvoiceFullChargeService')
            expect(log.status).to eq('failed_validation')
          end

          context "when records were created earlier in the database transaction" do
            before do
              # stand in for CreateTransactionService actually writing a Transaction, so we can check it's rolled back
              allow(create_transaction_service_double).to receive(:call) do
                create(:payment_transaction, payment_method: payment_method, amount_in_cents: amount_in_cents)
                create_transaction_service_result
              end
            end

            it "rolls them back" do
              result
              expect(Transaction.count).to eq(0)
            end
          end
        end

        context "with two line items" do
          let(:line_item_2) { create(:line_item, :with_base_adjustment, invoice: invoice) }
          let(:amount_in_cents) { 2000 }

          before do
            invoice.line_items << line_item_2
            invoice.adjustments << line_item_2.base_adjustment
          end

          context "when the second payment adjustment fails" do
            let(:failed_payment_adjustment_service_double) { double }

            before do
              allow(failed_payment_adjustment_service_double).to receive(:call).and_return(failed_result)
              allow(Adjustments::CreatePaymentAdjustmentService).to receive(:new)
                .with(line_item: invoice.line_items.first, amount_in_cents: anything)
                .and_return(create_payment_adjustment_service_double)
              allow(Adjustments::CreatePaymentAdjustmentService).to receive(:new)
                .with(line_item: line_item_2, amount_in_cents: anything)
                .and_return(failed_payment_adjustment_service_double)
              allow(create_payment_adjustment_service_double).to receive(:call).and_return(
                ServiceResult.new(adjustment: build_stubbed(:adjustment)).success!
              )
            end

            it "returns a failed result with the payment adjustment errors" do
              expect(result.failure?).to be(true)
              expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
            end
          end

          context "when the first payment adjustment fails" do
            it "stops without trying to create the second payment adjustment" do
              result
              expect(Adjustments::CreatePaymentAdjustmentService).to have_received(:new).once
              expect(create_payment_adjustment_service_double).to have_received(:call).once
            end

            it "returns a failed result with only the first payment adjustment's errors" do
              expect(result.failure?).to be(true)
              expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
            end
          end
        end
      end
    end
  end
end
