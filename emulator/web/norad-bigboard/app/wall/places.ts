// Where things are. Every position is [lon, lat]. The installations are
// real ones of 1983 (missile wings, SAC and naval bases, Soviet rocket
// divisions) so that a symbol sits where the film's audience would expect
// one; which symbol a base gets follows the stills (bar clusters for missile
// fields, triangles for air bases, squares and hexagons on the coasts).
// No imports: show.ts reads this under bare `node --test`.

export type LonLat = [number, number];

export interface Place {
  name: string;
  at: LonLat;
}

/** Minuteman and Titan fields: the `IIII` bar clusters. Big wings get more
 *  than one cluster, as on the film's map. */
export const MISSILE_FIELDS: LonLat[] = [
  [-111.2, 47.5], [-109.6, 47.2], [-110.4, 46.3], // Malmstrom
  [-101.4, 48.4], [-100.2, 47.9], // Minot
  [-97.4, 48.0], [-98.3, 47.3], // Grand Forks
  [-103.1, 44.1], [-102.0, 44.8], // Ellsworth
  [-104.9, 41.1], [-103.6, 41.5], [-103.9, 40.4], // F.E. Warren
  [-93.5, 38.7], [-94.3, 38.1], // Whiteman
  [-97.3, 37.6], // McConnell
  [-92.2, 34.9], // Little Rock
  [-110.9, 32.2], // Davis-Monthan
];

/** Air bases: outlined triangles. */
export const AIR_BASES: LonLat[] = [
  [-117.6, 47.6], [-122.5, 47.1], [-121.4, 39.1], [-121.9, 38.3], [-120.6, 37.4],
  [-117.3, 33.9], [-120.6, 34.7], [-115.0, 36.2], [-112.0, 41.1], [-112.4, 33.5],
  [-106.6, 35.0], [-106.1, 32.9], [-99.9, 32.4], [-97.4, 32.8], [-93.7, 32.5],
  [-97.4, 35.4], [-95.9, 41.1], [-87.4, 46.4], [-83.4, 44.5], [-86.2, 40.7],
  [-84.0, 39.8], [-75.4, 43.2], [-73.5, 44.7], [-67.9, 46.9], [-70.8, 43.1],
  [-74.6, 40.0], [-75.5, 39.1], [-76.4, 37.1], [-78.0, 35.3], [-83.6, 32.6],
  [-86.5, 30.5], [-82.5, 27.9], [-80.4, 25.5], [-89.9, 36.0],
];

/** Naval bases: small squares, hexagons for the submarine bases. */
export const NAVAL_BASES: { at: LonLat; hex: boolean }[] = [
  { at: [-122.7, 47.7], hex: true }, { at: [-124.1, 44.6], hex: false },
  { at: [-122.3, 37.8], hex: false }, { at: [-117.2, 32.7], hex: false },
  { at: [-76.3, 36.9], hex: false }, { at: [-81.5, 30.8], hex: true },
  { at: [-72.1, 41.4], hex: false }, { at: [-79.9, 32.8], hex: true },
  { at: [-87.3, 30.4], hex: false },
];

/** Bases and depots of the west coast, for the regional screens: the Bay
 *  Area cluster the film's California screen is centred on, the Central
 *  Valley, the southern deserts, Puget Sound. */
export const WEST_COAST_SITES: LonLat[] = [
  [-122.3, 37.78], [-122.27, 38.1], [-122.05, 37.42], [-122.38, 37.62], [-122.17, 37.72],
  [-121.93, 38.26], [-121.3, 38.56], [-121.4, 38.67], [-121.44, 39.14], [-120.57, 37.38],
  [-119.95, 36.33], [-121.76, 36.59], [-121.4, 36.0], [-120.57, 34.74], [-119.12, 34.12],
  [-117.88, 34.9], [-117.38, 34.6], [-117.69, 35.69], [-117.26, 33.88], [-117.24, 34.1],
  [-117.35, 33.3], [-117.14, 32.87], [-117.2, 32.7], [-116.62, 35.26], [-115.03, 36.24],
  [-118.7, 39.42], [-118.03, 36.02], [-119.07, 38.0], [-122.5, 37.83], [-121.6, 37.7],
  [-122.71, 47.7], [-122.48, 47.14], [-122.65, 47.56], [-122.66, 48.35], [-122.28, 47.92],
  [-117.65, 47.62], [-119.32, 46.56], [-122.6, 45.6], [-123.9, 46.2],
];

export const NORAD: LonLat = [-104.85, 38.74];

