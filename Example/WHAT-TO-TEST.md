# What to Test

InterfaceKit 4.3.0: the example opens with the Kaizōsha mark's own opening.

- Open the app. The Kaizōsha mark should glide up from the bottom of the screen, through the middle and into the Dynamic Island in one smooth movement, slowing a little as it passes the middle but never stopping or bending, and with no taps. It grows a little until it passes the middle, staying smaller than it is above Start, then shrinks and fades into the Dynamic Island. It comes back down above Start as the sheet rises.
- Pull Start down: the mark goes into the Dynamic Island as before, and the opening plays again. Browse Components, then The Opening, Start, should replay it too.
- Turn the phone on its side and pull Start away: the mark should still glide up without stopping.
- On an iPad, where no camera shows in the window, the mark should go up into the top of the window instead.
- With Reduce Motion on (Settings, Accessibility, Motion), the mark should only fade in and out in the middle.
- Preferences, then App Version: 4.3.0 should be at the top, with "An opening of its own".
