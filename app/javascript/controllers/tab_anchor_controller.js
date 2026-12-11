import { Controller } from "@hotwired/stimulus"

// Rouvre l'onglet correspondant à l'ancre de l'URL (#tab-...-panel) après un redirect.
// À placer sur le conteneur .fr-tabs : data-controller="tab-anchor"
export default class extends Controller {
  connect() {
    const hash = window.location.hash
    if (!hash) return

    let panel
    try {
      panel = this.element.querySelector(hash)
    } catch {
      return // ancre non valide comme sélecteur CSS
    }
    if (!panel || !panel.classList.contains("fr-tabs__panel")) return

    const button = document.getElementById(panel.getAttribute("aria-labelledby"))
    if (!button) return

    // DSFR enrichit les onglets de façon asynchrone : on attend un tick avant de cliquer.
    setTimeout(() => button.click(), 300)
  }
}