export const US_CITIES: Place[] = [
  { name: "SEATTLE", at: [-122.3, 47.6] }, { name: "PORTLAND", at: [-122.7, 45.5] },
  { name: "SAN FRANCISCO", at: [-122.4, 37.8] }, { name: "LOS ANGELES", at: [-118.2, 34.1] },
  { name: "SAN DIEGO", at: [-117.2, 32.7] }, { name: "LAS VEGAS", at: [-115.1, 36.2] },
  { name: "SALT LAKE CITY", at: [-111.9, 40.8] }, { name: "DENVER", at: [-105.0, 39.7] },
  { name: "PHOENIX", at: [-112.1, 33.4] }, { name: "ALBUQUERQUE", at: [-106.7, 35.1] },
  { name: "DALLAS", at: [-96.8, 32.8] }, { name: "HOUSTON", at: [-95.4, 29.8] },
  { name: "KANSAS CITY", at: [-94.6, 39.1] }, { name: "ST LOUIS", at: [-90.2, 38.6] },
  { name: "MINNEAPOLIS", at: [-93.3, 45.0] }, { name: "CHICAGO", at: [-87.6, 41.9] },
  { name: "DETROIT", at: [-83.0, 42.3] }, { name: "CLEVELAND", at: [-81.7, 41.5] },
  { name: "PITTSBURGH", at: [-80.0, 40.4] }, { name: "ATLANTA", at: [-84.4, 33.7] },
  { name: "MIAMI", at: [-80.2, 25.8] }, { name: "NEW ORLEANS", at: [-90.1, 30.0] },
  { name: "WASHINGTON DC", at: [-77.0, 38.9] }, { name: "BALTIMORE", at: [-76.6, 39.3] },
  { name: "PHILADELPHIA", at: [-75.2, 40.0] }, { name: "NEW YORK", at: [-74.0, 40.7] },
  { name: "BOSTON", at: [-71.1, 42.4] }, { name: "NORFOLK", at: [-76.3, 36.9] },
];

/** Bases the film names on its US screens during the attack. */
export const NAMED_BASES: Place[] = [
  { name: "GRAND FORKS", at: [-97.4, 48.0] },
  { name: "LORING", at: [-67.9, 46.9] },
];

/** NORAD air-defence sectors as the US screen draws them: straight dotted
 *  boundaries and the numbers 20-27. Read off the stills, so approximate. */
export const SECTOR_LINES: LonLat[][] = [
  [[-114, 57], [-114, 49], [-114, 42]],
  [[-124.4, 42], [-96.5, 42]],
  [[-96.5, 57], [-96.5, 34.3]],
  [[-96.5, 54], [-82.5, 54], [-82.5, 44.5]],
  [[-82.5, 44.5], [-67, 44.5]],
  [[-82.5, 44.5], [-83.5, 41], [-75, 41]],
  [[-96.5, 39], [-88, 39], [-88, 36], [-84, 36], [-83.5, 41]],
  [[-98.5, 34.3], [-88.5, 34.3], [-88.5, 36]],
  [[-98.5, 34.3], [-98.5, 26]],
];

export const SECTOR_NUMBERS: Place[] = [
  { name: "26", at: [-119.5, 45.5] }, { name: "25", at: [-106, 44.8] },
  { name: "24", at: [-91, 44] }, { name: "22", at: [-74.5, 47.2] },
  { name: "21", at: [-76.2, 42.8] }, { name: "20", at: [-84, 33.5] },
  { name: "27", at: [-109, 37] },
];

/** Soviet missile submarines on station off both coasts (the red glyphs). */
export const SUB_STATIONS: LonLat[] = [
  [-129.5, 47.5], [-128.5, 44], [-128, 40.2], [-126.5, 37.6], [-124.5, 34.2], [-121, 31.6],
  [-119.5, 28.8], [-125, 30.5],
  [-66.5, 41.5], [-68.5, 38.2], [-70.5, 35.6], [-72.5, 33.6], [-74.8, 31], [-76.5, 28.4],
  [-70, 31.5], [-88, 26.5],
];

/** Strategic Rocket Forces divisions: where LAUNCH DETECTION rings appear. */
export const SOVIET_LAUNCH_SITES: LonLat[] = [
  [27.4, 49.3], [30.9, 48.1], [35.8, 54.0], [40.5, 56.9], [45.6, 51.7], [47.9, 56.6],
  [40.6, 62.9], [59.8, 51.0], [60.6, 53.1], [60.0, 58.1], [63.3, 46.0], [81.2, 49.2],
  [82.8, 52.5], [89.8, 55.3], [83.0, 55.3], [113.0, 51.9], [128.1, 51.4],
];

export const SOVIET_CITIES: Place[] = [
  { name: "MOSCOW", at: [37.6, 55.8] }, { name: "LENINGRAD", at: [30.3, 59.9] },
  { name: "KIEV", at: [30.5, 50.5] }, { name: "MINSK", at: [27.6, 53.9] },
  { name: "L'VOV", at: [24.0, 49.8] }, { name: "ROSTOV-ON-DON", at: [39.7, 47.2] },
  { name: "MURMANSK", at: [33.1, 69.0] }, { name: "SEVASTOPOL", at: [33.5, 44.6] },
  { name: "GORKY", at: [44.0, 56.3] }, { name: "KUYBYSHEV", at: [50.1, 53.2] },
  { name: "SVERDLOVSK", at: [60.6, 56.8] }, { name: "CHELYABINSK", at: [61.4, 55.2] },
  { name: "OMSK", at: [73.4, 55.0] }, { name: "NOVOSIBIRSK", at: [82.9, 55.0] },
  { name: "TASHKENT", at: [69.2, 41.3] }, { name: "ALMA-ATA", at: [76.9, 43.3] },
  { name: "KRASNOYARSK", at: [92.9, 56.0] }, { name: "IRKUTSK", at: [104.3, 52.3] },
  { name: "KHABAROVSK", at: [135.1, 48.5] }, { name: "VLADIVOSTOK", at: [131.9, 43.1] },
  { name: "PETROPAVLOVSK", at: [158.7, 53.0] }, { name: "BAKU", at: [49.9, 40.4] },
  { name: "TBILISI", at: [44.8, 41.7] }, { name: "ARKHANGELSK", at: [40.5, 64.5] },
];

