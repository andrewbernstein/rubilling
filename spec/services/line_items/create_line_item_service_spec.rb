require "rails_helper"

describe LineItems::CreateLineItemService do
  describe "#call" do
    let(:invoice) { FactoryBot.create(:invoice) }
    let(:variant) { FactoryBot.create(:variant) }
    let(:quantity) { 2 }

    let(:result) do
      described_class.new(
        invoice: invoice,
        variant: variant,
        quantity: quantity
      ).call
    end

    context "with valid parameters" do
      it "returns success" do
        expect(result.success?).to be(true)
        expect(result.errors).to eq([])
      end

      it "creates a new line item" do
        result
        expect(LineItem.count).to eq(1)
        line_item = LineItem.first
        expect(line_item.invoice).to eq(invoice)
        expect(line_item.variant).to eq(variant)
        expect(line_item.quantity).to eq(quantity)
      end
    end

    context "log creation" do
      let(:base_line_item_service_dummy) { double }
      let(:base_line_item_service_result) { ServiceResult.new }

      before do
        allow(Adjustments::CreateBaseAdjustmentService).to receive(:new).and_return(base_line_item_service_dummy)
        allow(base_line_item_service_dummy).to receive(:call).and_return(base_line_item_service_result.success!)
      end

      it "creates a log for the service call" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('LineItems::CreateLineItemService')
        expect(log.status).to eq('successful')
      end
    end

    context "when the base adjustment can't be created" do
      let(:base_adjustment_service_double) { double }

      before do
        failed_result = ServiceResult.new
        failed_result.error!("something went wrong")
        failed_result.error!("something else went wrong")
        allow(Adjustments::CreateBaseAdjustmentService).to receive(:new).and_return(base_adjustment_service_double)
        allow(base_adjustment_service_double).to receive(:call).and_return(failed_result)
      end

      it "does not raise an error" do
        expect { result }.not_to raise_error
      end

      it "returns a failed result with all of the base adjustment errors" do
        expect(result.failure?).to be(true)
        expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
      end

      it "rolls back line item and adjustment creation" do
        result
        expect(LineItem.count).to eq(0)
        expect(Adjustment.count).to eq(0)
      end

      it "creates a failed validation Log" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('LineItems::CreateLineItemService')
        expect(log.status).to eq('errored')
      end
    end
  end
end
