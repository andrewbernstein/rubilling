require "rails_helper"

describe Tax::CreateTaxAdjustmentsService do
  context "#call" do
    let(:result) { described_class.new(adjustment_info: adjustment_info).call }
    let(:adjustment_info) { [] }
    let(:create_tax_adjustment_service_double) { double }

    before do
      allow(Adjustments::CreateTaxAdjustmentService).to receive(:new).and_return(create_tax_adjustment_service_double)
      allow(create_tax_adjustment_service_double).to receive(:call).and_return(ServiceResult.new.success!)
    end

    context "with one line item with one tax adjustment info" do
      let(:line_item) { create(:line_item, :with_base_adjustment) }
      let(:adjustment_info) do
        [
          {
            line_item_id: line_item.id,
            tax_adjustment_info: [
              {
                amount_in_cents: 100
              }
            ]
          }
        ]
      end

      it "calls Adjustments::CreateTaxAdjustmentService once" do
        result
        expect(Adjustments::CreateTaxAdjustmentService).to have_received(:new).with(
          line_item: line_item,
          amount_in_cents: 100
        )
        expect(create_tax_adjustment_service_double).to have_received(:call).once
      end

      it "returns success" do
        expect(result.success?).to be(true)
        expect(result.errors).to eq([])
      end

      it "creates a successful Log" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('Tax::CreateTaxAdjustmentsService')
        expect(log.status).to eq('successful')
      end
    end

    context "with two line items each with one tax adjustment info" do
      let(:line_item1) { create(:line_item, :with_base_adjustment) }
      let(:line_item2) { create(:line_item, :with_base_adjustment) }
      let(:adjustment_info) do
        [
          {
            line_item_id: line_item1.id,
            tax_adjustment_info: [
              {
                amount_in_cents: 100
              }
            ]
          },
          {
            line_item_id: line_item2.id,
            tax_adjustment_info: [
              {
                amount_in_cents: 200
              }
            ]
          }
        ]
      end

      it "calls Adjustments::CreateTaxAdjustmentService twice" do
        result
        expect(Adjustments::CreateTaxAdjustmentService).to have_received(:new).with(
          line_item: line_item1,
          amount_in_cents: 100
        )
        expect(Adjustments::CreateTaxAdjustmentService).to have_received(:new).with(
          line_item: line_item2,
          amount_in_cents: 200
        )
        expect(create_tax_adjustment_service_double).to have_received(:call).twice
      end

      it "returns success" do
        expect(result.success?).to be(true)
        expect(result.errors).to eq([])
      end

      it "creates a successful Log" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('Tax::CreateTaxAdjustmentsService')
        expect(log.status).to eq('successful')
      end
    end

    context "with two line items each with two tax adjustment infos" do
      let(:line_item1) { create(:line_item, :with_base_adjustment) }
      let(:line_item2) { create(:line_item, :with_base_adjustment) }
      let(:adjustment_info) do
        [
          {
            line_item_id: line_item1.id,
            tax_adjustment_info: [
              {
                amount_in_cents: 100
              },
              {
                amount_in_cents: 300
              }
            ]
          },
          {
            line_item_id: line_item2.id,
            tax_adjustment_info: [
              {
                amount_in_cents: 200
              },
              {
                amount_in_cents: 400
              }
            ]
          }
        ]
      end

      it "calls Adjustments::CreateTaxAdjustmentService four times" do
        result
        expect(Adjustments::CreateTaxAdjustmentService).to have_received(:new).with(
          line_item: line_item1,
          amount_in_cents: 100
        )
        expect(Adjustments::CreateTaxAdjustmentService).to have_received(:new).with(
          line_item: line_item1,
          amount_in_cents: 300
        )
        expect(Adjustments::CreateTaxAdjustmentService).to have_received(:new).with(
          line_item: line_item2,
          amount_in_cents: 200
        )
        expect(Adjustments::CreateTaxAdjustmentService).to have_received(:new).with(
          line_item: line_item2,
          amount_in_cents: 400
        )
        expect(create_tax_adjustment_service_double).to have_received(:call).exactly(4).times
      end

      it "returns success" do
        expect(result.success?).to be(true)
        expect(result.errors).to eq([])
      end

      it "creates a successful Log" do
        result
        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq('Tax::CreateTaxAdjustmentsService')
        expect(log.status).to eq('successful')
      end
    end

    context "when a tax adjustment can't be created" do
      let(:line_item1) { create(:line_item, :with_base_adjustment) }
      let(:line_item2) { create(:line_item, :with_base_adjustment) }
      let(:adjustment_info) do
        [
          {
            line_item_id: line_item1.id,
            tax_adjustment_info: [
              {
                amount_in_cents: 100
              }
            ]
          },
          {
            line_item_id: line_item2.id,
            tax_adjustment_info: [
              {
                amount_in_cents: 200
              }
            ]
          }
        ]
      end
      let(:failed_tax_adjustment_service_double) { double }

      before do
        failed_result = ServiceResult.new
        failed_result.error!("something went wrong")
        failed_result.error!("something else went wrong")
        allow(failed_tax_adjustment_service_double).to receive(:call).and_return(failed_result)
      end

      context "when the first tax adjustment fails" do
        before do
          allow(Adjustments::CreateTaxAdjustmentService).to receive(:new)
            .with(line_item: line_item1, amount_in_cents: 100)
            .and_return(failed_tax_adjustment_service_double)
        end

        it "does not raise an error" do
          expect { result }.not_to raise_error
        end

        it "returns a failed result with all of the tax adjustment errors" do
          expect(result.failure?).to be(true)
          expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
        end

        it "stops without trying to create the second tax adjustment" do
          result
          expect(Adjustments::CreateTaxAdjustmentService).not_to have_received(:new).with(
            line_item: line_item2,
            amount_in_cents: 200
          )
          expect(create_tax_adjustment_service_double).not_to have_received(:call)
        end

        it "creates an errored Log" do
          result
          expect(Log.count).to eq(1)
          log = Log.first
          expect(log.action).to eq('Tax::CreateTaxAdjustmentsService')
          expect(log.status).to eq('errored')
        end
      end

      context "when the second tax adjustment fails" do
        before do
          # create the first tax adjustment for real so we can check that it's rolled back
          allow(Adjustments::CreateTaxAdjustmentService).to receive(:new).and_call_original
          allow(Adjustments::CreateTaxAdjustmentService).to receive(:new)
            .with(line_item: line_item2, amount_in_cents: 200)
            .and_return(failed_tax_adjustment_service_double)
        end

        it "returns a failed result with all of the tax adjustment errors" do
          expect(result.failure?).to be(true)
          expect(result.errors).to eq([ "something went wrong", "something else went wrong" ])
        end

        it "rolls back the first tax adjustment" do
          result
          expect(Adjustment.where(adjustment_type: Adjustment::TAX_TYPE)).to be_empty
          expect(Adjustment.count).to eq(2) # just the base adjustments
        end

        it "creates an errored Log" do
          result
          expect(Log.count).to eq(1)
          log = Log.first
          expect(log.action).to eq('Tax::CreateTaxAdjustmentsService')
          expect(log.status).to eq('errored')
        end
      end
    end
  end
end
