#!/bin/sh
# Deploy server/app.py + server/static/index.html to Hearth on CT 102 and (re)write the Home-tab settings.
# Backs up the running files first; undo = copy the .bak-<stamp> files back and `docker compose up -d`.
# Host: HEARTH_HOST overrides the Proxmox host (default root@arrakis, via Tailscale MagicDNS), so that
# no machine address is kept in this file: HEARTH_HOST=root@other-host sh deploy-ct102.sh
set -eu
H=${HEARTH_HOST:-root@arrakis}      # the Proxmox host; override with HEARTH_HOST=... if the name does not resolve
T=$(date +%Y%m%d-%H%M)
D=$(cd "$(dirname "$0")" && pwd)/server

ssh $H "pct exec 102 -- sh -c 'cd /opt/hearth && cp -a app.py app.py.bak-$T && cp -a static/index.html static/index.html.bak-$T && cp -a deploy.env deploy.env.bak-$T'"
ssh $H "pct exec 102 -- sh -c 'cat > /opt/hearth/app.py'" < "$D/app.py"
ssh $H "pct exec 102 -- sh -c 'cat > /opt/hearth/static/index.html'" < "$D/static/index.html"
ssh $H "pct exec 102 -- sh -c 'cat > /opt/hearth/static/add.html'" < "$D/static/add.html"     # phone page (v1.9.0)

# Home tab settings: drop any earlier block, then append the current one
ssh $H "pct exec 102 -- sed -i -e '/^# Home tab/d' -e '/^HOME_/d' -e '/^PLANT_DRY=/d' -e '/^MUSIC_SPEAKERS=/d' -e '/^HA_ALERTS=/d' -e '/^# Slideshow season/d' -e '/^SEASON_SHARE=/d' -e '/^# Meal plan/d' -e '/^MEAL_/d' /opt/hearth/deploy.env"
ssh $H "pct exec 102 -- sh -c 'cat >> /opt/hearth/deploy.env'" <<'EOF'
# Home tab, music rooms + alerts (updated 2026-12-08)
HOME_LIGHTS_TITLE=Kitchen
HOME_LIGHTS=light.kitchen_kitchen4_matter+light.kitchen1_light|Kitchen,light.lantern|Lantern,#Living room,light.ylceilinglightarwen_fe8c|Ceiling|light.living_room_ceiling_moonlight,~light.living_room_ceiling_ambilight|Ambilight,light.living_room_snowflake|Snowflake,light.couch|Couch,light.plant|Plant,light.flower|Flower lamp,switch.pm_carpet|Carpet,#Dining room,light.dining_books_light|Bookshelf,light.dining_table_lamp|Table lamp,light.kids_desk_lamp|Desk lamp,#Entrance & storage,switch.hallway|Entrance,light.storage|Storage,#Kids,light.light_square_light|Ceiling,light.yeelight_bslamp3_0x1778cdb8|Bedside lamp,light.kids_hanna|Hanna,light.kids_petrus|Petrus,switch.kids_heated_blankets|Blankets,#Bedroom,light.light_ceiling_light|Ceiling,light.light_yellow_light|Yellow lamp,light.bedroom_vibe_lamp|Vibe lamp,switch.light_ivar_switch|Ivar,#Office,light.light_ceiling_office|Ceiling|light.office_ceiling_moonlight,~light.office_ceiling_ambilight|Ambilight,light.light_desk_chris_mijia_desk_lamp_sw|Desk lamp,light.light_bookshelf_light|Bookshelf,#Bathroom & washroom,light.light_bathroom_light|Bathroom,light.washroom|Washroom
HOME_MEDIA=media_player.arakeen|Living room TV
HOME_PLANTS=Monstera|sensor.hobeian_zg_303z_humidity|sensor.hobeian_zg_303z_temperature|sensor.hobeian_zg_303z_battery,Ivy|sensor.ivy_humidity|sensor.ivy_temperature|sensor.ivy_battery
PLANT_DRY=20
MUSIC_SPEAKERS=media_player.right|Kitchen,media_player.unnamed_room_2|Living room,media_player.unnamed_room_5|Bedroom
HA_ALERTS=input_boolean.geyser_load_shed|Geyser off · load shed
# Night button: everything else off (2026-11-24; blankets kept, they run 19:00-07:30, 2026-12-08)
HOME_NIGHT_KEEP=light.light_yellow_light,light.yeelight_bslamp3_0x1778cdb8,switch.kids_heated_blankets
# Snowflake: pattern picker on its tile (2026-11-24)
HOME_PATTERNS=light.living_room_snowflake
# Slideshow season: half the slides from frame-art's monthly theme (2026-11-23)
SEASON_SHARE=50
# Meal plan: a Local Calendar "Meals" in HA (the Plan button stays hidden until it exists) (2026-11-24)
MEAL_CALENDAR=calendar.meals|Meals|#3c9d5d
EOF
# v1.9.0 recipes: the Claude SDK in the container (once; backs the compose file up first).
# ANTHROPIC_API_KEY lives only in /opt/hearth/deploy.env on CT 102 (set by hand), never in this script.
ssh $H "pct exec 102 -- sh -c 'cd /opt/hearth && grep -q \"websockets anthropic\" docker-compose.yml || { cp -a docker-compose.yml docker-compose.yml.bak-$T && sed -i \"s/pip install flask websockets /pip install flask websockets anthropic /\" docker-compose.yml; }'"
ssh $H "pct exec 102 -- sh -c 'cd /opt/hearth && docker compose up -d --force-recreate'"
sleep 15
echo "--- check"
curl -s https://hearth.vault189.io/api/home | head -c 600; echo
echo "backups: /opt/hearth/*.bak-$T"
