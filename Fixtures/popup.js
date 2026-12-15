"use strict";

(function () {
  const markerKey = "workflows-browser.fixture.v1.marker";
  const source = new URLSearchParams(location.search).get("source");
  const labels = {
    "target-blank": "Enlace con target=_blank",
    "window-open": "Solicitud window.open",
    "linked-popup": "Ventana vinculada con opener",
    "same-tab": "Navegación en la misma pestaña"
  };
  document.getElementById("current-origin").textContent = location.origin;
  document.getElementById("source").textContent = labels[source] || "Apertura directa";
  document.getElementById("opener-state").textContent = window.opener === null ? "Sin vínculo con la ventana de origen" : "Con vínculo a la ventana de origen";
  document.getElementById("close-popup").addEventListener("click", function () {
    window.close();
  });

  function showMarker() {
    try {
      document.getElementById("stored-marker").textContent = localStorage.getItem(markerKey) || "sin marca";
      document.getElementById("storage-status").textContent = "Se leyó únicamente la marca ficticia del fixture.";
    } catch (_) {
      document.getElementById("storage-status").textContent = "Almacenamiento no disponible; esta comprobación no es concluyente.";
    }
  }

  showMarker();
  window.addEventListener("storage", function (event) {
    if (event.key === markerKey) { showMarker(); }
  });
}());
