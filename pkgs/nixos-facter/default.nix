# nixos-facter with one fix: 0.4.4 aborts the whole scan when a touchpad sits on a bus it has no
# mapping for (SPI on 2016-17 MacBook Pros, also ISHTP/AMD-SFH laptops): "unsupported bus type: Spi".
# Skip that one device instead, so the rest of the report (GPU, Wi-Fi, firmware) still gets written.
{ nixos-facter }:
nixos-facter.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    substituteInPlace pkg/hwinfo/input.go --replace-fail \
      'return nil, fmt.Errorf("unsupported bus type: %s", inputDevice.Bus)' \
      'slog.Warn("skipping touchpad on unsupported bus", "name", inputDevice.Name, "bus", fmt.Sprint(inputDevice.Bus)); continue'
  '';
})
