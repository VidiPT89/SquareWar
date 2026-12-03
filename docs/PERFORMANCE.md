# Performance

## What the engine does

- **Chunked voxel meshes**: the world is split into 16³ chunks; only visible faces are meshed, and only changed chunks are rebuilt when a block breaks.
- **Instanced cubes**: soldiers, weapons, particles, smoke and fire are cube instances drawn in a few draw calls.
- **One texture atlas** for every block.
- **Frustum culling** of chunks and a configurable view distance.
- **Fixed simulation tick** (64 Hz) separate from drawing, so a slow frame never changes the rules.
- **Limits**: particles are capped and scaled by the quality setting; bot perception and path finding run at a lower rate than movement.

## Settings that trade quality for speed

Frame limit (30, 60, 120), view distance, particle quality, shadows, field of view, and a **battery saver** that sets 30 FPS, a shorter view, fewer particles, no shadows and a 75 % render scale on iPhone and iPad.

## Targets

60 FPS on recent devices, 30 FPS on older ones, 120 FPS where the screen allows. These are targets: they have not yet been measured on a range of real devices.
