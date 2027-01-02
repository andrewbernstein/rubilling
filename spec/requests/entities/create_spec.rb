require "rails_helper"

describe "POST /entities", type: :request do
  let(:name) { "Tom Swift" }
  let(:external_id) { "12345" }
  let(:params) { { entity: { name: name, external_id: external_id } } }
  let(:entity) { build_stubbed(:entity, name: name, external_id: external_id) }
  let(:service_result) do
    result = ServiceResult.new
    result.entity = entity
    result.success!
  end
  let(:service) { instance_double(Entities::CreateEntityService, call: service_result) }

  before do
    allow(Entities::CreateEntityService).to receive(:new).and_return(service)
  end

  def post_entity(body)
    post "/entities", params: body, as: :json
  end

  context "with valid parameters" do
    it "calls CreateEntityService and returns the entity as JSON with a 201" do
      post_entity(params)

      expect(Entities::CreateEntityService).to have_received(:new).with(name: name, external_id: external_id)
      expect(service).to have_received(:call)

      expect(response).to have_http_status(:created)
      expect(response.media_type).to eq("application/json")

      body = response.parsed_body
      expect(body["id"]).to eq(entity.id)
      expect(body["name"]).to eq(name)
      expect(body["external_id"]).to eq(external_id)
      expect(body.keys).to contain_exactly("id", "name", "external_id", "created_at", "updated_at")
    end

    it "creates a single successful log for the controller call" do
      post_entity(params)

      expect(Log.count).to eq(1)
      log = Log.first
      expect(log.action).to eq("EntitiesController::create")
      expect(log.status).to eq(Log::SUCCESSFUL)
      expect(log.parameters["params"]["entity"]).to eq("name" => name, "external_id" => external_id)
    end
  end

  context "with unpermitted parameters" do
    it "does not pass them to the service" do
      post_entity(entity: { name: name, external_id: external_id, id: 999_999 })

      expect(Entities::CreateEntityService).to have_received(:new).with(name: name, external_id: external_id)
      expect(response).to have_http_status(:created)
    end
  end

  context "with an unwrapped JSON body" do
    it "wraps the attributes under entity and passes them to the service" do
      post_entity(name: name, external_id: external_id)

      expect(Entities::CreateEntityService).to have_received(:new).with(name: name, external_id: external_id)
      expect(response).to have_http_status(:created)
    end
  end

  context "with an empty body" do
    it "returns a 400 and does not call the service" do
      post_entity({})

      expect(response).to have_http_status(:bad_request)
      expect(Entities::CreateEntityService).not_to have_received(:new)
    end

    it "creates a single errored log for the controller call" do
      post_entity({})

      expect(Log.count).to eq(1)
      log = Log.first
      expect(log.action).to eq("EntitiesController::create")
      expect(log.status).to eq(Log::ERRORED)
    end
  end

  context "when the service fails" do
    let(:service_result) do
      result = ServiceResult.new
      result.error!("Name can't be blank")
    end

    it "returns a 422 with the errors" do
      post_entity(params)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to eq("errors" => [ "Name can't be blank" ])
    end

    it "creates a single log for the controller call" do
      post_entity(params)

      expect(Log.count).to eq(1)
      expect(Log.first.action).to eq("EntitiesController::create")
    end
  end
end
