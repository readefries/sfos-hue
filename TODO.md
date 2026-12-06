TODO:
- Show Zigbee2MQTT groups as rooms/zones (2026-12-06): Lampje lists z2m devices (they
  join the store via MQTT) but not z2m groups, so the `Living_room` group created in
  zigbee2mqtt after migrating the Hue Runner spots from the Hue bridge does not appear.
  Map `zigbee2mqtt/bridge/groups` entries to the room/zone UI and control them via
  `zigbee2mqtt/<group>/set`, like bridge grouped_lights.
