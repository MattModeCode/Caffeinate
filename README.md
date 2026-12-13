<h1 align="center">Caffeinate</h1>
<p align="center">Keep your Mac awake for a download, a long build or a presentation, straight from the menu bar.</p>

<p align="center">
  <img src="docs/screenshots/demo.gif" width="360" alt="Caffeinate starts a one-hour session, counts down and returns to the timer controls.">
</p>

## Build and install

Use macOS 14 or later and Xcode 15 or later. The app has no third-party dependencies.

```sh
git clone https://github.com/MattModeCode/Caffeinate.git
cd Caffeinate
./Scripts/build.sh
open .build/Caffeinate.app
```

For a permanent install, quit Caffeinate and drag `.build/Caffeinate.app` into Applications. The build script signs the app locally. It does not require an Apple Developer account.

## Start a session

1. Click the coffee cup in the menu bar. Type the days, hours and minutes, use the arrows or choose a preset.
2. Leave **Keep display awake** off for background work. Turn it on for a presentation.
3. Choose **Start session** or press Return. The cup fills in while the timer runs.

Press Escape to hide the panel. Click the cup again to check the countdown or stop early. To quit, open the menu in the upper-right corner of the panel and choose **Quit Caffeinate**.

<table>
  <tr>
    <td><img src="docs/screenshots/setup.png" width="320" alt="Duration fields, four presets and the display switch"></td>
    <td><img src="docs/screenshots/active.png" width="320" alt="Active session showing the end time, countdown and stop button"></td>
  </tr>
  <tr>
    <td>Set a timer from one minute to 99 days, 23 hours and 59 minutes.</td>
    <td>Check when the session ends and whether the display can sleep.</td>
  </tr>
</table>

## How it works

Caffeinate runs the built-in macOS utility `/usr/bin/caffeinate` with `-i` to prevent idle system sleep. The display switch adds `-d`. Each session includes a timeout in seconds (`-t`) and the app’s process ID (`-w`). Stopping or quitting releases the session. Closing a laptop lid or choosing Sleep can still put the Mac to sleep.

The app saves the display preference locally. It uses no network services. The lakeside scene is drawn in Swift and honours Reduce Motion.

## Tests

Run `swift test` to check duration limits, screen placement, session expiry, process cleanup, restart behaviour and launch failures. The integration tests briefly run the real macOS utility.

To check a live session, run `pmset -g assertions` in Terminal. Look for `caffeinate` and `PreventUserIdleSystemSleep`. Turning on the display option also adds `PreventUserIdleDisplaySleep`.
