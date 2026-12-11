require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Budgetlab
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    # `omniauth` est chargé explicitement par config/initializers/omniauth.rb
    # (classe OmniAuth::..., acronyme non géré par l'autoloader), on l'exclut.
    config.autoload_lib(ignore: %w[assets tasks omniauth])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Localisation française (messages de validation, dates, etc.).
    # Les traductions génériques sont fournies par la gem rails-i18n ;
    # les noms de modèles/attributs sont dans config/locales/fr.yml.
    config.i18n.default_locale = :fr
    config.i18n.available_locales = %i[fr en]
  end
end
