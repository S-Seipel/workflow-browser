"use strict";

(function () {
  const markerKey = "workflows-browser.fixture.v1.marker";
  const visitsKey = "workflows-browser.fixture.v1.visits";
  const startedAt = Date.now();
  let ticks = 0;
  let frames = 0;
  let animationEnabled = false;
  let animationRequest = null;
  let lastFrameDisplay = 0;
  const originalTitle = document.title;
  let titleTimer = null;
  let titleChanges = 0;
  let viewportChanges = 0;
  let viewportBaseline = null;
  const element = function (id) { return document.getElementById(id); };

  function currentViewport() {
    return { width: window.innerWidth, height: window.innerHeight };
  }

  function showViewport() {
    const current = currentViewport();
    element("viewport-width").textContent = String(current.width);
    element("viewport-height").textContent = String(current.height);
    element("viewport-resizes").textContent = String(viewportChanges);
    element("viewport-breakpoint").textContent = window.matchMedia("(max-width: 720px)").matches
      ? "Compacto: hasta 720 px" : "Amplio: más de 720 px";
    if (viewportBaseline === null) {
      element("viewport-status").textContent = "Fijá la medida inicial cuando la ventana esté quieta.";
      return;
    }
    const unchanged = current.width === viewportBaseline.width && current.height === viewportBaseline.height;
    element("viewport-status").textContent = unchanged && viewportChanges === 0
      ? "Sin cambios de viewport. Abrí y cerrá los paneles para comprobar que siga así."
      : "Se observó un cambio de tamaño. Si no redimensionaste la ventana, registrá qué panel estabas abriendo.";
  }

  element("reset-viewport").addEventListener("click", function () {
    viewportBaseline = currentViewport();
    viewportChanges = 0;
    showViewport();
  });
  window.addEventListener("resize", function () {
    viewportChanges += 1;
    showViewport();
  });
  showViewport();

  function recordEvent(message) {
    const entry = document.createElement("li");
    entry.textContent = new Date().toLocaleTimeString() + " · " + message;
    const list = element("events");
    list.prepend(entry);
    while (list.children.length > 8) {
      list.lastElementChild.remove();
    }
  }

  function showMarker() {
    try {
      element("stored-marker").textContent = localStorage.getItem(markerKey) || "sin marca";
      element("visits").textContent = localStorage.getItem(visitsKey) || "0";
      return true;
    } catch (_) {
      element("storage-status").textContent = "Almacenamiento local no disponible. La prueba de separación de perfiles no es concluyente.";
      return false;
    }
  }

  function updateDocumentState() {
    element("visibility").textContent = document.visibilityState;
    element("focus").textContent = document.hasFocus() ? "con foco" : "sin foco";
  }

  function animate(timestamp) {
    if (!animationEnabled) {
      animationRequest = null;
      return;
    }
    frames += 1;
    const trackWidth = element("animation-dot").parentElement.clientWidth;
    const maximum = Math.max(0, trackWidth - 35);
    const position = (Math.sin(timestamp / 700) + 1) * maximum / 2;
    element("animation-dot").style.transform = "translateX(" + position + "px)";
    if (timestamp - lastFrameDisplay >= 250) {
      element("frames").textContent = String(frames);
      lastFrameDisplay = timestamp;
    }
    animationRequest = requestAnimationFrame(animate);
  }

  element("current-origin").textContent = location.origin;
  const randomID = (window.crypto && typeof window.crypto.randomUUID === "function")
    ? window.crypto.randomUUID().slice(0, 8)
    : Math.random().toString(16).slice(2, 10);
  element("page-id").textContent = randomID;

  try {
    const previous = Number(localStorage.getItem(visitsKey) || "0");
    const next = Number.isSafeInteger(previous) && previous >= 0 ? previous + 1 : 1;
    localStorage.setItem(visitsKey, String(next));
    showMarker();
    element("storage-status").textContent = "Solo se guardan una marca ficticia y un contador en localStorage. No se crean cookies.";
  } catch (_) {
    showMarker();
  }

  element("save-marker").addEventListener("click", function () {
    const marker = element("session-marker").value.trim();
    if (!marker) {
      element("storage-status").textContent = "Escribí una marca ficticia antes de guardarla.";
      return;
    }
    try {
      localStorage.setItem(markerKey, marker);
      showMarker();
      element("storage-status").textContent = "Marca guardada. Abrí la misma dirección en otro perfil para comparar.";
    } catch (_) {
      element("storage-status").textContent = "No se pudo guardar la marca. Revisá el almacenamiento de este perfil.";
    }
  });

  element("clear-marker").addEventListener("click", function () {
    try {
      localStorage.removeItem(markerKey);
      element("session-marker").value = "";
      showMarker();
      element("storage-status").textContent = "Marca borrada. El contador de cargas permanece.";
    } catch (_) {
      element("storage-status").textContent = "No se pudo borrar la marca.";
    }
  });

  window.addEventListener("storage", function (event) {
    if (event.key === markerKey || event.key === visitsKey) {
      showMarker();
      recordEvent("Cambió el almacenamiento desde otra pestaña del mismo perfil.");
    }
  });

  element("toggle-animation").addEventListener("click", function () {
    animationEnabled = !animationEnabled;
    element("toggle-animation").setAttribute("aria-pressed", String(animationEnabled));
    element("toggle-animation").textContent = animationEnabled ? "Detener animación JavaScript" : "Activar animación JavaScript leve";
    if (animationEnabled && animationRequest === null) {
      animationRequest = requestAnimationFrame(animate);
      recordEvent("Animación de prueba activada.");
    } else if (!animationEnabled && animationRequest !== null) {
      cancelAnimationFrame(animationRequest);
      animationRequest = null;
      element("frames").textContent = String(frames);
      recordEvent("Animación de prueba desactivada.");
    }
  });

  element("toggle-title").addEventListener("click", function () {
    if (titleTimer !== null) {
      clearInterval(titleTimer);
      titleTimer = null;
      document.title = originalTitle;
      element("toggle-title").textContent = "Cambiar el título cada 100 ms";
      element("toggle-title").setAttribute("aria-pressed", "false");
      recordEvent("Cambios continuos de título detenidos.");
      return;
    }
    titleChanges = 0;
    titleTimer = setInterval(function () {
      titleChanges += 1;
      document.title = "Título " + titleChanges + " · Prueba de retención";
      element("title-changes").textContent = String(titleChanges);
    }, 100);
    element("toggle-title").textContent = "Detener cambios de título";
    element("toggle-title").setAttribute("aria-pressed", "true");
    recordEvent("Cambios de título cada 100 ms activados. Mantené esta pestaña visible y revisá las inactivas.");
  });

  setInterval(function () {
    ticks += 1;
    element("ticks").textContent = String(ticks);
    element("elapsed").textContent = String(Math.floor((Date.now() - startedAt) / 1000));
    updateDocumentState();
  }, 1000);

  document.addEventListener("visibilitychange", function () {
    updateDocumentState();
    recordEvent("visibilitychange: " + document.visibilityState);
  });
  window.addEventListener("focus", function () {
    updateDocumentState();
    recordEvent("El documento recibió foco.");
  });
  window.addEventListener("blur", function () {
    updateDocumentState();
    recordEvent("El documento perdió foco.");
  });
  window.addEventListener("pageshow", function (event) {
    recordEvent("pageshow; restaurado desde caché: " + (event.persisted ? "sí" : "no"));
  });
  window.addEventListener("pagehide", function () {
    recordEvent("pagehide");
  });

  element("test-form").addEventListener("submit", function (event) {
    event.preventDefault();
    element("form-status").textContent = "Validación local completada. No se envió ni guardó el contenido de los campos.";
  });
  element("test-form").addEventListener("reset", function () {
    element("form-status").textContent = "Formulario vacío. No se guardó su contenido.";
  });

  element("open-popup").addEventListener("click", function () {
    window.open("popup.html?source=window-open", "_blank", "noopener,width=680,height=520");
    element("popup-status").textContent = "Solicitud enviada. Verificá que la nueva pestaña use el mismo perfil y muestre su marca.";
  });

  element("open-linked-popup").addEventListener("click", function () {
    window.open("popup.html?source=linked-popup", "_blank", "width=680,height=520");
    element("popup-status").textContent = "Ventana con opener solicitada. Mientras siga vinculada, ambas pestañas deben conservarse para no interrumpir su comunicación.";
  });

  element("local-files").addEventListener("change", function () {
    const list = element("file-list");
    list.replaceChildren();
    const files = Array.from(element("local-files").files || []);
    files.forEach(function (file) {
      const item = document.createElement("li");
      item.textContent = file.name + " · " + file.size + " bytes · " + (file.type || "tipo no informado");
      list.appendChild(item);
    });
    if (files.length === 0) {
      const item = document.createElement("li");
      item.textContent = "Ningún archivo seleccionado.";
      list.appendChild(item);
    }
  });
  element("clear-files").addEventListener("click", function () {
    element("local-files").value = "";
    element("local-files").dispatchEvent(new Event("change", { bubbles: true }));
  });

  updateDocumentState();
  recordEvent("Script de prueba iniciado; ID de carga: " + randomID);
}());
