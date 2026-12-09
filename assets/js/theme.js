// Applies the persisted theme before the page renders.
//
// The root layout loads this bundle synchronously (not deferred) so a stored
// theme is in place before the first paint. Keep it dependency-free and safe to
// run from <head>: it only touches documentElement, localStorage and window.
const setTheme = (theme) => {
  if (theme === "system") {
    localStorage.removeItem("phx:theme")
    document.documentElement.removeAttribute("data-theme")
  } else {
    localStorage.setItem("phx:theme", theme)
    document.documentElement.setAttribute("data-theme", theme)
  }
}

if (!document.documentElement.hasAttribute("data-theme")) {
  setTheme(localStorage.getItem("phx:theme") || "system")
}

window.addEventListener("storage", (event) => {
  if (event.key === "phx:theme") setTheme(event.newValue || "system")
})

window.addEventListener("phx:set-theme", (event) => setTheme(event.target.dataset.phxTheme))
