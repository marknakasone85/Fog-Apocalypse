# Installing Fog Apocalypse

There's a download for **Mac**, **Windows PC** and **Linux**, all on the
[Releases page](https://github.com/marknakasone85/Fog-Apocalypse/releases) under **Assets**. Nothing else
needs installing. Macs, PCs and Linux computers can play together on the same Wi-Fi.

## On a Mac (Apple chip or Intel)

1. Open the [Releases page](https://github.com/marknakasone85/Fog-Apocalypse/releases) and, under **Assets**,
   download **FogApocalypse-mac.zip**. Nothing else needs installing.
2. Double-click the zip to unzip it, then drag **Fog Apocalypse** into your **Applications** folder.
3. The first time you open it, macOS blocks it, because it isn't from the App Store:
   - Press **Done**, open **System Settings > Privacy & Security**, scroll down and press **Open Anyway**.
   - On older macOS you can instead right-click the app and choose **Open**.
4. **To play together, the Mac has to let the game use your Wi-Fi.** The first time you press
   **Play together on the Wi-Fi**, macOS asks whether Fog Apocalypse may *find devices on your local network*:
   press **Allow**. If you pressed Don't Allow, or it never asked, switch it on yourself:
   **System Settings > Privacy & Security > Local Network > Fog Apocalypse**. Without it the other computer's game
   can show in your list and still never answer when you join. Do this on **every Mac** that plays.

## On a Windows PC (64-bit Windows 10 or 11)

1. Download **FogApocalypse-windows.zip**, right-click it and choose **Extract All** (don't run the game from inside
   the zip).
2. Open the **Fog Apocalypse** folder and double-click **FogApocalypse.exe**.
3. The first time, Windows says **"Windows protected your PC"**, because the game isn't from a big company.
   Press **More info**, then **Run anyway**.
4. When Windows Firewall asks, tick **Private networks** and press **Allow**. That's what lets friends on your
   Wi-Fi find your game.

It needs a graphics card from about the last eight years (Vulkan or DirectX 12); updating the graphics driver
helps if it won't start. On a slower laptop, lower the picture quality in **Settings**.

## On Linux (64-bit)

1. Download **FogApocalypse-linux.zip** and unzip it.
2. Run **FogApocalypse.x86_64** in the **Fog Apocalypse** folder (double-click it, or `./FogApocalypse.x86_64`
   in a terminal). If it won't start, make it runnable with `chmod +x FogApocalypse.x86_64`.
3. It needs Vulkan graphics drivers (most Linux systems have them). If your firewall is on, let the game in:
   `sudo ufw allow 24690:24691/udp`.

## The source code

The green **Code > Download ZIP** button gives you the source code instead, which needs
[Godot 4.8](https://godotengine.org) to run.

## Playing together on the same Wi-Fi

- Every computer needs the **same version** (the one on the Releases page). When a new version comes out,
  update every computer.
- The host presses **Play together on the Wi-Fi > Open my bunker to friends**. If the computer asks whether to
  accept incoming network connections, press **Allow** (on a PC: tick **Private networks**, then **Allow**).
- Everyone else presses **Play together on the Wi-Fi**. If macOS asks to find devices on your local network, press
  **Allow**. Then click the game in the list (or type the address shown on the host's screen). No code is needed.
  The game keeps trying for 24 seconds, so give it a moment.
- **Want a code?** The host can tick **Ask friends for a code**: four digits appear on the host's screen (and on the
  Esc menu during a game), and friends get a box to type them in.
- **Wi-Fi dropped?** Join again the same way: you get your mask, your pack and your health back.
- **The game is in the list but you can't get in?** After a few seconds the list says so itself, under the game:
  "This computer can HEAR that game but can't REACH it." Nearly always it's the computer that is trying to join:
  on that Mac open **System Settings > Privacy & Security > Local Network**, switch Fog Apocalypse **off and on
  again**, then **quit the game and open it again**. Switch off any VPN (Tailscale and the like) on both computers.
  If that isn't it, do the same on the host's Mac, and quit and reopen the game there too.
- **Switched on and still no answer?** Some versions of macOS 26 have a fault where the switch is on and the game is
  still kept off the Wi-Fi. Switch Fog Apocalypse **off and on again** in that list, then quit and reopen the game
  (it may need doing again after the Mac restarts). If that doesn't help, start the game from **Terminal**, which
  macOS lets through: open Terminal, paste this line and press Return:
  `/Applications/Fog\ Apocalypse.app/Contents/MacOS/Fog\ Apocalypse`
- **Dropped out?** The main menu has a **Join ...'s bunker again** button: one click and you're back with your things.
- **Something else wrong?** **Play together > Show the connection log** opens a file that says what the connection
  did and when. It stays on your computer and holds no addresses; it's what to send whoever is fixing the game.
- **Not showing up?** Check that everyone is on the same Wi-Fi (not a guest network), then check
  **System Settings > Privacy & Security > Local Network**: it should be switched on for Fog Apocalypse.
  If the host said **Don't Allow** to incoming connections, change it in
  **System Settings > Network > Firewall > Options**.
  On a PC, also check that the Wi-Fi is set to **Private network** (Settings > Network & internet > Wi-Fi >
  your network): Windows hides games on a **Public** network.

## Updating

Download the new zip and unzip it. On a Mac, drag the app into **Applications** again, replacing the old copy;
on a PC or Linux, replace the old folder. Your saved game is kept: it's stored separately from the game.

## Playing safely on your home Wi-Fi

- The game only talks to computers on your own network, and only while someone is hosting or looking for a game.
  It sends a player name (it starts as "Survivor"; any nickname is fine, it doesn't need a real name) and nothing
  else about you or your computer. It keeps a connection log on your own computer (who joined and left, by nickname,
  and when the connection went quiet) and remembers the last game you joined so you can get back in.
- **Never set up port forwarding** for ports 24690 to 24692 on your router: the game is for the home network only.
- Anyone on the same Wi-Fi can see a hosted game and join it. On a Wi-Fi you share with people you don't know,
  tick **Ask friends for a code** when you host: then only people you tell the four digits can get in. The code
  stays the same for an evening (six hours), so friends who drop out can get straight back in, then changes.
