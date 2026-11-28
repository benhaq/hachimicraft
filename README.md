# hachimicraft

A voxel sandbox that runs in the desktop browser: a world of blocks you can mine, build in and explore, with one
rule of the genre bent into a twist of its own.

This repository is an entry in make.fun's **Make Minecraft (with a twist!)** bounty
(https://make.fun/bounty/make-minecraft-01), sponsored by Freebuff (https://freebuff.com/). It is built with Freebuff
only, in sessions make.fun records live, as the bounty requires.

## Layout

- `game/` — the playable game as static files, no build step. `game/index.html` opens in desktop Chrome and plays.
- `screenshots/` — 3 or 4 screenshots of the game, rendered by its own code in a browser; the first by name is the cover.
- `main.ts` — hands the entry in: copies `game/` and `screenshots/` to `/output` and writes `dossier.json` with
  `buildDossier` from `vendor/makefun-game.ts` (`MAKEFUN_OUTPUT_DIR` stands in for `/output` outside the grader).
- `vendor/makefun-game.ts` — make.fun's dossier library, kept unchanged.

## Running it

```sh
node serve.ts        # serves game/ on http://localhost:8080
```

To produce the hand-in locally:

```sh
mkdir -p out && MAKEFUN_OUTPUT_DIR=out node main.ts
```

## License

MIT — see `LICENSE`.
