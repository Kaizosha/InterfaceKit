# What to Test

InterfaceKit 4.4.1: rows keep their words on one line. It also carries 4.4.0: the Kaizōsha mark has an opening of its own, on its side Start stays beneath the mark, and the signature in Credits stretches when pulled.

- Open Preferences, How to Use and App Version, upright and on its side. Every row's title and value should stay on one line, with longer words ending in "…" rather than wrapping onto a second line. With the largest accessibility text size (Settings, Accessibility, Display & Text Size, Larger Text), rows may wrap again so nothing is cut off.

- Open the app. The Kaizōsha mark should glide up from the bottom of the screen, through the middle and into the Dynamic Island in one smooth movement, slowing a little as it passes the middle but never stopping or bending, and with no taps. It grows a little until it passes the middle, staying smaller than it is above Start, then shrinks and fades into the Dynamic Island. It comes back down above Start as the sheet rises.
- Pull Start down: the mark goes into the Dynamic Island as before, and the opening plays again. Browse Components, then The Opening, Start, should replay it too.
- Turn the iPhone on its side. Start should be a normal sheet that fills the screen, not beside the mark. Open Preferences: it should fill the screen too, with nothing at its left or right, and close with its button, since a sheet that fills the screen is not pulled down. Turn back upright: the mark is above Start again, and Start pulls away again.
- On an iPad on its side, the mark should stay above Start, with Start beneath it as when upright.
- Browse Components, then Made by Kaizōsha: once the signature has written itself, pull it. It should stay in its place and stretch toward your finger like elastic, without sliding away, and spring back when you let go. Credits should not scroll or close while you pull it.
- With Reduce Motion on (Settings, Accessibility, Motion), the mark should only fade in and out in the middle.
- Preferences, then App Version: 4.4.1 should be at the top with "One line a row", then 4.4.0 with "Stacked, never side by side" and "A signature you can pull", then 4.3.0 with "An opening of its own".
