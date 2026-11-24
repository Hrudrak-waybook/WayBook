# Embedded libraries

Vendored rather than pulled in by the packager, so a git checkout runs in the
game without a build step.

| Library | Version | Licence |
|---|---|---|
| LibStub | 2 | Public domain, stated in the file header |
| CallbackHandler-1.0 | r8 | Part of Ace3; not stated in the embedded file |
| LibDataBroker-1.1 | r4 | Not stated in the file |
| LibDBIcon-1.0 | r55 | Not stated in the file |
| HereBeDragons-2.0 | 35 (release 2.18) | BSD, per `## X-License: BSD` in the library's own TOC |
| HereBeDragons-Pins-2.0 | 17 (release 2.18) | BSD, as above |

Copied from TomTom 4.4.1's own `libs` folder, which is simply where a current
copy happened to be on hand. The libraries are third-party and separately
licensed. None of TomTom's own code is used anywhere in WayBook.

`HereBeDragons.toc`, `LibStub.toc` and the nested duplicate copies of LibStub
and CallbackHandler that ship inside HereBeDragons were dropped, along with
`HereBeDragons-Migrate.lua`, which only matters to addons migrating from
HereBeDragons 1.0.

LibDataBroker and LibDBIcon draw the minimap button. They used to arrive
courtesy of TomTom, which is why they are here now.

`Libs.xml` loads them in dependency order and is listed in both TOC files ahead
of `WayBook.lua`.
