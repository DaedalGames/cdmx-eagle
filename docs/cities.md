# Eagle city packs

A normal launch still opens Tenochtitlan with the original Arcade and Realistic controls. A build with multiple installed cities opens a selector. Use **O** to choose a different city. **L** remains fullscreen in Tenochtitlan. In Rome, **Enter** follows the route, **A** and **D** bank, **W** dives, **S** climbs, **Space** flaps, **Esc** pauses and **R** returns to the start of the chapter.

## Game host

The game owns a single WebGPU adapter, device, canvas, frame loop and input lifetime. `src/native/flight-deck.js` starts a session for the chosen city. Each visit gets a signal, a scoped allocator, a reader, progress reporting, the camera and eagle factory, key state and a listener helper. A level returns a tick function and optional pause and teardown callbacks. Selecting another city cancels input and frames, drains submissions and releases its GPU resources before loading the next one. Menus remain usable during transfers.

For distribution with additional content, install `window.eagleContent` before the game module runs. Its `cities` array lists the installed IDs, including `cdmx`. The async `read(city, path, signal)` method returns a Uint8Array for a path relative to that city's content root. The optional `photos` object provides preview URLs keyed by ID. City data loads on selection. The launcher does not require another page or WebGPU context.

During development, `?city=rome` selects local content beneath the public root. A Rome pack supplies the metre-scale terrain and buildings, contact and radiance data, cast motion, rig meshes, sky and route described by `src/levels/rome/stock.js`. The additional content packs are distributed separately. The source checkout ships with the original Tenochtitlan assets.
