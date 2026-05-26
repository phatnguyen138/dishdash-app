const GeolocationHook = {
  mounted() {
    if ("geolocation" in navigator) {
      navigator.geolocation.getCurrentPosition(
        (position) => {
          this.pushEvent("update_location", {
            lat: position.coords.latitude,
            lng: position.coords.longitude
          })
        },
        (_error) => {
          // Silently ignore permission denial or errors
        }
      )
    }
  }
}

export default GeolocationHook
