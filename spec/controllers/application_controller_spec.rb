require "rails_helper"

describe ApplicationController, type: :controller do
  controller(described_class) do
    def index
      render json: { ok: true }
    end

    def create
      raise StandardError, "boom"
    end
  end

  describe "controller monitoring" do
    context "when the action succeeds" do
      it "renders the action's response" do
        get :index

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq("ok" => true)
      end

      it "creates a single successful log for the controller call" do
        get :index, params: { foo: "bar" }

        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq("#{controller.class}::index")
        expect(log.status).to eq(Log::SUCCESSFUL)
        expect(log.parameters["params"]).to include("foo" => "bar", "action" => "index")
      end
    end

    context "when the action raises" do
      it "re-raises the error" do
        expect { post :create }.to raise_error(StandardError, "boom")
      end

      it "creates a single errored log for the controller call" do
        begin
          post :create
        rescue StandardError
          # the error itself is covered above
        end

        expect(Log.count).to eq(1)
        log = Log.first
        expect(log.action).to eq("#{controller.class}::create")
        expect(log.status).to eq(Log::ERRORED)
      end
    end
  end
end
