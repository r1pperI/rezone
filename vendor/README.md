# Libraries of others that were changed

- `wgpu-hal` 31.0.1 (MIT or Apache-2.0, https://github.com/gfx-rs/wgpu), from crates.io, without its examples. Changed only in `src/dx12/instance.rs`, at the word CHANGED: it wakes one graphics card, the integrated one if there is one, not every card of the computer. The window opens about 0.2 s sooner, needs 10 MB less, and the large card of a laptop goes on sleeping.

With a newer wgpu: take the same version from crates.io, make the same change, run `scripts/licenses.ps1`.
