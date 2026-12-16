Rails.application.routes.draw do
  ActiveAdmin.routes(self)
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Defines the root path route ("/")
  root 'pages#index'

  # Authentification ProConnect
  get    '/login', to: 'sessions#new', as: :login
  # Callback OIDC : le fournisseur redirige ici après authentification
  match  '/auth/proconnect/callback', to: 'sessions#create', via: %i[get post], as: :proconnect_callback
  get    '/auth/failure', to: 'sessions#failure'
  # Déconnexion (RP-initiated logout vers ProConnect) et son callback
  delete '/logout', to: 'sessions#destroy', as: :logout
  get    '/auth/proconnect/logout/callback', to: 'sessions#logout_callback', as: :proconnect_logout_callback

  # Profil de l'agent connecté ; la fiche d'un agent donné est /agents/:id (réservée aux admins)
  get '/profil', to: 'agents#show', as: :profil

  # Référentiels et agents (gestion réservée aux administrateurs budgetlab, cf. before_action)
  resources :services, only: %i[new create edit update destroy]
  resources :roles, only: %i[new create edit update destroy]
  resources :agents, only: %i[index new show create destroy] do
    resources :habilitations, only: %i[new create edit update]
  end

  # API interne consommée par les applications satellites (anaco, opera, repere3).
  # Introspection : l'appli relaie le cookie de session budgetlab, on renvoie
  # l'identité + l'habilitation de l'agent pour l'application demandée (?app=).
  namespace :api do
    get 'agents/me', to: 'agents#me'
    # Gestion déléguée des habilitations (écran « Gérer les utilisateurs » des
    # applis) : scopée au périmètre gestionnaire (application + service) de
    # l'appelant ; l'admin budgetlab agit sans filtre de service.
    resources :habilitations, only: %i[index create update destroy]
  end

  get '/mentions-legales', to: 'pages#mentions_legales'
  get '/donnees-personnelles', to: 'pages#donnees_personnelles'
  get '/accessibilite', to: 'pages#accessibilite'
  # routes pages erreurs
  match '/500', via: :all, to: 'errors#error_500'
  match '/404', via: :all, to: 'errors#error_404'
  match '/503', via: :all, to: 'errors#error_503'
end
