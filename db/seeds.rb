# frozen_string_literal: true

# Référentiels pour les habilitations ProConnect.
# Idempotent : relançable avec `bin/rails db:seed`.

# Services par application (budgetlab n'a pas de service).
services = {
  "anaco"   => ["DCB Economie", "Direction du budget"],
  "opera"   => ["DCB Economie", "Direction du budget"],
  "repere3" => ["DCB Economie", "Direction du budget"]
}
services.each do |application, libelles|
  libelles.each do |libelle|
    Service.find_or_create_by!(application: application, libelle: libelle)
  end
end

# Rôles par application (code technique stable + libellé affiché).
roles = {
  "budgetlab" => { "administrateur" => "Administrateur" },
  "anaco"     => { "administrateur" => "Administrateur", "valideur" => "Valideur", "instructeur" => "Instructeur", "lecteur" => "Lecteur" },
  "opera"     => { "administrateur" => "Administrateur", "lecteur" => "Lecteur" },
  "repere3"   => { "administrateur" => "Administrateur", "lecteur" => "Lecteur" }
}
roles.each do |application, definitions|
  definitions.each do |code, libelle|
    Role.find_or_create_by!(application: application, code: code) { |r| r.libelle = libelle }
  end
end

# Amorçage du premier administrateur : la connexion ne crée plus d'agent, il faut
# donc semer au moins un admin. Définir BOOTSTRAP_ADMIN_EMAIL puis `bin/rails db:seed`.
# Idempotent : l'agent et son habilitation ne sont créés que s'ils n'existent pas.
bootstrap_email = ENV["BOOTSTRAP_ADMIN_EMAIL"].to_s.strip.downcase.presence
if bootstrap_email
  admin_role = Role.find_by!(application: "budgetlab", code: "administrateur")
  admin = Agent.find_or_create_by!(email: bootstrap_email) { |a| a.status = "active" }
  admin.habilitations.find_or_create_by!(application: "budgetlab", role: admin_role) do |h|
    h.gestionnaire = true
    h.active = true
  end
  puts "Admin amorcé : #{admin.email}"
else
  puts "BOOTSTRAP_ADMIN_EMAIL non défini : aucun admin amorcé."
end

puts "Seeds OK : #{Service.count} services, #{Role.count} rôles, #{Agent.count} agents."
