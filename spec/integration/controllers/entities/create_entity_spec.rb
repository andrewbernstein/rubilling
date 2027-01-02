require "rails_helper"

describe "Creating an entity through the API", type: :request do
  let(:name) { "Tom Swift" }
  let(:external_id) { "12345" }

  def post_entity
    post "/entities", params: { entity: { name: name, external_id: external_id } }, as: :json
  end

  it "persists the entity and returns it" do
    expect { post_entity }.to change(Entity, :count).by(1)

    expect(response).to have_http_status(:created)
    entity = Entity.last
    expect(response.parsed_body["id"]).to eq(entity.id)
    expect(entity.name).to eq(name)
    expect(entity.external_id).to eq(external_id)
  end

  it "creates 2 successful Logs, one for the controller and one for the service" do
    post_entity

    expect(Log.count).to eq(2)
    expect(Log.order(:id).pluck(:action, :status)).to eq([
      [ "EntitiesController::create", Log::SUCCESSFUL ],
      [ "Entities::CreateEntityService", Log::SUCCESSFUL ]
    ])
  end
end