/** The numbered regions of the Soviet screens. */
export const SOVIET_REGIONS: Place[] = [
  { name: "11", at: [52, 62] }, { name: "14", at: [76, 67] }, { name: "15", at: [106, 64] },
  { name: "16", at: [150, 63.5] }, { name: "12", at: [62, 44.5] }, { name: "13", at: [74, 47.5] },
];

/** City dots for the world screen: dense over Europe, sparse elsewhere, as
 *  in the stills. Positions only. */
export const WORLD_DOTS: LonLat[] = [
  // Europe
  [-0.1, 51.5], [-3.2, 55.9], [-6.3, 53.3], [2.3, 48.9], [4.4, 50.8], [4.9, 52.4], [13.4, 52.5],
  [9.9, 53.6], [11.6, 48.1], [8.7, 50.1], [6.9, 50.9], [16.4, 48.2], [14.4, 50.1], [21.0, 52.2],
  [19.0, 47.5], [26.1, 44.4], [23.3, 42.7], [20.5, 44.8], [23.7, 38.0], [12.5, 41.9], [9.2, 45.5],
  [14.3, 40.8], [7.7, 45.1], [-3.7, 40.4], [2.2, 41.4], [-9.1, 38.7], [-5.9, 37.4], [7.4, 46.9],
  [10.7, 59.9], [18.1, 59.3], [12.6, 55.7], [24.9, 60.2], [5.3, 60.4], [-21.9, 64.1], [28.9, 41.0],
  [32.9, 39.9], [18.4, 43.9], [15.9, 45.8], [17.1, 48.1], [19.9, 50.1], [18.6, 54.4], [1.4, 43.6],
  [5.4, 43.3], [-1.6, 47.2], [-4.2, 55.9], [-1.9, 52.5], [-2.2, 53.5],
  // Middle East, Africa
  [35.2, 31.8], [36.3, 33.5], [44.4, 33.3], [51.4, 35.7], [46.7, 24.7], [31.2, 30.0], [39.2, 21.5],
  [55.3, 25.3], [13.2, 32.9], [3.1, 36.7], [-7.6, 33.6], [10.2, 36.8], [32.5, 15.6], [38.7, 9.0],
  [36.8, -1.3], [3.4, 6.5], [-17.4, 14.7], [15.3, -4.3], [28.0, -26.2], [18.4, -33.9], [32.6, -25.9],
  [47.5, -18.9], [13.2, -8.8],
  // South and East Asia, Oceania
  [67.0, 24.9], [74.3, 31.5], [77.2, 28.6], [72.9, 19.1], [88.4, 22.6], [80.3, 13.1], [90.4, 23.7],
  [96.2, 16.8], [100.5, 13.8], [105.8, 21.0], [106.7, 10.8], [103.8, 1.3], [106.8, -6.2],
  [121.0, 14.6], [114.2, 22.3], [121.5, 25.0], [116.4, 39.9], [121.5, 31.2], [113.3, 23.1],
  [104.1, 30.7], [126.6, 45.8], [123.4, 41.8], [127.0, 37.6], [125.8, 39.0], [139.7, 35.7],
  [135.5, 34.7], [141.4, 43.1], [130.4, 33.6], [151.2, -33.9], [144.9, -37.8], [115.9, -31.9],
  [174.8, -36.9], [153.0, -27.5],
  // The Americas outside the US
  [-99.1, 19.4], [-103.3, 20.7], [-100.3, 25.7], [-82.4, 23.1], [-66.9, 10.5], [-74.1, 4.7],
  [-77.0, -12.0], [-70.7, -33.5], [-58.4, -34.6], [-56.2, -34.9], [-46.6, -23.5], [-43.2, -22.9],
  [-38.5, -12.9], [-34.9, -8.1], [-47.9, -15.8], [-79.5, 9.0], [-90.5, 14.6], [-78.5, -0.2],
  [-68.1, -16.5], [-73.6, 45.5], [-79.4, 43.7], [-75.7, 45.4], [-123.1, 49.3], [-114.1, 51.0],
  [-97.1, 49.9], [-63.6, 44.6], [-113.5, 53.5],
  // Alaska, Hawaii and the Pacific
  [-149.9, 61.2], [-147.7, 64.8], [-157.9, 21.3], [144.8, 13.5],
];
