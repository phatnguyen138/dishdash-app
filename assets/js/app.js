import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

let Hooks = {}

Hooks.Geolocation = {
  mounted() {
    navigator.geolocation.getCurrentPosition(
      (position) => {
        this.pushEvent("geolocation", {
          lat: position.coords.latitude,
          lng: position.coords.longitude
        })
      },
      () => {}, // silently ignore all errors — server default coords apply
      { enableHighAccuracy: true, timeout: 10000 }
    )
  }
}

let liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: Hooks
})

liveSocket.connect()
window.liveSocket = liveSocket
