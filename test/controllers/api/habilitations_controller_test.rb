# frozen_string_literal: true

require "test_helper"

module Api
  class HabilitationsControllerTest < ActionController::TestCase
    setup do
      @instructeur = Role.find_or_create_by!(application: "anaco", code: "instructeur") { |r| r.libelle = "Instructeur" }
      @valideur    = Role.find_or_create_by!(application: "anaco", code: "valideur") { |r| r.libelle = "Valideur" }
      @admin_role  = Role.find_or_create_by!(application: "budgetlab", code: "administrateur") { |r| r.libelle = "Administrateur" }
      @eco  = Service.find_or_create_by!(application: "anaco", libelle: "DCB Economie")
      @agri = Service.find_or_create_by!(application: "anaco", libelle: "DCB Agriculture")

      # Gestionnaire DCB Economie
      @gestionnaire = Agent.create!(email: "gest-eco@x.fr", status: "active")
      @gestionnaire.habilitations.create!(application: "anaco", role: @valideur, service: @eco, gestionnaire: true)

      # Un agent habilité dans chaque service (pour le cloisonnement)
      @eco_agent = Agent.create!(email: "membre-eco@x.fr", status: "active")
      @eco_hab = @eco_agent.habilitations.create!(application: "anaco", role: @instructeur, service: @eco)
      @agri_agent = Agent.create!(email: "membre-agri@x.fr", status: "active")
      @agri_hab = @agri_agent.habilitations.create!(application: "anaco", role: @instructeur, service: @agri)
    end

    def login(agent) = @request.session[:agent_id] = agent.id

    def admin_agent
      a = Agent.create!(email: "admin@x.fr", status: "active")
      a.habilitations.create!(application: "budgetlab", role: @admin_role)
      a
    end

    def plain_agent
      a = Agent.create!(email: "plain@x.fr", status: "active")
      a.habilitations.create!(application: "anaco", role: @instructeur, service: @eco)
      a
    end

    # --- index ---

    test "index 401 sans session" do
      get :index, params: { app: "anaco" }
      assert_response :unauthorized
    end

    test "index 400 application inconnue" do
      login(@gestionnaire)
      get :index, params: { app: "zzz" }
      assert_response :bad_request
    end

    test "index 403 pour un simple habilité (non gestionnaire)" do
      login(plain_agent)
      get :index, params: { app: "anaco" }
      assert_response :forbidden
    end

    test "index gestionnaire ne voit que son service" do
      login(@gestionnaire)
      get :index, params: { app: "anaco" }
      assert_response :ok
      body = JSON.parse(@response.body)
      assert body.all? { |h| h["service"] == "DCB Economie" }, "services renvoyés : #{body.map { _1['service'] }.uniq}"
      refute_includes body.map { |h| h["agent"]["email"] }, "membre-agri@x.fr"
    end

    test "index admin voit tous les services" do
      login(admin_agent)
      get :index, params: { app: "anaco" }
      assert_response :ok
      services = JSON.parse(@response.body).map { |h| h["service"] }.uniq.sort
      assert_equal ["DCB Agriculture", "DCB Economie"], services
    end

    # --- create ---

    test "create gestionnaire ajoute un agent dans SON service, agent pending créé" do
      login(@gestionnaire)
      assert_difference -> { Agent.count } => 1, -> { Habilitation.count } => 1 do
        post :create, params: { app: "anaco", email: "Nouveau@X.FR", role: "instructeur" }
      end
      assert_response :created
      body = JSON.parse(@response.body)
      assert_equal "DCB Economie", body["service"]
      assert_equal "instructeur", body["role"]
      assert_equal false, body["gestionnaire"]
      agent = Agent.find_by(email: "nouveau@x.fr")
      assert_equal "pending", agent.status
      assert_equal @gestionnaire.id, agent.habilitations.first.granted_by_agent_id
    end

    test "create ignore gestionnaire=true demandé par un gestionnaire" do
      login(@gestionnaire)
      post :create, params: { app: "anaco", email: "n2@x.fr", role: "instructeur", gestionnaire: "true" }
      assert_response :created
      assert_equal false, JSON.parse(@response.body)["gestionnaire"]
    end

    test "create admin peut nommer un gestionnaire et choisir le service" do
      login(admin_agent)
      post :create, params: { app: "anaco", email: "n3@x.fr", role: "valideur", service_id: @agri.id, gestionnaire: "true" }
      assert_response :created
      body = JSON.parse(@response.body)
      assert_equal true, body["gestionnaire"]
      assert_equal "DCB Agriculture", body["service"]
    end

    test "create 422 rôle inconnu" do
      login(@gestionnaire)
      post :create, params: { app: "anaco", email: "n4@x.fr", role: "nexistepas" }
      assert_response :unprocessable_entity
    end

    test "create 409 si l'agent a déjà une habilitation sur l'application" do
      login(@gestionnaire)
      post :create, params: { app: "anaco", email: @eco_agent.email, role: "instructeur" }
      assert_response :conflict
    end

    test "create 403 pour un simple habilité" do
      login(plain_agent)
      post :create, params: { app: "anaco", email: "n5@x.fr", role: "instructeur" }
      assert_response :forbidden
    end

    # --- update ---

    test "update gestionnaire change le rôle dans son service" do
      login(@gestionnaire)
      patch :update, params: { id: @eco_hab.id, role: "valideur" }
      assert_response :ok
      assert_equal "valideur", @eco_hab.reload.role.code
    end

    test "update 403 sur une habilitation d'un autre service" do
      login(@gestionnaire)
      patch :update, params: { id: @agri_hab.id, role: "valideur" }
      assert_response :forbidden
      assert_equal "instructeur", @agri_hab.reload.role.code
    end

    test "update 404 si inexistant" do
      login(@gestionnaire)
      patch :update, params: { id: 0, role: "valideur" }
      assert_response :not_found
    end

    # --- destroy ---

    test "destroy retire l'accès de façon réversible (active=false)" do
      login(@gestionnaire)
      delete :destroy, params: { id: @eco_hab.id }
      assert_response :no_content
      assert_equal false, @eco_hab.reload.active
    end

    test "destroy 422 si on retire sa propre habilitation" do
      own = @gestionnaire.habilitations.first
      login(@gestionnaire)
      delete :destroy, params: { id: own.id }
      assert_response :unprocessable_entity
      assert_equal true, own.reload.active
    end

    test "destroy 403 sur un autre service" do
      login(@gestionnaire)
      delete :destroy, params: { id: @agri_hab.id }
      assert_response :forbidden
      assert_equal true, @agri_hab.reload.active
    end
  end
end
