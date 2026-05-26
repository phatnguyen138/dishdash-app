import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import GeolocationHook from "./hooks/geolocation"

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
let liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {Geolocation: GeolocationHook}
})

liveSocket.connect()
window.liveSocket = liveSocket
