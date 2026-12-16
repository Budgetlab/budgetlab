# ProConnect — Intégration SSO budgetlab (hub) + anaco / opera / repere3

> Document d'architecture. BudgetLab est le **hub** : il s'authentifie une fois
> via ProConnect ; anaco, opera et repere3 **relaient le cookie de session
> budgetlab** à l'introspection pour vérifier les habilitations (aucun secret
> partagé).
>
> Schémas (architecture, séquence) et maquettes : dans le Claude Doc source
> <https://claude.ai/artifact/PpBvX7Zm1zNkrfN3YP4GtJ>.

## Vue d'ensemble

budgetlab s'authentifie une fois via ProConnect ; anaco, opera et repere3
relaient le cookie de session budgetlab à l'introspection pour vérifier les
habilitations — sans partager de `secret_key_base`.

## Prérequis & environnements ProConnect

ProConnect **authentifie** l'agent et renvoie des *claims* ; vos applications
gèrent les **habilitations**. Le claim pivot est `sub` (stable, unique, propre à
votre FS) : toute la réconciliation se fait dessus, jamais sur l'email (qui peut
changer) ni l'`uid` (unique seulement au sein d'un fournisseur d'identité).

| Environnement | Domaine (Internet) | Base des URL |
| --- | --- | --- |
| Intégration (test) | `fca.integ01.dev-agentconnect.fr` | `https://fca.integ01.dev-agentconnect.fr/api/v2/` |
| Production | `auth.agentconnect.gouv.fr` | `https://auth.agentconnect.gouv.fr/api/v2/` |

- **Discovery** : `…/api/v2/.well-known/openid-configuration` → récupérer
  dynamiquement `authorization_endpoint`, `token_endpoint`, `userinfo_endpoint`,
  `end_session_endpoint`, `jwks_uri`.
- **Scopes à demander** : `openid given_name usual_name email siret uid idp_id
  organization_label` (accessibles par défaut depuis août 2024).
- **Durées** : code d'autorisation 60 s · `access_token` 1 h · session
  ProConnect 12 h.

