export const NotificationPlugin = async ({ $ }) => ({
  event: async ({ event }) => {
    if (event.type !== "session.idle") return
    if (process.platform === "darwin") {
      await $`osascript -e 'display notification "Session completed!" with title "opencode"'`.nothrow()
    } else if (process.platform === "linux" && process.env.DBUS_SESSION_BUS_ADDRESS) {
      await $`notify-send opencode "Session completed!"`.nothrow()
    }
  },
})
