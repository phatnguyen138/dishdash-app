const GeolocationHook = {
  mounted() {
    this._watchId = null

    if (!("geolocation" in navigator)) {
      this.pushEvent("location_error", { reason: "not_supported" })
      return
    }

    const geoOptions = {
      enableHighAccuracy: true,
      timeout: 15000,
      maximumAge: 30000
    }

    // Get initial position
    navigator.geolocation.getCurrentPosition(
      (position) => {
        this.pushEvent("update_location", {
          lat: position.coords.latitude,
          lng: position.coords.longitude
        })
      },
      (error) => {
        const reasons = {
          1: "permission_denied",
          2: "position_unavailable",
          3: "timeout"
        }
        this.pushEvent("location_error", {
          reason: reasons[error.code] || "unknown"
        })
      },
      geoOptions
    )

    // Continuously watch for position updates
    this._watchId = navigator.geolocation.watchPosition(
      (position) => {
        this.pushEvent("update_location", {
          lat: position.coords.latitude,
          lng: position.coords.longitude
        })
      },
      (_error) => {
        // Silently ignore watch errors after initial error is reported
      },
      geoOptions
    )
  },

  destroyed() {
    if (this._watchId !== null) {
      navigator.geolocation.clearWatch(this._watchId)
      this._watchId = null
    }
  }
}

export default GeolocationHook