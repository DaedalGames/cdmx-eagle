# Eagle city packs

A normal launch still opens Tenochtitlan with the original Arcade and Realistic controls. A build with multiple installed cities opens a selector. Use **O** to choose a different city. **L** remains fullscreen in Tenochtitlan. In Rome, Venice and London, **Enter** follows the route, **A** and **D** bank, **W** dives, **S** climbs, **Space** flaps, **Esc** pauses and **R** returns to the start of the chapter.

## Game host

The game owns a single WebGPU adapter, device, canvas, frame loop and input lifetime. `src/native/flight-deck.js` starts a session for the chosen city. Each visit gets a signal, a scoped allocator, a reader, progress reporting, the camera and eagle factory, key state and a listener helper. A level returns a tick function and optional pause and teardown callbacks. Selecting another city cancels input and frames, drains submissions and releases its GPU resources before loading the next one. Menus remain usable during transfers.

For distribution with additional content, install `window.eagleContent` before the game module runs. Its `cities` array lists the installed IDs, including `cdmx`. The async `read(city, path, signal)` method returns a Uint8Array for a path relative to that city's content root. The optional `photos` object provides preview URLs keyed by ID. City data loads on selection. The launcher does not require another page or WebGPU context.

## Content roots

The base checkout includes Tenochtitlan. The three other packs are separate and require their original art. Each pack has its own root, so matching asset names in different versions of the world cannot overwrite each other.

| City ID | Entry points relative to its root | What the game reads |
| --- | --- | --- |
| `cdmx` | Original public assets | The island, canals, original flight modes and lighting |
| `venice` | `art/worlds/venice.play15.gz` | Venice Play15, including its authored canal district, traffic, boats and baked lighting |
| `london` | `1895/london/level.json` and `1895/london/horizon.bin.gz` | The 1895 survey, distance meshes, animated railway, steam and night lighting |
| `rome` | `rome/city.json`, `rome/light.json`, `rome/route.json`, `eagle/bird.json` | The Imperial city, cast, sky, indirect radiance and flight path |

A development server can serve one pack directly under the public root. Append `?city=rome`, `?city=venice` or `?city=london` to open the corresponding level. For several installed packs, use the reader above and dispatch by city ID. With an offline library, the optional `window.eagleLibrary` manifest supplies the per-city file tables, image previews and page prefix for the built-in reader. It decompresses pages as the chosen level opens and releases their cache on exit.

## Shared rendering

The host keeps the WebGPU device, camera, eagle factory, controller and lifecycle in one place. Venice and Tenochtitlan share the composition pass. Rome, Venice and London share the chapter, playback and manual takeover controls. The city modules retain their own scene formats and lighting calibrations, including the city-specific water and night passes. Baked radiance belongs to its original geometry and sun direction.
