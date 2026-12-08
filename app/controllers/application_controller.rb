class ApplicationController < ActionController::Base
  helper_method :current_agent, :agent_signed_in?

  private

  def current_agent
    return @current_agent if defined?(@current_agent)

    @current_agent = session[:agent_id] && Agent.find_by(id: session[:agent_id]) || nil
  end

  def agent_signed_in?
    current_agent.present?
  end

  def require_login
    return if agent_signed_in?

    redirect_to login_path, alert: "Veuillez vous connecter pour accéder à cette page."
  end

  def require_admin
    return if current_agent&.admin?

    redirect_to profil_path, alert: "Accès réservé aux administrateurs."
  end
end
