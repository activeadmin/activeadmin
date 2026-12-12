import Rails from '@rails/ujs';

const setPerPage = function(event) {
  const params = new URLSearchParams(window.location.search)
  params.set("per_page", this.value)
  // The current page may not exist with the new page size, so start over at the first one.
  params.delete("page")
  window.location.search = params
}

Rails.delegate(document, ".pagination-per-page", "change", setPerPage)
