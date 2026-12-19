// Generates assets/map/style.json for the Protomaps v4 tile schema.
// Every resource points to __MAP_ROOT__, which the app replaces with the
// folder where it installed the map: the style must never need a connection.
import { writeFileSync } from 'node:fs';
import { layers, namedFlavor } from '@protomaps/basemaps';

const style = {
  version: 8,
  sources: {
    protomaps: {
      type: 'vector',
      attribution:
        '<a href="https://protomaps.com">Protomaps</a> © ' +
        '<a href="https://openstreetmap.org">OpenStreetMap</a>',
      url: 'pmtiles://__MAP_ROOT__/faro.pmtiles',
    },
  },
  sprite: '__MAP_ROOT__/sprites/light',
  glyphs: '__MAP_ROOT__/glyphs/{fontstack}/{range}.pbf',
  layers: layers('protomaps', namedFlavor('light'), { lang: 'pt' }),
};

// Font folders are bundled without spaces to keep the file paths simple.
const json = JSON.stringify(style, null, 1).replaceAll('Noto Sans ', 'NotoSans-');
writeFileSync(new URL('../../assets/map/style.json', import.meta.url), `${json}\n`);