[Domaines ProConnect](https://partenaires.proconnect.gouv.fr/docs/ressources/valeur_ac_domain)
· [Scopes & claims](https://partenaires.proconnect.gouv.fr/docs/fournisseur-service/scope-claims)

## Étape A — Côté ProConnect / DataPass

À réaliser de votre côté ; les clés de test s'obtiennent immédiatement.

1. **Clés de test** : créer une application OIDC sur le portail
   [partenaires.proconnect.gouv.fr/apps](https://partenaires.proconnect.gouv.fr/docs/fournisseur-service)
   → `client_id` + `client_secret` d'intégration immédiats.
2. **DataPass** (contractualisation DINUM) :
   [datapass.api.gouv.fr/agent-connect-fs](https://partenaires.proconnect.gouv.fr/docs/fournisseur-service/datapass-fs).
   Acteurs requis : responsable de traitement (de l'organisme demandeur), DPO,
   responsable technique (fournit un **mobile** qui reçoit un code), RSSI.
   Validation ~5 jours ouvrés.
3. **Production** : formulaire
   `demarches-simplifiees.fr/commencer/demande-creation-fs-fca` → `client_id` /
   `client_secret` de prod ~5 jours ouvrés.
4. **URLs à déclarer** (celles de **budgetlab uniquement** ; correspondance
   exacte, sensible au `/` final) :
   - `redirect_uri` : `https://budgetlab.finances.gouv.fr/auth/proconnect/callback`
   - `post_logout_redirect_uri` : `https://budgetlab.finances.gouv.fr/auth/proconnect/logout/callback`

**Pourquoi `/auth/proconnect/callback` et non la racine `/` ?** Le callback est
un endpoint technique, sensible et éphémère ; la racine est une page publique et
cachée. Les séparer évite plusieurs problèmes :

- **Fuite des paramètres** : le `code` et le `state` arrivent en query string.
  Sur un callback dédié on les traite puis on **redirige aussitôt** (sans les
  paramètres) ; sur la root ils resteraient dans l'URL, l'historique et l'en-tête
  `Referer` — fuite possible, et le `code` est rejouable pendant 60 s.
- **Responsabilité unique** : le callback vérifie `state`, échange le `code`,
  valide l'`id_token`. Pas de logique « retour OIDC ou visite normale ? » sur la
  page d'accueil.
- **Cache / CDN** : la root est souvent mise en cache (load balancer, CDN) ; un
  endpoint d'auth ne doit jamais l'être.
- **Correspondance stricte** : une URL figée est sans ambiguïté (slash final
  compris), contrairement à `/` qui reçoit toutes sortes de paramètres.
- **Conventions** : les gems OIDC attendent `/auth/:provider/callback`, et chaque
  futur fournisseur d'identité a son propre chemin.

Même logique pour la `post_logout_redirect_uri`.

## Étape B1 — budgetlab : le flux OIDC

budgetlab est le **seul** fournisseur de service : un seul client, une seule
`redirect_uri`. Flux *Authorization Code* :

1. L'agent clique « S'identifier avec ProConnect ».
2. budgetlab génère `state` (≥ 32 car.) et `nonce` (≥ 32 car.), les stocke en
   session, et redirige vers `/api/v2/authorize` (`response_type=code`,
   `client_id`, `redirect_uri`, `scope`, `state`, `nonce`). ⚠️ tout paramètre non
   prévu → erreur `Y000400`.
3. Retour sur le callback avec `code` + `state` → **vérifier le `state`** (le
   `code` expire en 60 s).
4. `POST /api/v2/token` (`client_id` + `client_secret` dans le corps,
   `grant_type=authorization_code`) → `id_token` + `access_token`.
5. **Vérifier l'`id_token`** : signature via `jwks_uri` (algorithme déclaré, ex.
   RS256) **et** le `nonce`.
6. `GET /api/v2/userinfo` (`Authorization: Bearer <access_token>`) → claims
   `sub`, `email`, `given_name`, `usual_name`, `siret`, `uid`, `idp_id`,
   `organization_label`.
7. **Réconcilier sur `sub`** : mettre à jour l'agent (jamais de création à la
   volée — cf. Étape B2), puis ouvrir la session partagée.

**Implémentation** : gem `omniauth_openid_connect` (configurée sur le *discovery*
ProConnect) + `omniauth-rails_csrf_protection`, ou client OIDC maison bien cadré
(ProConnect est strict sur les paramètres).

> **État actuel du code** : `Agent.find_and_update_from_omniauth` rapproche par
> `proconnect_sub` puis `email`, **ne crée jamais** d'agent, et **refuse** un
> agent absent ou `disabled` (→ RP-logout + message). La déconnexion volontaire
> et le refus passent par `session/end` ProConnect (cf. Déconnexion globale).

[Implémentation technique](https://partenaires.proconnect.gouv.fr/docs/fournisseur-service/implementation_technique)

## Flux détaillé (séquence)

Les étapes 1 à 10 réalisent le login via budgetlab ; 11 à 14, l'accès à une
application avec vérification des habilitations par introspection. *(Diagramme de
séquence dans le Claude Doc source.)*

## Étape B2 — budgetlab : tables

Source de vérité de l'identité et des droits, dans la base de budgetlab.

**`agents`** — identité, clé = `sub` :

| Colonne | Type | Notes |
| --- | --- | --- |
| `id` | bigint | PK |
| `proconnect_sub` | string | **nullable**, rempli au 1er login ; unique si présent |
| `email` | string | **unique** — clé de rapprochement avant le 1er login |
| `status` | string | `pending` (créé, jamais connecté) / `active` / `disabled` |
| `given_name` | string | saisi à l'invitation, écrasé par les claims au login |
| `usual_name` | string | idem |
| `organization_label` | string | |
| `last_sign_in_at` | datetime | |
| `created_at` / `updated_at` | datetime | |

**`habilitations`** — qui a droit à quelle appli :

| Colonne | Type | Notes |
| --- | --- | --- |
| `id` | bigint | PK |
| `agent_id` | bigint | FK → `agents` |
| `application` | string | `anaco` / `opera` / `repere3` / `budgetlab` |
| `service_id` | bigint | FK → `services` (référentiel contrôlé) |
| `role_id` | bigint | FK → `roles` (le rôle doit appartenir à la même application) |
| `gestionnaire` | boolean | peut gérer les habilitations de **ce service** (défaut `false`) |
| `granted_by_agent_id` | bigint | qui a attribué (audit, nullable) |
| `active` | boolean | défaut `true` |
| `created_at` / `updated_at` | datetime | |

→ index **unique** sur `(agent_id, application)` : **au plus une habilitation par
agent et par application** (donc un seul service par agent dans une appli donnée).
Alimentation initiale à la main, back-office ensuite.

Les applis `anaco` / `opera` / `repere3` **n'ont aucune table d'auth à créer**
pour l'identité (elles passent par l'introspection). ANACO réutilise toutefois sa
table `User` existante comme *compte de service* (cf. section ANACO).

## Rôles par application & administration déléguée

Trois briques : des **rôles** par application, un **périmètre de service** (ex.
`DCB Economie`) qui cloisonne qui voit et gère qui, et une **gestion déléguée**
(un agent `gestionnaire` gère les agents de son service). On évite une table
`invitations` grâce à un statut `pending` sur `agents`.

**1. Le rôle est porté par `habilitations`** (`application` + `role`). On
distingue le **rôle métier** (`valideur`, `instructeur`…) de la **capacité de
gestion** : la colonne `gestionnaire` dit qui peut ajouter/modifier les
habilitations de son application. Ex. : `user1` → `application=anaco`,
`role=valideur`, `gestionnaire=true`.

**2. Rôles disponibles par appli** — table `roles` :

| Colonne | Type | Notes |
| --- | --- | --- |
| `id` | bigint | PK |
| `application` | string | `anaco` / `opera` / `repere3` / `budgetlab` |
| `code` | string | `valideur`, `instructeur`, `lecteur`… · budgetlab : `utilisateur`, `administrateur` |
| `libelle` | string | libellé affiché |

→ index unique `(application, code)`.

**2 bis. Référentiel des services** — table `services` (liste contrôlée) :

| Colonne | Type | Notes |
| --- | --- | --- |
| `id` | bigint | PK |
| `application` | string | `anaco` / `opera` / `repere3` |
| `libelle` | string | DCB Economie (affiché à l'écran) |

→ index unique `(application, libelle)`. Un service est **rattaché à une
application** (« DCB Economie » sur anaco et sur opera = deux lignes distinctes).
`habilitations.service_id` pointe ici ; renommer un libellé se répercute partout
car les habilitations pointent sur l'`id` (**pas de colonne `code`**).

**3. Agent jamais connecté** — un simple statut `pending` sur `agents` (pas de
table `invitations`). L'agent est inséré avec `status = pending` + son **email**
(le `proconnect_sub` est encore inconnu). Au **premier login**, budgetlab
**rapproche par email normalisé** (minuscules), remplit le `sub` et passe à
`active`. Si l'agent existe déjà (par `sub` ou `email`), **pas de doublon** — on
ajoute seulement l'habilitation.

**4. Règles d'autorisation (côté budgetlab)**

- Un gestionnaire n'agit **que sur son périmètre** : même `application` **et**
  même `service` que son habilitation `gestionnaire=true`.
- Le `role` attribué doit exister dans `roles` pour cette application.
- Un agent a **au plus une habilitation par application** ; sinon création
  refusée avec message clair.
- Par défaut, seul le super-admin nomme les gestionnaires (évite l'escalade) ; le
  **premier gestionnaire de chaque service** est amorcé par un super-admin.
- Toute modification est tracée (`granted_by_agent_id`).
- **Afficher / Retirer** : la liste ne montre que `active = true`. « Retirer »
  passe `active = false` (réversible, trace conservée).
- **Statut vs accès** : `agents.status` dit si la personne s'est déjà connectée ;
  `habilitations.active` dit si elle a cet accès maintenant.

**5. Où se passe la gestion** — l'écran « Gérer les utilisateurs » vit **dans
chaque appli**, mais les données restent dans budgetlab. L'appli appelle des
endpoints d'écriture de budgetlab, scopés par la session :

- `GET /api/habilitations?app=anaco` — liste **limitée au service** de l'appelant
- `POST /api/habilitations` — ajouter un agent (email, role, gestionnaire)
- `PATCH /api/habilitations/:id` — changer le rôle (dans son service)
- `DELETE /api/habilitations/:id` — retirer l'accès (dans son service)

Chaque endpoint vérifie que l'appelant est `gestionnaire=true` sur
l'**application ET le service** visés ; sinon `403`. L'**administrateur
budgetlab** agit sans filtre de service.

Précisions d'implémentation :

- `POST` : crée l'agent en `pending` s'il est inconnu (rapproché plus tard par
  email au 1er login) ; **refus `409`** si l'agent a déjà une habilitation sur
  cette application. Le service est **imposé** à celui du gestionnaire (l'admin
  peut le choisir). Poser `gestionnaire=true` est **réservé à l'admin**.
- `DELETE` = retrait **réversible** (`active = false`), trace conservée ; un
  gestionnaire ne peut pas retirer **sa propre** habilitation.
- Réponses : `200/201`, `204` (retrait), `400` (`app`), `401`, `403`, `409`
  (doublon), `422` (données invalides).

> **Implémenté** : `app/controllers/api/habilitations_controller.rb` (+
> `base_controller.rb`), routes `resources :habilitations` sous `namespace :api`,
> couvert par `test/controllers/api/habilitations_controller_test.rb`.

**6. Administrateur budgetlab (super-admin)** — habilitation sur `budgetlab` avec
le rôle `administrateur`, traité comme un accès global **sans filtre de service**
: voit/gère toutes les habilitations, parcourt l'annuaire des agents, désigne les
gestionnaires, désactive un compte (`agents.status`).

Maquettes des écrans : <https://claude.ai/artifact/Mty8dKRLGhREHNZRtiv9av>.

## Étape B3 — budgetlab : endpoint d'introspection

Pour que chaque appli connaisse les droits **frais** de l'agent, budgetlab expose
un endpoint interne :

`GET /api/agents/me?app=<application>` — authentifié par le **cookie de session
budgetlab**. Comme les applis partagent le host, le navigateur envoie ce cookie au
satellite, qui le **relaie** à cet endpoint (serveur-à-serveur, sans CORS) ;
budgetlab le déchiffre (il en a la clé), résout l'agent via sa session
(`session[:agent_id]`, exposé par `current_agent`) et renvoie son identité + son
habilitation pour l'application demandée. Aucun `secret_key_base` partagé n'est
requis.

Réponses : `200` (connecté et habilité), `400` (`app` manquant/inconnu), `401`
(pas de session), `403` (agent désactivé ou sans habilitation active sur
l'application). En-tête `Cache-Control: no-store`.

```json
{
  "sub": "a1b2c3…",
  "email": "agent@finances.gouv.fr",
  "display_name": "Alexandra Leschi",
  "organization_label": "Ministère des Finances",
  "application": "anaco",
  "role": "instructeur",
  "role_libelle": "Instructeur",
  "service": "DCB Economie",
  "gestionnaire": false
}
```

- Un appel = **une** application (`?app=anaco`), en paramètre explicite.
- Chaque appli appelle l'endpoint à la première requête d'une session, puis **met
  en cache** quelques minutes (ex. 5 min).
- Avantage : révocation quasi-immédiate, **aucune base ni Redis partagés** entre
  les Cloud Run.

> **Implémenté** : `app/controllers/api/agents_controller.rb` (route
> `GET /api/agents/me`), couvert par
> `test/controllers/api/agents_controller_test.rb`.

> **Pas de versioning (`/api/v1/`) ?** Non, et c'est volontaire : les seuls
> consommateurs sont nos 4 applis, même équipe, déployées ensemble sur le même
> domaine. Un changement de contrat se coordonne d'un coup — il n'y a pas de
> client externe ou non maîtrisé à protéger d'une rupture. Le versioning se
> justifie quand on doit faire évoluer un contrat pour des clients qu'on ne peut
> pas mettre à jour en même temps ; ici on l'ajoutera **le jour où** ce besoin
> apparaît. On garde donc `/api/agents/me` et `/api/habilitations`, non versionnés.

## Étape C — anaco / opera / repere3

Ces applis **ne font pas d'OIDC** et **ne déchiffrent pas** le cookie budgetlab :
elles le **relaient** à l'introspection et appliquent les droits renvoyés.

1. `before_action` global : cookie `_budgetlab_session` **absent** → rediriger
   vers budgetlab pour déclencher le login, en gardant la destination :
   `https://budgetlab.finances.gouv.fr/auth/proconnect?return_to=/anaco/…`.
2. Cookie **présent** et session locale encore fraîche → laisser passer sans
   rappeler budgetlab.
3. Sinon, **relayer le cookie** à l'introspection (`GET /api/agents/me?app=anaco`)
   → ouvrir/rafraîchir la session locale.
4. **Habilité** (`200`) → accès. **Non habilité** (`403`) → page « Vous n'avez pas
   accès à cette application ». **Pas connecté** (`401`) → login budgetlab.

Chaque appli garde donc un rôle minimal : relais + contrôle d'accès + session
locale. Aucune nouvelle table d'authentification.

## ANACO — intégration détaillée

Spécificités d'ANACO qui s'ajoutent au cadre ci-dessus (identité centrale +
session partagée + introspection).

### Reprise : le `User` ANACO devient un « compte de service »

Aujourd'hui ANACO n'a **aucune identité individuelle** : sa table `User` est de
fait un **compte de service** (ex. un `User` « DCB Economie » derrière lequel se
connectent une dizaine d'agents).

- **On conserve le `User` ANACO tel quel, comme périmètre de service** : toute la
  logique d'accès et les données existantes qui pointent vers ce `User`
  continuent de fonctionner → *« faire comme avant »* sans réécriture.
- **On ajoute par-dessus la personne** (l'agent de la session partagée), qui sert
  à : la page profil, l'attribution instructeur/valideur, l'autorisation des
  actions.
- **Lien agent → bon `User`** : via le **service** renvoyé par l'introspection
  (`applications.anaco.service`). L'agent « DCB Economie » est rattaché au `User`
  « DCB Economie ». Mapping sur le libellé (ou l'id du service), **sans** ajouter
  de colonne `code` (cf. choix du référentiel `services`).

### Les deux couches de session + règle de sécurité

- **L'identité budgetlab** (obtenue par relais du cookie à l'introspection) = la
  **vraie** authentification : le `sub` + le rôle/service.
- **`current_user` Devise** = l'ancien `User` « compte de service »,
  `sign_in`-é **par programme, sans mot de passe**, une fois l'agent résolu.

> **Règle à ne jamais enfreindre : le `current_user` Devise ne donne JAMAIS accès
> à lui seul.** L'accès est toujours conditionné à la présence du cookie budgetlab
> et à une introspection valide.

Le `before_action` d'anaco combine les trois : présence du cookie (déconnexion
globale instantanée), session locale fraîche (évite de rappeler budgetlab),
sinon relais à l'introspection puis session locale.

```ruby
# ANACO — application_controller
BUDGETLAB_COOKIE = "_budgetlab_session"
before_action :ensure_anaco_session

def ensure_anaco_session
  # 1) Le cookie budgetlab a-t-il disparu ? (logout global, test de présence, gratuit)
  if request.cookies[BUDGETLAB_COOKIE].blank?
    reset_session; sign_out(current_user) if user_signed_in?
    return redirect_to(budgetlab_login_url(return_to: request.fullpath), allow_other_host: true)
  end

  # 2) Session locale encore fraîche → on ne rappelle pas budgetlab
  return if session[:sub].present? && session[:checked_at].to_i > 5.minutes.ago.to_i

  # 3) Sinon, relayer le cookie budgetlab à l'introspection
  resp = Faraday.get("#{BUDGETLAB}/api/agents/me?app=anaco") do |req|
    req.headers["Cookie"] = "#{BUDGETLAB_COOKIE}=#{request.cookies[BUDGETLAB_COOKIE]}"
  end

  case resp.status
  when 200
    data = JSON.parse(resp.body)
    session[:sub]        = data["sub"]
    session[:checked_at] = Time.now.to_i
    sign_in(User.find_by!(service_libelle: data["service"]))  # compte de service, sans mot de passe
  when 403 then render "errors/forbidden", status: :forbidden
  else          reset_session; redirect_to budgetlab_login_url(return_to: request.fullpath), allow_other_host: true
  end
end
```

Désactiver le « se souvenir de moi » Devise pour ces comptes : sinon un cookie
pourrait reconnecter quelqu'un **sans** session budgetlab valide.

### Page profil ANACO (`/anaco/profil`)

L'identité vient de la session partagée + de l'introspection (pas un modèle
ActiveRecord local). Un petit objet lecture seule suffit.

```erb
<!-- ANACO — profil/show.html.erb -->
<h1>Mon profil</h1>
<ul>
  <li><strong>Nom :</strong> <%= current_agent.display_name %></li>
  <li><strong>Organisation :</strong> <%= current_agent.organisation %></li>
  <li><strong>Rôle ANACO :</strong> <%= current_agent.role_libelle %></li>
  <li><strong>Service :</strong> <%= current_agent.service %></li>
</ul>
```

### Actes & Avis : instructeur / valideur, autorisation par rôle

Sur `Acte` (et `Avis` si même cycle), colonnes **nullables** :

- `instructeur_sub` + `instructeur_nom` : **référence stable + nom figé** posés à
  la création depuis l'agent connecté. La référence suit l'agent ; le nom figé
  garde l'historique lisible même si l'agent est renommé/retiré.
- `valideur_sub` + `valide_le` (+ un état de validation).
- Les anciennes **initiales** restent dans leur colonne d'origine (**pas de
  backfill** : on ne peut pas attribuer de façon fiable une initiale à un individu
  derrière l'ancien compte partagé).

**Autorisation par rôle** (piloté par le `role` de l'habilitation ANACO) :

| Rôle | Créer un acte | Valider un acte | Lire |
| --- | :---: | :---: | :---: |
| instructeur | ✅ | ❌ | ✅ |
| valideur | ✅ | ✅ | ✅ |
| lecteur | ❌ | ❌ | ✅ |

C'est de l'autorisation (ex. politique Pundit), **pas une table**. Pour une action
sensible (ex. validation), re-vérifier via l'introspection plutôt que se fier au
cache de session.

### Lister les actes d'un agent

```ruby
# ANACO — app/models/acte.rb
scope :instruits_par, ->(sub) { where(instructeur_sub: sub) }
scope :valides_par,   ->(sub) { where(valideur_sub: sub) }
```

```erb
<!-- ANACO — actes/mes_instructions.html.erb -->
<table class="fr-table">
  <thead><tr><th>Acte</th><th>Instructeur</th><th>Statut</th><th>Validé le</th></tr></thead>
  <tbody>
    <% @actes.each do |acte| %>
      <tr>
        <td><%= link_to acte.reference, acte_path(acte) %></td>
        <td><%= acte.instructeur_nom %></td>  <!-- nom figé -->
        <td><%= acte.valide_le? ? "Validé" : "En attente" %></td>
        <td><%= l(acte.valide_le, format: :short) if acte.valide_le %></td>
      </tr>
    <% end %>
  </tbody>
</table>
```

La liste **n'appelle jamais l'introspection** : le `sub` sert au filtre,
`instructeur_nom` à l'affichage.

## Session partagée par relais de cookie (pas de secret partagé)

Les 4 applis sont sur le **même host** (`budgetlab.finances.gouv.fr/anaco/`…). Un
cookie est attaché au **domaine**, pas au chemin : le navigateur envoie donc le
cookie de session budgetlab (`_budgetlab_session`) à **toutes** les requêtes du
domaine, anaco comprise. On s'appuie là-dessus **sans partager de secret** :

- **budgetlab seul détient la clé** (`secret_key_base`) qui chiffre/déchiffre son
  cookie. **Chaque appli garde SON propre `secret_key_base`** et son propre nom de
  cookie (`_anaco_session`…). Pas de secret symétrique commun, donc une appli
  compromise **ne peut pas forger** les sessions des autres.
- **Le satellite relaie, ne déchiffre pas.** anaco reçoit `_budgetlab_session`
  (opaque pour lui) et le **relaie** à l'introspection `GET /api/agents/me?app=…`.
  budgetlab valide *son* cookie et répond l'identité + les droits. anaco ouvre
  ensuite **sa propre session locale**.
- **Déconnexion globale gratuite par présence de cookie.** Au RP-logout,
  budgetlab supprime son cookie → le navigateur ne l'envoie plus. À la requête
  suivante, le satellite constate l'**absence** de `_budgetlab_session` (simple
  test de présence, aucune clé requise) et coupe sa session locale aussitôt.
- **Révocation des droits** : au prochain re-check d'introspection (cache court,
  ex. 5 min) ; immédiate avant une action sensible en forçant le re-check.

### Réglages du cookie budgetlab

`domain: 'budgetlab.finances.gouv.fr'`, `secure: true`, `httponly: true`,
`same_site: :lax`. Contenu de la session : uniquement l'**identité** (`sub`,
email, nom) + `id_token` pour le logout ; les **habilitations** restent hors du
cookie (limite ~4 Ko, fraîcheur) → introspection (B3).

### Configuration Cloud Run

- **Secrets** : `client_id` / `client_secret` ProConnect et le `secret_key_base`
  **propre à chaque service** → **Google Secret Manager** (plus de
  `secret_key_base` commun à injecter).
- **Le satellite doit connaître le nom du cookie budgetlab** (`_budgetlab_session`,
  une constante de config) pour le relayer et tester sa présence.
- **Par environnement** : un jeu de secrets + un `PROCONNECT_DOMAIN` pour
  l'intégration, un autre pour la production.
- **Routage** : rien à changer côté load balancer (il route déjà par chemin).

## Déconnexion globale

Le logout utilise le **RP-initiated logout** ProConnect pour déconnecter les 4
applis d'un coup.

1. budgetlab récupère l'`id_token` en session et redirige vers
   `/api/v2/session/end` avec `id_token_hint`, `state` (≥ 32 car.),
   `post_logout_redirect_uri`.
2. Au retour sur la `post_logout_redirect_uri`, **vérifier le `state`** puis
   **détruire la session partagée** → les 4 applis sont déconnectées. ANACO (et
   les autres) doivent aussi `sign_out` leur `User` Devise quand la session
   partagée disparaît.

> **Nuance — expiration silencieuse** : si la session ProConnect expire (12 h) ou
> que l'agent se déconnecte ailleurs sans repasser par budgetlab, les applis ne
> sont pas notifiées en temps réel. On borne ça par une durée de session courte
> (→ nouveau login) ; le back-channel logout OIDC est une évolution possible si on
> veut l'invalidation immédiate.

Rappels de durées : `code` 60 s · `access_token` 1 h · **session ProConnect 12 h**.

## Checklist de réalisation

**ProConnect / DataPass**

- [ ] Créer l'application de test sur le portail partenaires (clés d'intégration)
- [ ] Déposer le DataPass (responsable de traitement, DPO, responsable technique, RSSI)
- [ ] Déclarer `redirect_uri` et `post_logout_redirect_uri` de budgetlab
- [ ] Demander le passage en production (clés de prod)

**budgetlab (hub)**

- [ ] Ajouter le client OIDC (discovery, scopes, state/nonce, vérif id_token)
- [ ] Créer les tables `agents`, `habilitations`, `roles`, `services`
- [ ] Réconciliation sur `sub` (sans création à la volée)
- [ ] Exposer l'endpoint d'introspection `GET /api/agents/me`
- [ ] Endpoints de gestion `/api/habilitations` (scopés service)
- [ ] Implémenter le logout (`session/end`)
- [ ] Alimenter les habilitations initiales

**anaco / opera / repere3**

- [ ] `before_action` (redirection login si pas de session)
- [ ] Relayer le cookie budgetlab à l'introspection + test de présence (cache court)
- [ ] Page 403 « non habilité »

**ANACO (spécifique)**

- [ ] Rattacher l'agent au `User` (compte de service) via le service de l'habilitation
- [ ] `sign_in` programmatique du `User`, « se souvenir de moi » désactivé
- [ ] Page `/anaco/profil`
- [ ] Colonnes `instructeur_sub`/`instructeur_nom`, `valideur_sub`/`valide_le` sur `Acte` (et `Avis`)
- [ ] Autorisation par rôle (instructeur crée, valideur valide, lecteur lit)

**Cloud Run / domaine**

- [ ] `secret_key_base` **propre à chaque service** (Secret Manager) — pas de partage
- [ ] Régler le cookie budgetlab (domaine, Secure, HttpOnly, SameSite=Lax)
- [ ] Donner à chaque satellite le nom du cookie budgetlab à relayer
- [ ] Jeux de secrets séparés intégration / production

**Mise en production**

- [ ] Recette de bout en bout en intégration
- [ ] Bascule des URLs et secrets en production

## Points de vigilance & évolutions

- **Révocation** : avec l'introspection + cache court, retirer une habilitation
  prend effet en quelques minutes. Pour l'immédiat, réduire ou supprimer le cache.
- **Limite du cookie** : ne mettre que l'identité dans la session (≤ 4 Ko) ; les
  droits restent côté introspection.
- **Un seul service par agent et par appli** (index unique `agent_id,
  application`). Suffisant tant qu'un agent ANACO ne couvre qu'un service ; en
  couvrir plusieurs imposerait de faire évoluer le modèle central.
- **Bascule future** : si le besoin évolue (invalidation instantanée, gros
  volume), passer à un store partagé Redis/Memorystore sans changer le modèle.
- **Décision ouverte** : garder le droit admin comme rôle `administrateur` sur
  `budgetlab`, ou le sortir dans un booléen `super_admin` sur `agents`.
