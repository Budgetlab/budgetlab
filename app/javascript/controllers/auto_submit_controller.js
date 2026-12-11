import { Controller } from "@hotwired/stimulus"

// Soumet automatiquement le formulaire de filtres (dans un turbo_frame).
// - selects : submit immédiat (change->auto-submit#submit)
// - champ de recherche : submit débouncé (input->auto-submit#debounce)
// - tags « Habilité sur » : bascule la case cachée associée puis submit (auto-submit#toggleApp)
//   (le visuel pressé du fr-tag est géré par DSFR via aria-pressed)
// - bouton Réinitialiser : reset, resync des tags, puis submit (auto-submit#reset)
export default class extends Controller {
  static values = { delay: { type: Number, default: 300 } }

  submit() {
    this.element.requestSubmit()
  }

  debounce() {
    clearTimeout(this.timeout)
    this.timeout = setTimeout(() => this.element.requestSubmit(), this.delayValue)
  }

  toggleApp(event) {
    const input = document.getElementById(event.currentTarget.getAttribute("aria-controls"))
    if (input) input.checked = !input.checked
    this.element.requestSubmit()
  }

  reset(event) {
    event.preventDefault()
    this.element.reset()
    // Resynchronise l'état pressé des tags avec leur case cachée.
    this.element.querySelectorAll("button.fr-tag[aria-pressed]").forEach((btn) => {
      const input = document.getElementById(btn.getAttribute("aria-controls"))
      if (input) btn.setAttribute("aria-pressed", String(input.checked))
    })
    this.element.requestSubmit()
  }

  disconnect() {
    clearTimeout(this.timeout)
  }
}
