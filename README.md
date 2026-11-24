# GoOuts Terminal

The kitchen device. Installed on hardware GoOuts supplies, before handover.

**One job: take and manage food orders.**

| | |
|---|---|
| Runs on | A fixed tablet. Landscape, immersive, kiosk |
| Used by | Kitchen and counter staff, during service |
| Auth | **Device pairing, not a personal login.** See `pairing_screen.dart` |
| Theme | Dark. Readable across a hot kitchen |

## Deliberately not here

- **Menu structure and pricing.** Owner work. It is in GoOuts Partner
- **Earnings, payouts, documents, campaigns**
- **Short stay.** Guest names, addresses and arrival times must never be
  readable from a device on a kitchen counter. This is the main reason the two
  apps are separate

## Screens

```
live_orders_screen        incoming orders, accept, ready
item_availability_screen  we have run out of salmon
order_history_screen      today
printer_settings_screen   the device only
pairing_screen            pair this tablet to a business
terminal_shell            four destinations
```

Everything shared lives in `packages/goouts_partner_core`.

## Firestore

Unchanged from merchant_terminal: `merchants`, `menuCategories`, `items`,
`foodOrders`, `food_images`.

## Identifiers

| | |
|---|---|
| Bundle id | **`com.goouts.terminal`** |
| Dart package and folder | `goouts_terminal` |

Matches the estate: `com.goouts.app`, `com.goouts.lead`, `com.goouts.driver`.
Decided 3 August 2026. **Do not change it after publishing.** A changed bundle
id is a new app, and existing installs never receive it as an update.

## Still to do

- [ ] `flutterfire configure --project=goouts-f16db`
- [ ] Real device pairing. The inherited email and password form is a placeholder
- [ ] Scope the terminal credential so a stolen tablet reads orders and nothing
      else. **Enforce in Firestore rules, not in this app**
- [ ] Delete the four unused business sections in `printer_settings_screen.dart`
- [ ] **Test the receipt printer against real hardware.** The original
      merchant_terminal code was written for a bluetooth_print API that does
      not match 4.3.0, the newest version that actually exists on pub.dev. It
      referenced `PaperSize`, which the package does not export, and a `bold`
      parameter `LineText` does not have. Both were removed on 3 August 2026 so
      the app compiles. **The print path has never run.** It was never caught
      before because this project had no platform folders and was never built.
- [ ] Android kiosk configuration, device owner or screen pinning
- [ ] Icons, git, CI
