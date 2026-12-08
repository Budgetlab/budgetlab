# frozen_string_literal: true

# Référentiels pour les habilitations ProConnect.
# Idempotent : relançable avec `bin/rails db:seed`.

# Services par application (budgetlab n'a pas de service).
services = {
  "anaco"   => ["DCB Economie", "DCB Agriculture"],
  "opera"   => ["DCB Economie", "DCB Agriculture"],
  "repere3" => ["DCB Economie", "DCB Agriculture"]
}
services.each do |application, libelles|
  libelles.each do |libelle|
    Service.find_or_create_by!(application: application, libelle: libelle)
  end
end

# Rôles par application (code technique stable + libellé affiché).
roles = {
  "budgetlab" => { "utilisateur" => "Utilisateur", "administrateur" => "Administrateur" },
  "anaco"     => { "valideur" => "Valideur", "instructeur" => "Instructeur", "lecteur" => "Lecteur" },
  "opera"     => { "valideur" => "Valideur", "instructeur" => "Instructeur", "lecteur" => "Lecteur" },
  "repere3"   => { "valideur" => "Valideur", "instructeur" => "Instructeur", "lecteur" => "Lecteur" }
}
roles.each do |application, definitions|
  definitions.each do |code, libelle|
    Role.find_or_create_by!(application: application, code: code) { |r| r.libelle = libelle }
  end
end

puts "Seeds OK : #{Service.count} services, #{Role.count} rôles."
