import { Controller } from "@hotwired/stimulus"

// Affiche les champs service / rôle / gestionnaire dépendants de l'application choisie.
//
//   <form data-controller="dependent-select"
//         data-dependent-select-services-value='{"opera":[{"id":1,"libelle":"…"}]}'
//         data-dependent-select-roles-value='{"opera":[{"id":2,"libelle":"…"}]}'>
//     <select data-dependent-select-target="app" data-action="change->dependent-select#update">
//     <div data-dependent-select-target="dependent" hidden>
//       <div data-dependent-select-target="serviceGroup">
//         <select data-dependent-select-target="service">
//       <select data-dependent-select-target="role">
//
export default class extends Controller {
  static targets = ["app", "dependent", "serviceGroup", "service", "role"]
  static values = { services: Object, roles: Object }

  update() {
    const app = this.appTarget.value
    if (!app) {
      this.dependentTarget.hidden = true
      return
    }
    this.dependentTarget.hidden = false

    const services = this.servicesValue[app] || []
    this.#fill(this.serviceTarget, services, true)
    // si app n'a pas de service : on masque le groupe quand la liste est vide.
    if (this.hasServiceGroupTarget) this.serviceGroupTarget.hidden = services.length === 0

    this.#fill(this.roleTarget, this.rolesValue[app] || [], false)
  }

  #fill(select, items, includeBlank) {
    select.innerHTML = ""
    if (includeBlank) select.add(new Option("—", ""))
    items.forEach((item) => select.add(new Option(item.libelle, item.id)))
  }
}
