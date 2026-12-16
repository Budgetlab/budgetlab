# Principes de développement — BudgetLab

> But : cadrer les développements futurs pour garder une base cohérente,
> accessible et maintenable. En cas de doute, **suivre l'existant** et préférer
> les outils natifs de la stack plutôt qu'une solution maison.

## Stack

- **Ruby 4.0.10**, **Rails ~> 8.1**, **PostgreSQL** (gem `pg`).
- **DSFR** (Système de Design de l'État) pour toute l'interface.
- **Hotwire** : `turbo-rails` + `stimulus-rails`.
- **JavaScript via `importmap-rails`** (pas de bundler Node type webpack/esbuild).
- **SCSS** via `sassc-rails`.
- **ActiveAdmin** pour le back-office (`/admin`).
- **ProConnect** (OmniAuth OIDC) pour l'authentification — cf.
  [integration-proconnect.md](integration-proconnect.md).
- **dotenv-rails** pour la configuration.

## 1. JavaScript : Stimulus uniquement, jamais de JS en dur

**Règle clé du projet.** Tout comportement JavaScript passe par un **contrôleur
Stimulus**. Interdits :

- `<script>` ou `javascript_tag` dans les vues ;
- gestionnaires d'événements en ligne (`onclick=""`, `onchange=""`…) ;
- manipulation du DOM à la main hors Stimulus.

Faire :

- un contrôleur dans `app/javascript/controllers/<nom>_controller.js`, branché via
  `data-controller`, `data-action`, `data-*-target` dans l'ERB ;
- réutiliser les contrôleurs existants quand c'est possible :
  [`auto_submit_controller.js`](../app/javascript/controllers/auto_submit_controller.js)
  (auto-soumission de filtres, tags cliquables),
  [`confirm_controller.js`](../app/javascript/controllers/confirm_controller.js)
  (confirmation d'action destructive),
  [`dependent_select_controller.js`](../app/javascript/controllers/dependent_select_controller.js),
  [`tab_anchor_controller.js`](../app/javascript/controllers/tab_anchor_controller.js).

Les dépendances JS se déclarent dans `config/importmap.rb` (pas de `npm install`
pour le code applicatif). Les contrôleurs sont chargés automatiquement.

## 2. Interface : DSFR d'abord

- Utiliser les **composants et classes `fr-*`** du DSFR (boutons, cartes,
  modales, tableaux, `fr-search-bar`, `fr-select`, tags…) plutôt que du balisage
  ou du CSS maison.
- Respecter l'**accessibilité** DSFR (attributs `aria-*`, libellés, `alt`).
- CSS projet en SCSS, en complément du DSFR — pas de styles en ligne.

## 3. Turbo Frames : interactions partielles

- Les écrans partiels (ajout/édition dans une modale, onglets, listes filtrées)
  passent par des **Turbo Frames** (`turbo_frame_tag`), pas par du JS maison.
- **Modale partagée** : un seul `<dialog id="admin-modal" class="fr-modal">` +
  `turbo_frame_tag :modal` ; les formulaires d'ajout/édition rendent dans ce
  frame. Garder cet `id` **unique** (des `id` dupliqués cassent la navigation
  Turbo).
- Un lien à l'intérieur d'un frame navigue **dans le frame** ; pour sortir en
  pleine page, `data: { turbo_frame: "_top" }` (évite les « Content missing »).

## 4. Vues & formulaires : helpers Rails

- Toujours les **helpers de formulaire Rails** (`form_with`, `f.email_field`,
  `f.text_field`, `f.select`, `check_box_tag`…), jamais de `<input>` HTML brut.
- Le projet **n'utilise pas simple_form** : `f.input` n'existe pas ici.
- ERB + classes DSFR ; pas de logique métier dans les vues (la préparer dans le
  contrôleur ou le modèle).

## 5. Modèles & données

- **Référentiels contrôlés** plutôt que texte libre : les valeurs cadrées
  (applications, rôles, services) vivent dans des tables/constantes
  (`ApplicationRecord::APPLICATIONS`, `roles`, `services`), pas en chaîne libre.
- Mettre la logique de requête dans des **scopes** et les invariants dans des
  **validations** ; normaliser les entrées sensibles (`normalizes` sur l'email).
- Poser les **index uniques** qui portent une règle métier (ex. une habilitation
  par agent et par application).
- Pour qu'un modèle soit filtrable dans ActiveAdmin, déclarer
  `ransackable_attributes` / `ransackable_associations` (liste explicite).

## 6. Contrôleurs & autorisation

- Protéger les accès par **`before_action`** (`require_login`, `require_admin`)
  et raisonner sur **`current_agent`** (cf. `ApplicationController`).
- L'autorisation est **centralisée** (périmètre application + service pour les
  gestionnaires, accès global pour l'admin) — ne pas la réimplémenter dans les
  vues.
- API interne sous `namespace :api` : contrôleurs légers héritant d'un
  `Api::BaseController` commun (auth, périmètre) — cf.
  [integration-proconnect.md](integration-proconnect.md).

## 7. Authentification (ProConnect)

- Identité pivotée sur **`proconnect_sub`** (jamais l'email comme clé, jamais les
  initiales).
- **Aucune création d'agent à la volée** à la connexion : seul un agent déjà
  présent et non désactivé peut se connecter.
- Détails complets (flux OIDC, relais de cookie, introspection, logout) :
  [integration-proconnect.md](integration-proconnect.md).

## 8. Configuration & secrets

- **`.env`** est **versionné** (valeurs non sensibles / documentation) ;
  **`.env.local`** est **gitignoré** et ne doit **jamais** être committé
  (secrets, données personnelles).
- Documenter toute nouvelle variable dans **`.env.sample.erb`** (placeholder).
- Secrets applicatifs via `credentials.yml.enc` ou l'environnement (ex. Secret
  Manager en prod) — jamais en clair dans le dépôt.

## 9. Tests

- **Minitest** (`test/`). Couvrir la logique sensible (autorisation, statuts
  d'API, règles métier) par des tests de **contrôleur / modèle**.
- Lancer : `bin/rails test` (ou un fichier ciblé). Un développement n'est
  « terminé » qu'avec sa suite verte.

## 10. Style de code & Git

- `# frozen_string_literal: true` en tête des fichiers Ruby ; commentaires en
  **français**, concis et utiles.
- Suivre le style de l'existant ; messages de commit clairs, en français.
- Ne pas committer le bruit : `.env.local`, `**/.DS_Store`, artefacts d'IDE non
  pertinents.

## À faire / à éviter — mémo

| Faire | Éviter |
| --- | --- |
| Contrôleur Stimulus pour tout JS | `<script>`, `onclick=""`, JS en dur |
| Classes/composants DSFR `fr-*` | CSS/HTML maison, styles en ligne |
| Turbo Frames + modale partagée `admin-modal` | `id` dupliqués, JS de modale maison |
| Helpers Rails (`f.email_field`…) | `<input>` HTML brut, `f.input` (simple_form) |
| Référentiels contrôlés + scopes + index | texte libre, logique dans les vues |
| `.env.local` gitignoré pour les secrets | committer un secret / `.DS_Store` |
