import { Controller } from "@hotwired/stimulus"

// Demande une confirmation avant l'envoi du formulaire (ex. suppression, retrait d'accès).
//
//   <form data-controller="confirm"
//         data-confirm-message-value="Supprimer ?"
//         data-action="submit->confirm#check">
//
export default class extends Controller {
  static values = { message: String }

  check(event) {
    if (!window.confirm(this.messageValue)) event.preventDefault()
  }
}
