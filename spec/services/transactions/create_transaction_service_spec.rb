require "rails_helper"

describe Transactions::CreateTransactionService do
  describe "#call" do
    let(:payment_method) { FactoryBot.create(:payment_method) }
    let(:amount_in_cents) { 100 }

    let(:result) do
      described_class.new(
        payment_method: payment_method,
        amount_in_cents: amount_in_cents
      ).call
    end

    context "with valid parameters" do
      it "creates a transaction and returns it in a successful result" do
        expect(result.success?).to be(true)
        expect(Transaction.count).to eq(1)
        last_transaction = Transaction.last
        expect(result.payment_transaction).to eq(last_transaction)
        expect(last_transaction.payment_method).to eq(payment_method)
        expect(last_transaction.amount_in_cents).to eq(amount_in_cents)
      end

      it "creates a successful log for the service call" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('Transactions::CreateTransactionService')
        expect(log.status).to eq('successful')
      end
    end

    context "without a payment method" do
      let(:payment_method) { nil }

      it "does not create a transaction and returns a failed result" do
        expect(result.failure?).to be(true)
        expect(result.errors).to be_present
        expect(Transaction.count).to eq(0)
      end

      it "creates an errored log for the service call" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('Transactions::CreateTransactionService')
        expect(log.status).to eq('errored')
      end
    end
  end
end
