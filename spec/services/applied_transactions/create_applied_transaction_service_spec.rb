require "rails_helper"

describe AppliedTransactions::CreateAppliedTransactionService do
  describe "#call" do
    let(:invoice) { FactoryBot.create(:invoice) }
    let(:payment_transaction) { FactoryBot.create(:payment_transaction) }
    let(:amount_in_cents) { 100 }

    let(:result) do
      described_class.new(
        invoice: invoice,
        payment_transaction: payment_transaction,
        amount_in_cents: amount_in_cents
      ).call
    end

    context "with valid parameters" do
      it "creates an applied transaction and returns it in a successful result" do
        expect(result.success?).to be(true)
        expect(AppliedTransaction.count).to eq(1)
        last_applied_transaction = AppliedTransaction.last
        expect(result.applied_transaction).to eq(last_applied_transaction)
        expect(last_applied_transaction.invoice).to eq(invoice)
        expect(last_applied_transaction.payment_transaction).to eq(payment_transaction)
        expect(last_applied_transaction.amount_in_cents).to eq(amount_in_cents)
      end

      it "creates a successful log for the service call" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('AppliedTransactions::CreateAppliedTransactionService')
        expect(log.status).to eq('successful')
      end
    end

    context "without an invoice" do
      let(:invoice) { nil }

      it "does not create an applied transaction and returns a failed result" do
        expect(result.failure?).to be(true)
        expect(result.errors).to be_present
        expect(AppliedTransaction.count).to eq(0)
      end

      it "creates an errored log for the service call" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('AppliedTransactions::CreateAppliedTransactionService')
        expect(log.status).to eq('errored')
      end
    end

    context "without a payment transaction" do
      let(:payment_transaction) { nil }

      it "does not create an applied transaction and returns a failed result" do
        expect(result.failure?).to be(true)
        expect(result.errors).to be_present
        expect(AppliedTransaction.count).to eq(0)
      end

      it "creates an errored log for the service call" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('AppliedTransactions::CreateAppliedTransactionService')
        expect(log.status).to eq('errored')
      end
    end
  end
end
