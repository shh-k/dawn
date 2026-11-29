# Broadcom Wi-Fi chips (PCI device ids, vendor 14e4) that only Broadcom's wl driver runs: the in-kernel
# b43 needs firmware NixOS can't ship, and brcmsmac/brcmfmac chips (BCM4313, BCM43224/5, BCM43602) are
# left out. Shared by modules/hardware/broadcom.nix and the install USB.
[
  "4311" "4312" "4315" # BCM4311, BCM4312
  "4328" "4329" "432a" # BCM4321
  "432b" "432c" "432d" # BCM4322
  "4331" # BCM4331
  "4358" "4359" # BCM43227, BCM43228
  "4360" "43a0" "43b1" # BCM4360, BCM4352
  "4365" # BCM43142
]
