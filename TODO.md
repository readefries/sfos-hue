TODO:
- Show Zigbee2MQTT groups as rooms/zones (2026-12-06): Lampje lists z2m devices (they
  join the store via MQTT) but not z2m groups, so the `Living_room` group created in
  zigbee2mqtt after migrating the Hue Runner spots from the Hue bridge does not appear.
  Map `zigbee2mqtt/bridge/groups` entries to the room/zone UI and control them via
  `zigbee2mqtt/<group>/set`, like bridge grouped_lights.

- Schedules editor over MQTT (2026-12-06): the automations container (router) owns the
  light schedules, hot-reloaded from the RETAINED topic `automations/schedules` (JSON
  array). Lampje should get a Schedules page that:
  1. subscribes to `automations/schedules` (retained) and lists the entries;
  2. lets the user add/edit/delete entries and republishes the WHOLE array, retained, to
     `automations/schedules` (the daemon validates and ignores invalid payloads, then
     logs "schedules reloaded from MQTT");
  3. reflects changes published by other clients via the subscription.
  Entry schema (same as `automations_schedules` in homelab group_vars / automations.json):
    { "name": str, "kind": "wake_up"|"off"|"scene", "enabled": bool,
      "time": "HH:MM" | "sunset-NN" | "sunrise+NN",
      "days": ["monday",...,"sunday"] or [] = every day,
      "targets": [z2m friendly names, e.g. "Hannah", "Piter", "Living_room", "Leeslamp"],
      "brightness": 0-254, "transition": seconds,            # wake_up only
      "turn_off_after_seconds": int,                          # wake_up only, optional
      "scene": name                                           # kind=scene only
    }
  Scene presets live daemon-side (`scenes` in automations.json: energise, concentrate,
  read, relax, nightlight, rest); offer those names in the scene picker.
  The MQTT connection already exists (core/ Zigbee2Mqtt / [mqtt] in lampje.conf:
  host 172.16.3.15, baseTopic zigbee2mqtt) — publish/subscribe outside that base topic.
  Reference: homelab commit 4ba5abf, jails/automations/files/automations.py.
