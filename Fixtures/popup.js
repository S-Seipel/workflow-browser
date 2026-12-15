"use strict";

(function () {
  const markerKey = "workflows-browser.fixture.v1.marker";
  const source = new URLSearchParams(location.search).get("source");
  const labels = {
    "target-blank": "Enlace con target=_blank",
    "window-open": "Solicitud window.open",
    "same-tab": "Navegación en la misma pestaña"
  };
  document.getElementById("current-origin").textContent = location.origin;
  document.getElementById("source").textContent = labels[source] || "Apertura directa";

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
