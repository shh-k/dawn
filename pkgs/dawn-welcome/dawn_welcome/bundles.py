"""What the Apps step offers. Every ID is a Flathub app ID."""

# Installed for everyone on first boot (shown as "Already included").
INCLUDED = ["org.mozilla.firefox", "org.videolan.VLC"]

# (flatpak_id, name, blurb) — the "Popular: tick to add" tiles.
POPULAR = [
    ("us.zoom.Zoom", "Zoom", "Video calls"),
    ("com.spotify.Client", "Spotify", "Music"),
    ("org.libreoffice.LibreOffice", "LibreOffice", "Word, Excel…"),
    ("com.google.Chrome", "Chrome", "Google's browser"),
    ("com.discordapp.Discord", "Discord", "Chat with friends"),
    ("io.github.mimbrero.WhatsAppDesktop", "WhatsApp", "Messages"),
    ("com.valvesoftware.Steam", "Steam", "Games"),
    ("com.usebottles.bottles", "Bottles", "Run Windows apps"),
]

# "What will you use your computer for?" chips → apps they tick.
BUNDLES = {
    "everyday": ["org.libreoffice.LibreOffice", "org.kde.okular", "org.kde.kcalc"],
    "work": ["org.libreoffice.LibreOffice", "us.zoom.Zoom", "org.kde.okular",
             "com.github.xournalpp.xournalpp"],
    "gaming": ["com.valvesoftware.Steam", "com.heroicgameslauncher.hgl",
               "com.usebottles.bottles", "com.discordapp.Discord"],
    "creative": ["org.kde.krita", "org.gimp.GIMP", "org.kde.kdenlive",
                 "org.audacityteam.Audacity", "org.inkscape.Inkscape"],
    "kids": ["org.tuxpaint.Tuxpaint", "org.kde.gcompris", "org.kde.ktuberling"],
}

BUNDLE_LABELS = {
    "everyday": "Everyday", "work": "Work and school", "gaming": "Gaming",
    "creative": "Creative", "kids": "Kids",
}

# Friendly names for bundle apps that are not in POPULAR.
NAMES = {
    "org.mozilla.firefox": "Firefox", "org.videolan.VLC": "VLC",
    "org.kde.okular": "Okular (PDFs)", "org.kde.kcalc": "Calculator",
    "com.github.xournalpp.xournalpp": "Xournal++ (notes)",
    "com.heroicgameslauncher.hgl": "Heroic (Epic & GOG games)",
    "org.kde.krita": "Krita (painting)", "org.gimp.GIMP": "GIMP (photos)",
    "org.kde.kdenlive": "Kdenlive (video)", "org.audacityteam.Audacity": "Audacity (sound)",
    "org.inkscape.Inkscape": "Inkscape (drawing)", "org.tuxpaint.Tuxpaint": "Tux Paint",
    "org.kde.gcompris": "GCompris (learning games)", "org.kde.ktuberling": "Potato Guy",
    **{i: n for i, n, _ in POPULAR},
}
