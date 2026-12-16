# frozen_string_literal: true

require "test_helper"

module Api
  class AgentsControllerTest < ActionController::TestCase
    setup do
      @role    = Role.find_or_create_by!(application: "anaco", code: "instructeur") { |r| r.libelle = "Instructeur" }
      @service = Service.find_or_create_by!(application: "anaco", libelle: "DCB Economie")
      @agent   = Agent.create!(email: "agent-api-test@example.fr", status: "active",
                               proconnect_sub: "sub-api-test", given_name: "Alex",
                               usual_name: "Leschi", organization_label: "Min. Finances")
    end

    test "400 quand l'application est inconnue" do
      @request.session[:agent_id] = @agent.id
      get :me, params: { app: "n_existe_pas" }
      assert_response :bad_request
    end

    test "400 quand le paramètre app est absent" do
      @request.session[:agent_id] = @agent.id
      get :me
      assert_response :bad_request
    end

    test "401 sans session budgetlab" do
      get :me, params: { app: "anaco" }
      assert_response :unauthorized
    end

    test "403 quand l'agent n'a pas d'habilitation active sur l'application" do
      @request.session[:agent_id] = @agent.id
      get :me, params: { app: "anaco" }
      assert_response :forbidden
    end

    test "403 quand l'agent est désactivé" do
      @agent.habilitations.create!(application: "anaco", role: @role, service: @service, active: true)
      @agent.update!(status: "disabled")
      @request.session[:agent_id] = @agent.id
      get :me, params: { app: "anaco" }
      assert_response :forbidden
    end

    test "403 quand l'habilitation est retirée (active = false)" do
      @agent.habilitations.create!(application: "anaco", role: @role, service: @service, active: false)
      @request.session[:agent_id] = @agent.id
      get :me, params: { app: "anaco" }
      assert_response :forbidden
    end

    test "200 et payload attendu quand l'agent est habilité" do
      @agent.habilitations.create!(application: "anaco", role: @role, service: @service, active: true)
      @request.session[:agent_id] = @agent.id
      get :me, params: { app: "anaco" }

      assert_response :ok
      assert_equal "no-store", @response.headers["Cache-Control"]
      body = JSON.parse(@response.body)
      assert_equal "sub-api-test", body["sub"]
      assert_equal "Alex Leschi", body["display_name"]
      assert_equal "anaco", body["application"]
      assert_equal "instructeur", body["role"]
      assert_equal "Instructeur", body["role_libelle"]
      assert_equal "DCB Economie", body["service"]
      assert_equal false, body["gestionnaire"]
    end
  end
end
